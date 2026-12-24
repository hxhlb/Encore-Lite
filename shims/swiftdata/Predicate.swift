import CoreData
import Foundation

/// Turns a `#Predicate` into the condition Core Data runs in the database. Returns nil for what has no equivalent there (the
/// caller then asks the model objects one by one, which is always right, only slower).
enum PredicateReader {
    static func read<T: PersistentModel>(_ predicate: Predicate<T>, _ info: EntityInfo, _ context: ModelContext) -> NSPredicate? {
        let reader = Reader(context: context)
        reader.variables[predicate.variable.key] = .row("SELF", info)
        guard let part = try? reader.part(predicate.expression) else { return nil }
        return try? part.condition()
    }
}

struct NoEquivalent: Error {}

/// What a piece of a predicate comes down to.
indirect enum Part {
    case row(String, EntityInfo)                    // a model: the row itself, or one it links to
    case rows(String, EntityInfo)                   // the models of a to-many relationship
    case value(String, Property)                    // a stored value
    case constant(Any?)
    case condition(NSPredicate, optional: Bool)     // optional: a missing value can make it neither true nor false
    case text(NSExpression)                         // a string worked out by the database

    func condition() throws -> NSPredicate {
        switch self {
        case .condition(let predicate, _): return predicate
        case .constant(let value): if let value = value as? Bool { return NSPredicate(value: value) }
        case .value(let path, let property): if case .plain(.booleanAttributeType) = property.kind { return NSPredicate(format: "%K == YES", path) }
        default: break
        }
        throw NoEquivalent()
    }
    var isOptional: Bool {
        switch self {
        case .value(let path, let property): return property.isOptional || path.contains(".")
        case .row(let path, _): return path != "SELF"
        case .condition(_, let optional): return optional
        case .constant(let value): return value == nil
        default: return false
        }
    }
}

final class Reader {
    let context: ModelContext
    var variables: [PredicateExpressions.VariableID: Part] = [:]
    private var count = 0
    init(context: ModelContext) { self.context = context }
    func newName() -> String { count += 1; return "v\(count)" }

    func part(_ expression: Any) throws -> Part {
        guard let readable = expression as? any Readable else { throw NoEquivalent() }
        return try readable.read(self)
    }

    /// The object Core Data compares `property` with.
    func operand(_ constant: Any?, for property: Property) throws -> Any {
        guard let constant = constant.flatMap(flattened) else { return NSNull() }
        guard case .plain = property.kind, let raw = property.raw(constant) else { throw NoEquivalent() }
        return raw
    }
    func operand(row constant: Any?) throws -> Any {
        guard let constant = constant.flatMap(flattened) else { return NSNull() }
        if let id = constant as? PersistentIdentifier, let managed = context.managedID(id) { return managed }
        if let model = constant as? any PersistentModel, let row = record(of: model)?.object { return row.objectID }
        throw NoEquivalent()
    }

    func compare(_ left: Part, _ right: Part, _ kind: NSComparisonPredicate.Operator) throws -> Part {
        func made(_ left: NSExpression, _ right: NSExpression, _ optional: Bool) -> Part {
            let compared = NSComparisonPredicate(leftExpression: left, rightExpression: right, modifier: .direct, type: kind, options: [])
            return optional && kind == .notEqualTo ? orMissing(compared) : .condition(compared, optional: optional)
        }
        // Whether a missing value makes this neither true nor false in the database, where Swift has an answer.
        let equality = kind == .equalTo || kind == .notEqualTo
        switch (left, right) {
        case (.value(let path, let property), .constant(let constant)):
            return made(NSExpression(forKeyPath: path), NSExpression(forConstantValue: try operand(constant, for: property)), left.isOptional && !(equality && constant.flatMap(flattened) == nil))
        case (.constant(let constant), .value(let path, let property)):
            return made(NSExpression(forConstantValue: try operand(constant, for: property)), NSExpression(forKeyPath: path), right.isOptional && !(equality && constant.flatMap(flattened) == nil))
        case (.value(let one, let first), .value(let other, let second)):
            guard case .plain = first.kind, case .plain = second.kind, !left.isOptional, !right.isOptional else { throw NoEquivalent() }
            return made(NSExpression(forKeyPath: one), NSExpression(forKeyPath: other), false)
        case (.row(let path, _), .constant(let constant)) where equality:
            return made(path == "SELF" ? NSExpression.expressionForEvaluatedObject() : NSExpression(forKeyPath: path), NSExpression(forConstantValue: try operand(row: constant)), path != "SELF" && constant.flatMap(flattened) != nil)
        case (.constant, .row) where equality: return try compare(right, left, kind)
        case (.condition(let predicate, let optional), .constant(let constant)) where equality, (.constant(let constant), .condition(let predicate, let optional)) where equality:
            guard let constant = constant.flatMap(flattened) as? Bool else { throw NoEquivalent() }
            if constant == (kind == .equalTo) { return .condition(predicate, optional: optional) }
            return try not(.condition(predicate, optional: optional))
        default: throw NoEquivalent()
        }
    }

    /// A missing value differs from any other: true in Swift, neither in the database.
    private func orMissing(_ compared: NSComparisonPredicate) -> Part {
        let path = compared.leftExpression.expressionType == .constantValue ? compared.rightExpression : compared.leftExpression
        let missing = NSComparisonPredicate(leftExpression: path, rightExpression: NSExpression(forConstantValue: nil), modifier: .direct, type: .equalTo, options: [])
        return .condition(NSCompoundPredicate(orPredicateWithSubpredicates: [compared, missing]), optional: false)
    }

    /// The opposite. In the database neither a comparison with a missing value nor its opposite holds; in Swift one of them does.
    func not(_ part: Part) throws -> Part {
        guard case .condition(let predicate, let optional) = part else { return .condition(NSCompoundPredicate(notPredicateWithSubpredicate: try part.condition()), optional: false) }
        if let compared = predicate as? NSComparisonPredicate, compared.predicateOperatorType == .equalTo || compared.predicateOperatorType == .notEqualTo {
            let opposite = NSComparisonPredicate(leftExpression: compared.leftExpression, rightExpression: compared.rightExpression, modifier: compared.comparisonPredicateModifier,
                                                 type: compared.predicateOperatorType == .equalTo ? .notEqualTo : .equalTo, options: compared.options)
            return optional && opposite.predicateOperatorType == .notEqualTo ? orMissing(opposite) : .condition(opposite, optional: optional)
        }
        if optional { throw NoEquivalent() }
        return .condition(NSCompoundPredicate(notPredicateWithSubpredicate: predicate), optional: false)
    }

    func string(_ part: Part) throws -> NSExpression {
        switch part {
        case .value(let path, let property): if case .plain(.stringAttributeType) = property.kind { return NSExpression(forKeyPath: path) }
        case .constant(let value): if let value = value.flatMap(flattened) as? String { return NSExpression(forConstantValue: value) }
        case .text(let expression): return expression
        default: break
        }
        throw NoEquivalent()
    }
    func search(_ whole: Part, _ piece: Part, _ kind: NSComparisonPredicate.Operator, _ options: NSComparisonPredicate.Options = []) throws -> Part {
        guard case .constant(let constant) = piece, let text = constant as? String, !text.isEmpty else { throw NoEquivalent() }
        return .condition(NSComparisonPredicate(leftExpression: try string(whole), rightExpression: NSExpression(forConstantValue: text), modifier: .direct, type: kind, options: options),
                          optional: whole.isOptional)
    }
}

protocol Readable { func read(_ reader: Reader) throws -> Part }

extension PredicateExpressions.Variable: Readable {
    func read(_ reader: Reader) throws -> Part {
        guard let part = reader.variables[key] else { throw NoEquivalent() }
        return part
    }
}
extension PredicateExpressions.Value: Readable { func read(_ reader: Reader) throws -> Part { .constant(flattened(value)) } }
extension PredicateExpressions.NilLiteral: Readable { func read(_ reader: Reader) throws -> Part { .constant(nil) } }

extension PredicateExpressions.KeyPath: Readable {
    func read(_ reader: Reader) throws -> Part {
        let whole = try reader.part(root)
        switch whole {
        case .row(let path, let info):
            if let property = info.find(keyPath) {
                let next = path == "SELF" ? property.stored : path + "." + property.stored
                switch property.kind {
                case .toOne(let type): return .row(next, EntityInfo.of(type))
                case .toMany(let type): return .rows(next, EntityInfo.of(type))
                case .transformable: throw NoEquivalent()
                default: return .value(next, property)
                }
            }
            func identifies<M: PersistentModel>(_: M.Type) -> Bool { keyPath == \M.persistentModelID }
            if identifies(info.type) { return whole }
            if Output.self == PersistentIdentifier.self { return whole }
            throw NoEquivalent()
        case .rows(let path, _):
            let count = NSExpression(forKeyPath: path + ".@count")
            func members<E>(_: E.Type) -> (AnyKeyPath, AnyKeyPath) { (\Array<E>.isEmpty, \Array<E>.count) }
            guard let list = Root.Output.self as? any ArrayType.Type else { throw NoEquivalent() }
            let (isEmpty, _) = _openExistential(list.element, do: members)
            if keyPath == isEmpty {
                return .condition(NSComparisonPredicate(leftExpression: count, rightExpression: NSExpression(forConstantValue: 0), modifier: .direct, type: .equalTo, options: []), optional: false)
            }
            throw NoEquivalent()
        case .value(let path, let property):
            guard case .plain(.stringAttributeType) = property.kind, keyPath == \String.isEmpty, !whole.isOptional else { throw NoEquivalent() }
            return .condition(NSPredicate(format: "%K == ''", path), optional: false)
        case .constant(let value):
            guard let value = value as? Root.Output else { throw NoEquivalent() }
            return .constant(flattened(value[keyPath: keyPath]))
        default: throw NoEquivalent()
        }
    }
}
protocol ArrayType { static var element: Any.Type { get } }
extension Array: ArrayType { static var element: Any.Type { Element.self } }

extension PredicateExpressions.Equal: Readable {
    func read(_ reader: Reader) throws -> Part { try reader.compare(reader.part(lhs), reader.part(rhs), .equalTo) }
}
extension PredicateExpressions.NotEqual: Readable {
    func read(_ reader: Reader) throws -> Part { try reader.compare(reader.part(lhs), reader.part(rhs), .notEqualTo) }
}
extension PredicateExpressions.Comparison: Readable {
    func read(_ reader: Reader) throws -> Part {
        let kind: NSComparisonPredicate.Operator
        switch op {
        case .lessThan: kind = .lessThan
        case .lessThanOrEqual: kind = .lessThanOrEqualTo
        case .greaterThan: kind = .greaterThan
        case .greaterThanOrEqual: kind = .greaterThanOrEqualTo
        @unknown default: throw NoEquivalent()
        }
        return try reader.compare(reader.part(lhs), reader.part(rhs), kind)
    }
}
extension PredicateExpressions.Conjunction: Readable {
    func read(_ reader: Reader) throws -> Part {
        let one = try reader.part(lhs), other = try reader.part(rhs)
        return .condition(NSCompoundPredicate(andPredicateWithSubpredicates: [try one.condition(), try other.condition()]), optional: one.isOptional || other.isOptional)
    }
}
extension PredicateExpressions.Disjunction: Readable {
    func read(_ reader: Reader) throws -> Part {
        let one = try reader.part(lhs), other = try reader.part(rhs)
        return .condition(NSCompoundPredicate(orPredicateWithSubpredicates: [try one.condition(), try other.condition()]), optional: one.isOptional || other.isOptional)
    }
}
extension PredicateExpressions.Negation: Readable {
    func read(_ reader: Reader) throws -> Part {
        let part = try reader.part(wrapped)
        if case .value(let path, _) = part { return .condition(NSPredicate(format: "%K == NO", path), optional: part.isOptional) }
        return try reader.not(part)
    }
}
extension PredicateExpressions.OptionalFlatMap: Readable {
    func read(_ reader: Reader) throws -> Part {
        let part = try reader.part(wrapped)
        if case .constant(nil) = part { return part }
        reader.variables[variable.key] = part
        let result = try reader.part(transform)
        // Missing: neither true nor false here either, which is what the comparison around it goes by.
        if case .condition(let predicate, _) = result { return .condition(predicate, optional: true) }
        return result
    }
}
extension PredicateExpressions.NilCoalesce: Readable {
    func read(_ reader: Reader) throws -> Part {
        let part = try reader.part(lhs)
        guard case .constant(let other) = try reader.part(rhs) else { throw NoEquivalent() }
        if case .constant(let value) = part { return .constant(value ?? other) }
        if let other = other as? Bool, other == false { return .condition(try part.condition(), optional: true) }
        throw NoEquivalent()
    }
}
extension PredicateExpressions.ForcedUnwrap: Readable { func read(_ reader: Reader) throws -> Part { try reader.part(inner) } }

extension PredicateExpressions.CollectionContainsCollection: Readable {
    func read(_ reader: Reader) throws -> Part { try reader.search(reader.part(base), reader.part(other), .contains) }
}
extension PredicateExpressions.SequenceStartsWith: Readable {
    func read(_ reader: Reader) throws -> Part { try reader.search(reader.part(base), reader.part(prefix), .beginsWith) }
}
extension PredicateExpressions.StringLocalizedStandardContains: Readable {
    func read(_ reader: Reader) throws -> Part { try reader.search(reader.part(root), reader.part(other), .contains, [.caseInsensitive, .diacriticInsensitive]) }
}
extension PredicateExpressions.SequenceContains: Readable {
    func read(_ reader: Reader) throws -> Part {
        let list = try reader.part(sequence), one = try reader.part(element)
        guard case .constant(let values) = list, let values = values as? any Sequence else {
            if case .rows(let path, _) = list, case .constant(let row) = one {
                return .condition(NSPredicate(format: "ANY %K == %@", path, try reader.operand(row: row) as! NSObject), optional: false)
            }
            throw NoEquivalent()
        }
        let all = values.map { $0 as Any }
        switch one {
        case .value(let path, let property):
            guard !all.contains(where: { flattened($0) == nil }) else { throw NoEquivalent() }
            return .condition(NSPredicate(format: "%K IN %@", path, try all.map { try reader.operand($0, for: property) }), optional: one.isOptional)
        case .row(let path, _):
            let rows = try all.map { try reader.operand(row: $0) }
            return .condition(path == "SELF" ? NSPredicate(format: "SELF IN %@", rows) : NSPredicate(format: "%K IN %@", path, rows), optional: one.isOptional)
        default: throw NoEquivalent()
        }
    }
}
extension PredicateExpressions.SequenceContainsWhere: Readable {
    func read(_ reader: Reader) throws -> Part {
        guard case .rows(let path, let info) = try reader.part(sequence) else { throw NoEquivalent() }
        let name = reader.newName()
        reader.variables[variable.key] = .row("$" + name, info)
        return .condition(try subquery(path, name, reader.part(test).condition()), optional: false)
    }
}
extension PredicateExpressions.SequenceAllSatisfy: Readable {
    func read(_ reader: Reader) throws -> Part {
        guard case .rows(let path, let info) = try reader.part(sequence) else { throw NoEquivalent() }
        let name = reader.newName()
        reader.variables[variable.key] = .row("$" + name, info)
        return try reader.not(.condition(subquery(path, name, try reader.not(reader.part(test)).condition()), optional: false))
    }
}
private func subquery(_ path: String, _ name: String, _ condition: NSPredicate) throws -> NSPredicate {
    // Key paths that start at the variable have to be written as such, which only the format language does.
    let text = condition.predicateFormat.replacingOccurrences(of: "\"$\(name)\"", with: "$\(name)")
    guard !text.contains("<"), !text.contains("CAST(") else {
        return NSComparisonPredicate(leftExpression: NSExpression(forFunction: NSExpression(forSubquery: NSExpression(forKeyPath: path), usingIteratorVariable: name, predicate: condition), selectorName: "valueForKeyPath:", arguments: [NSExpression(forConstantValue: "@count")]),
                                     rightExpression: NSExpression(forConstantValue: 0), modifier: .direct, type: .greaterThan, options: [])
    }
    return NSPredicate(format: "SUBQUERY(\(path), $\(name), \(text)).@count > 0")
}
extension PredicateExpressions.ClosedRange: Readable {
    func read(_ reader: Reader) throws -> Part { throw NoEquivalent() }
}
extension PredicateExpressions.RangeExpressionContains: Readable {
    func read(_ reader: Reader) throws -> Part {
        let value = try reader.part(element)
        func within(_ low: Part?, _ high: Part?, _ end: NSComparisonPredicate.Operator) throws -> Part {
            var conditions: [NSPredicate] = []
            if let low { conditions.append(try reader.compare(value, low, .greaterThanOrEqualTo).condition()) }
            if let high { conditions.append(try reader.compare(value, high, end).condition()) }
            return .condition(NSCompoundPredicate(andPredicateWithSubpredicates: conditions), optional: value.isOptional)
        }
        if let ends = range as? any RangeEnds {
            let (low, high) = ends.ends
            return try within(reader.part(low), reader.part(high), ends.includesEnd ? .lessThanOrEqualTo : .lessThan)
        }
        guard case .constant(let constant) = try reader.part(range), let bounds = constant as? any RangeBounds else { throw NoEquivalent() }
        let (low, high, includes) = bounds.bounds
        return try within(low.map { .constant($0) }, high.map { .constant($0) }, includes ? .lessThanOrEqualTo : .lessThan)
    }
}
protocol RangeEnds { var ends: (Any, Any) { get }; var includesEnd: Bool { get } }
extension PredicateExpressions.ClosedRange: RangeEnds { var ends: (Any, Any) { (lower, upper) }; var includesEnd: Bool { true } }
extension PredicateExpressions.Range: RangeEnds { var ends: (Any, Any) { (lower, upper) }; var includesEnd: Bool { false } }
protocol RangeBounds { var bounds: (Any?, Any?, Bool) { get } }
extension ClosedRange: RangeBounds { var bounds: (Any?, Any?, Bool) { (lowerBound, upperBound, true) } }
extension Range: RangeBounds { var bounds: (Any?, Any?, Bool) { (lowerBound, upperBound, false) } }
extension PartialRangeFrom: RangeBounds { var bounds: (Any?, Any?, Bool) { (lowerBound, nil, true) } }
extension PartialRangeThrough: RangeBounds { var bounds: (Any?, Any?, Bool) { (nil, upperBound, true) } }
extension PartialRangeUpTo: RangeBounds { var bounds: (Any?, Any?, Bool) { (nil, upperBound, false) } }

enum SortReader {
    static func read<T: PersistentModel>(_ sort: SortDescriptor<T>, _ info: EntityInfo) -> NSSortDescriptor? {
        guard let path = sort.keyPath, let property = info.find(path), case .plain(let type) = property.kind else { return nil }
        let ascending = sort.order == .forward
        guard type == .stringAttributeType else { return NSSortDescriptor(key: property.stored, ascending: ascending) }
        // Core Data's database compares strings with these two only.
        switch sort.stringComparator {
        case .some(.localizedStandard): return NSSortDescriptor(key: property.stored, ascending: ascending, selector: #selector(NSString.localizedStandardCompare(_:)))
        case .some(.lexical), .none: return NSSortDescriptor(key: property.stored, ascending: ascending)
        default: return nil
        }
    }
}
