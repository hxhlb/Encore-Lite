import TipPredicates
import Foundation

public protocol EventPredicateExpression<Output>: TipPredicates.PredicateExpression {}
extension TipPredicates.PredicateExpressions.Variable: EventPredicateExpression {}
extension TipPredicates.PredicateExpressions.Value: EventPredicateExpression {}
extension TipPredicates.PredicateExpressions.KeyPath: EventPredicateExpression where Root: EventPredicateExpression {}
extension TipPredicates.PredicateExpressions.Comparison: EventPredicateExpression
    where LHS: EventPredicateExpression, RHS: EventPredicateExpression {}

extension TipPredicates.PredicateExpressions.Equal: EventPredicateExpression where LHS: EventPredicateExpression, RHS: EventPredicateExpression {}
extension TipPredicates.PredicateExpressions.NotEqual: EventPredicateExpression where LHS: EventPredicateExpression, RHS: EventPredicateExpression {}

extension Tips {
    public struct EmptyDonation: Codable, Sendable {}
    public struct Event<Info: Codable & Sendable>: Identifiable, Sendable {
        public let id: String
        @dynamicMemberLookup public struct Donation: Codable, Sendable {
            public let date: Date
            public let value: Info
            public subscript<Value>(dynamicMember keyPath: KeyPath<Info, Value>) -> Value { value[keyPath: keyPath] }
        }
        public init(id: String) { self.id = id }
        public init(id: String) where Info == EmptyDonation { self.id = id }
        public var donations: [Donation] {
            Store.read("event." + id, default: [Donation]())
        }
        private func add(_ value: Info) {
            // Rules look at counts and dates of a few; an event that happens all the time must not fill the preferences.
            Store.update("event." + id, default: [Donation]()) { $0 = Array($0.suffix(999)) + [Donation(date: Date(), value: value)] }
        }
        public func donate() async where Info == EmptyDonation { add(EmptyDonation()) }
        public func donate(_ donation: Info) async { add(donation) }
        public func sendDonation(_ completion: (@Sendable () -> Void)? = nil) where Info == EmptyDonation { add(EmptyDonation()); completion?() }
        public func sendDonation(_ donation: Info, _ completion: (@Sendable () -> Void)? = nil) { add(donation); completion?() }
    }
    public struct DonationTimeRange: Hashable, Codable, Sendable {
        let seconds: TimeInterval
        public static var minute: Self { minutes(1) }
        public static var hour: Self { hours(1) }
        public static var day: Self { days(1) }
        public static var week: Self { weeks(1) }
        public static func minutes(_ value: Int) -> Self { Self(seconds: Double(value) * 60) }
        public static func hours(_ value: Int) -> Self { Self(seconds: Double(value) * 3600) }
        public static func days(_ value: Int) -> Self { Self(seconds: Double(value) * 86400) }
        public static func weeks(_ value: Int) -> Self { Self(seconds: Double(value) * 604_800) }
    }
    public struct ParameterOption: Sendable {
        let isTransient: Bool
        /// Not kept from one launch to the next.
        public static var transient: Self { Self(isTransient: true) }
    }
    public struct Parameter<Value: Codable & Sendable>: Identifiable, Sendable {
        public let id: String
        private let initial: Value, isTransient: Bool
        public init<T>(_ owner: T.Type, _ name: String, _ value: Value, _ options: ParameterOption...) {
            id = String(reflecting: owner) + "." + name
            initial = value
            isTransient = options.contains(where: \.isTransient)
        }
        public init<T>(_ keyPath: KeyPath<T, Value>, _ value: Value, _ options: ParameterOption...) {
            id = String(reflecting: T.self) + "." + String(reflecting: keyPath)
            initial = value
            isTransient = options.contains(where: \.isTransient)
        }
        public var wrappedValue: Value {
            get { isTransient ? Store.locked { Store.memory[id] as? Value } ?? initial : Store.read("parameter." + id, default: initial) }
            set {
                guard isTransient else { return Store.update("parameter." + id, default: initial) { $0 = newValue } }
                Store.locked { Store.memory[id] = newValue }
                Store.notify()
            }
        }
    }
    public struct Rule: @unchecked Sendable {
        private let evaluate: () throws -> Bool
        public init<T>(_ event: Event<T>, _ build: (TipPredicates.PredicateExpressions.Variable<Event<T>>) -> any EventPredicateExpression<Bool>) {
            let variable = TipPredicates.PredicateExpressions.Variable<Event<T>>()
            let expression = build(variable)
            evaluate = { try expression.evaluate(TipPredicates.PredicateBindings().binding(variable, to: event)) }
        }
        public init<T>(_ parameter: Parameter<T>, _ build: (TipPredicates.PredicateExpressions.Variable<T>) -> any TipPredicates.StandardPredicateExpression<Bool>) {
            let variable = TipPredicates.PredicateExpressions.Variable<T>()
            let expression = build(variable)
            evaluate = { try expression.evaluate(TipPredicates.PredicateBindings().binding(variable, to: parameter.wrappedValue)) }
        }
        public var isSatisfied: Bool { (try? evaluate()) == true }
    }
    @resultBuilder public struct RuleBuilder: Sendable {
        public static func buildBlock() -> [Rule] { [] }
        public static func buildExpression(_ rule: Rule) -> [Rule] { [rule] }
        @_disfavoredOverload public static func buildExpression(_ rule: Rule?) -> [Rule] { rule.map { [$0] } ?? [] }
        public static func buildExpression(_ rules: [Rule]) -> [Rule] { rules }
        @_disfavoredOverload public static func buildExpression(_ rules: [Rule?]) -> [Rule] { rules.compactMap { $0 } }
        public static func buildEither(first: [Rule]) -> [Rule] { first }
        public static func buildEither(second: [Rule]) -> [Rule] { second }
        public static func buildOptional(_ rule: Rule?) -> [Rule] { rule.map { [$0] } ?? [] }
        public static func buildOptional(_ rules: [Rule?]) -> [Rule] { rules.compactMap { $0 } }
        public static func buildPartialBlock(first: [Rule]) -> [Rule] { first }
        public static func buildPartialBlock(accumulated: [Rule], next: [Rule]) -> [Rule] { accumulated + next }
    }
}

// MARK: - Questions about donations

extension Sequence {
    public func donatedWithin<Info>(_ timeRange: Tips.DonationTimeRange) -> [Element] where Element == Tips.Event<Info>.Donation {
        let start = Date().addingTimeInterval(-timeRange.seconds)
        return filter { $0.date >= start }
    }
    public func largestSubset<Info, Value: Hashable>(groupedBy keyPath: KeyPath<Info, Value>) -> [Element] where Element == Tips.Event<Info>.Donation {
        Dictionary(grouping: self) { $0.value[keyPath: keyPath] }.values.max { $0.count < $1.count } ?? []
    }
    public func smallestSubset<Info, Value: Hashable>(groupedBy keyPath: KeyPath<Info, Value>) -> [Element] where Element == Tips.Event<Info>.Donation {
        Dictionary(grouping: self) { $0.value[keyPath: keyPath] }.values.min { $0.count < $1.count } ?? []
    }
}
extension TipPredicates.PredicateExpressions {
    public enum DonationFilterOperator: Codable, Hashable, Sendable {
        case equal, notEqual, lessThan, lessThanOrEqual, greaterThan, greaterThanOrEqual
        func holds(_ a: Any, _ b: Any) -> Bool {
            func order<T: Comparable>(_ a: T) -> Bool? {
                guard let b = b as? T else { return nil }
                switch self {
                case .lessThan: return a < b
                case .lessThanOrEqual: return a <= b
                case .greaterThan: return a > b
                case .greaterThanOrEqual: return a >= b
                case .equal: return a == b
                case .notEqual: return a != b
                }
            }
            func same<T: Equatable>(_ a: T) -> Bool { (b as? T) == a }
            if let a = a as? any Comparable, let result = order(a) { return result }
            guard let a = a as? any Equatable else { return false }
            return self == .equal ? same(a) : self == .notEqual ? !same(a) : false
        }
    }
    public struct DonationFilter<Info: Codable & Sendable, Value: Codable & Sendable, Input: Sendable & EventPredicateExpression>: EventPredicateExpression, @unchecked Sendable where Input.Output == [Tips.Event<Info>.Donation] {
        let input: Input, keyPath: Swift.KeyPath<Info, Value>, op: DonationFilterOperator, value: Value
        public func evaluate(_ bindings: TipPredicates.PredicateBindings) throws -> [Tips.Event<Info>.Donation] {
            try input.evaluate(bindings).filter { op.holds($0.value[keyPath: keyPath], value) }
        }
    }
    public static func build_DonationFilter<Info: Codable & Sendable, Input: Sendable & EventPredicateExpression, Value: Codable & Sendable>(_ input: Input, keyPath: Swift.KeyPath<Info, Value>, op: DonationFilterOperator, value: Value) -> DonationFilter<Info, Value, Input> where Input.Output == [Tips.Event<Info>.Donation] {
        DonationFilter(input: input, keyPath: keyPath, op: op, value: value)
    }
    public struct DonatedWithin<Info: Codable & Sendable, Input: Sendable & EventPredicateExpression>: EventPredicateExpression, Sendable where Input.Output == [Tips.Event<Info>.Donation] {
        let input: Input, range: Tips.DonationTimeRange
        public func evaluate(_ bindings: TipPredicates.PredicateBindings) throws -> [Tips.Event<Info>.Donation] { try input.evaluate(bindings).donatedWithin(range) }
    }
    public static func build_donatedWithin<Info: Codable & Sendable, Input: Sendable & EventPredicateExpression>(_ input: Input, _ timeRange: Tips.DonationTimeRange) -> DonatedWithin<Info, Input> where Input.Output == [Tips.Event<Info>.Donation] {
        DonatedWithin(input: input, range: timeRange)
    }
    public struct LargestSubset<Info: Codable & Sendable, Value: Codable & Hashable & Sendable, Input: Sendable & EventPredicateExpression>: EventPredicateExpression, @unchecked Sendable where Input.Output == [Tips.Event<Info>.Donation] {
        let input: Input, keyPath: Swift.KeyPath<Info, Value>
        public func evaluate(_ bindings: TipPredicates.PredicateBindings) throws -> [Tips.Event<Info>.Donation] { try input.evaluate(bindings).largestSubset(groupedBy: keyPath) }
    }
    public static func build_largestSubset<Info: Codable & Sendable, Input: Sendable & EventPredicateExpression, Value: Codable & Hashable & Sendable>(_ input: Input, groupedBy keyPath: Swift.KeyPath<Info, Value>) -> LargestSubset<Info, Value, Input> where Input.Output == [Tips.Event<Info>.Donation] {
        LargestSubset(input: input, keyPath: keyPath)
    }
    public struct SmallestSubset<Info: Codable & Sendable, Value: Codable & Hashable & Sendable, Input: Sendable & EventPredicateExpression>: EventPredicateExpression, @unchecked Sendable where Input.Output == [Tips.Event<Info>.Donation] {
        let input: Input, keyPath: Swift.KeyPath<Info, Value>
        public func evaluate(_ bindings: TipPredicates.PredicateBindings) throws -> [Tips.Event<Info>.Donation] { try input.evaluate(bindings).smallestSubset(groupedBy: keyPath) }
    }
    public static func build_smallestSubset<Info: Codable & Sendable, Input: Sendable & EventPredicateExpression, Value: Codable & Hashable & Sendable>(_ input: Input, groupedBy keyPath: Swift.KeyPath<Info, Value>) -> SmallestSubset<Info, Value, Input> where Input.Output == [Tips.Event<Info>.Donation] {
        SmallestSubset(input: input, keyPath: keyPath)
    }
}
