// The view modifiers iOS 17 added for loading products, following purchases and buying (module _StoreKit_SwiftUI).
import StoreKit
import SwiftUI

/// `@State`. The SDK declares that one as a macro, which the command line tools cannot expand.
@propertyWrapper struct Kept<Value>: DynamicProperty {
    private var state: State<Value>
    init(wrappedValue: Value) { state = State(initialValue: wrappedValue) }
    var wrappedValue: Value { get { state.wrappedValue } nonmutating set { state.wrappedValue = newValue } }
    var projectedValue: Binding<Value> { state.projectedValue }
}
extension Kept where Value: ExpressibleByNilLiteral { init() { self.init(wrappedValue: nil) } }

public enum EntitlementTaskState<Value> { case loading, failure(any Error), success(Value) }
extension EntitlementTaskState: Sendable where Value: Sendable {}
extension EntitlementTaskState {
    public var value: Value? { if case .success(let value) = self { return value }; return nil }
    public func map<NewValue>(_ transform: (Value) throws -> NewValue) rethrows -> EntitlementTaskState<NewValue> {
        switch self { case .loading: return .loading; case .failure(let error): return .failure(error); case .success(let value): return .success(try transform(value)) }
    }
    public func map<NewValue>(_ transform: (Value) async throws -> NewValue) async rethrows -> EntitlementTaskState<NewValue> {
        switch self { case .loading: return .loading; case .failure(let error): return .failure(error); case .success(let value): return .success(try await transform(value)) }
    }
    public func flatMap<NewValue>(_ transform: (Value) throws -> EntitlementTaskState<NewValue>) rethrows -> EntitlementTaskState<NewValue> {
        switch self { case .loading: return .loading; case .failure(let error): return .failure(error); case .success(let value): return try transform(value) }
    }
    public func flatMap<NewValue>(_ transform: (Value) async throws -> EntitlementTaskState<NewValue>) async rethrows -> EntitlementTaskState<NewValue> {
        switch self { case .loading: return .loading; case .failure(let error): return .failure(error); case .success(let value): return try await transform(value) }
    }
}
extension EntitlementTaskState where Value == VerificationResult<StoreKit.Transaction>? { public var transaction: VerificationResult<StoreKit.Transaction>? { value ?? nil } }

extension Product {
    public enum TaskState: Sendable { case loading, unavailable, failure(any Error), success(Product) }
    public enum CollectionTaskState: Sendable { case loading, failure(any Error), success([Product], unavailable: [Product.ID]) }
}
extension Product.TaskState { public var product: Product? { if case .success(let product) = self { return product }; return nil } }
extension Product.CollectionTaskState { public var products: [Product]? { if case .success(let products, _) = self { return products }; return nil } }

/// The products this app has loaded: what is known of a subscription group, since iOS 16 cannot list one by its ID.
@MainActor enum Shelf {
    static var seen: [Product.ID: Product] = [:]
    static let changed = Notification.Name("EncoreStoreKitChanged")

    static func products(_ ids: [Product.ID]) async throws -> [Product] {
        let found = Dictionary(try await Product.products(for: ids).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for product in found.values { seen[product.id] = product }
        return ids.compactMap { found[$0] }
    }
    static func group(_ id: String) async throws -> [Product] {
        var ids: Set<Product.ID> = []
        for await result in StoreKit.Transaction.all where result.unsafePayloadValue.subscriptionGroupID == id { ids.insert(result.unsafePayloadValue.productID) }
        if !ids.isEmpty { _ = try await products(Array(ids)) }
        return seen.values.filter { $0.subscription?.subscriptionGroupID == id }.sorted { $0.price < $1.price }
    }
}

private struct ProductTask: ViewModifier {
    let ids: [Product.ID], priority: TaskPriority, action: (Product.CollectionTaskState) async -> Void
    func body(content: Content) -> some View {
        content.task(id: ids, priority: priority) {
            await action(.loading)
            do {
                let found = try await Shelf.products(ids)
                let known = Set(found.map(\.id))
                await action(.success(found, unavailable: ids.filter { !known.contains($0) }))
            } catch { if !Task.isCancelled { await action(.failure(error)) } }
        }
    }
}
private struct FollowTask: ViewModifier {
    let id: String, priority: TaskPriority, load: () async -> Void
    func body(content: Content) -> some View {
        content.task(id: id, priority: priority) {
            await load()
            // Renewals, refunds, and purchases on other devices arrive here; those made in this app's views are announced.
            await withTaskGroup(of: Void.self) { group in
                group.addTask { for await _ in Product.SubscriptionInfo.Status.updates { await load() } }
                group.addTask { for await _ in NotificationCenter.default.notifications(named: Shelf.changed).map({ _ in true }) { await load() } }
            }
        }
    }
}

extension View {
    nonisolated public func storeProductTask(for id: Product.ID, priority: TaskPriority = .medium, action: @escaping (Product.TaskState) async -> Void) -> some View {
        modifier(ProductTask(ids: [id], priority: priority) { state in
            switch state {
            case .loading: await action(.loading)
            case .failure(let error): await action(.failure(error))
            case .success(let products, _): await action(products.first.map { .success($0) } ?? .unavailable)
            }
        })
    }
    nonisolated public func storeProductsTask(for ids: some Collection<Product.ID> & Sendable & Equatable, priority: TaskPriority = .medium, action: @escaping (Product.CollectionTaskState) async -> Void) -> some View {
        modifier(ProductTask(ids: Array(ids), priority: priority, action: action))
    }
    nonisolated public func currentEntitlementTask(for productID: String, priority: TaskPriority = .medium, action: @escaping (EntitlementTaskState<VerificationResult<StoreKit.Transaction>?>) async -> Void) -> some View {
        modifier(FollowTask(id: productID, priority: priority) { await action(.success(await StoreKit.Transaction.currentEntitlement(for: productID))) })
    }
    nonisolated public func subscriptionStatusTask(for groupID: String, priority: TaskPriority = .medium, action: @escaping (EntitlementTaskState<[Product.SubscriptionInfo.Status]>) async -> Void) -> some View {
        modifier(FollowTask(id: groupID, priority: priority) {
            do { await action(.success(try await Product.SubscriptionInfo.status(for: groupID))) } catch { await action(.failure(error)) }
        })
    }
}

// MARK: Buying

struct Purchasing {
    var options: ((Product) async -> Set<Product.PurchaseOption>)?
    var started: ((Product) async -> Void)?
    var completed: ((Product, Result<Product.PurchaseResult, any Error>) async -> Void)?

    @MainActor func buy(_ product: Product) async {
        await started?(product)
        let result: Result<Product.PurchaseResult, any Error>
        do { result = .success(try await product.purchase(options: await options?(product) ?? [])) } catch { result = .failure(error) }
        await completed?(product, result)
        // Without a handler the transaction stays open, and Transaction.updates has it at the next launch.
        NotificationCenter.default.post(name: Shelf.changed, object: nil)
    }
}
private struct PurchasingKey: EnvironmentKey { static let defaultValue = Purchasing() }
extension EnvironmentValues { var purchasing: Purchasing { get { self[PurchasingKey.self] } set { self[PurchasingKey.self] = newValue } } }

public struct PurchaseAction: Sendable {
    @MainActor public func callAsFunction(_ product: Product, options: Set<Product.PurchaseOption> = []) async throws -> Product.PurchaseResult {
        let result = try await product.purchase(options: options)
        NotificationCenter.default.post(name: Shelf.changed, object: nil)
        return result
    }
}
extension EnvironmentValues { public var purchase: PurchaseAction { PurchaseAction() } }

extension View {
    nonisolated public func onInAppPurchaseStart(perform action: ((Product) async -> Void)?) -> some View { transformEnvironment(\.purchasing) { $0.started = action } }
    nonisolated public func inAppPurchaseOptions(_ options: ((Product) async -> Set<Product.PurchaseOption>)?) -> some View { transformEnvironment(\.purchasing) { $0.options = options } }
    nonisolated public func onInAppPurchaseCompletion(perform action: ((Product, Result<Product.PurchaseResult, any Error>) async -> Void)?) -> some View {
        transformEnvironment(\.purchasing) { $0.completed = action }
    }
    // iOS 16 has no signature to add to an offer from a view, nor win-back offers.
    nonisolated public func subscriptionPromotionalOffer(offer: @escaping (_ product: Product, _ subscriptionInfo: Product.SubscriptionInfo) -> Product.SubscriptionOffer?,
                                                         signature: @escaping (_ product: Product, _ subscriptionInfo: Product.SubscriptionInfo, _ promotionalOffer: Product.SubscriptionOffer) async throws -> Product.SubscriptionOffer.Signature) -> some View { self }
    nonisolated public func preferredSubscriptionOffer(_ offer: @escaping (_ product: Product, _ subscription: Product.SubscriptionInfo, _ eligibleOffers: [Product.SubscriptionOffer]) -> Product.SubscriptionOffer?) -> some View { self }
}

// MARK: Words

extension Product {
    /// "3 months", "year": how long one payment lasts.
    var periodText: String? {
        guard let period = subscription?.subscriptionPeriod else { return nil }
        let unit: NSCalendar.Unit
        switch period.unit { case .day: unit = .day; case .week: unit = .weekOfMonth; case .month: unit = .month; case .year: unit = .year; @unknown default: return nil }
        if period.value == 1 {
            let words: [NSCalendar.Unit.RawValue: String] = [NSCalendar.Unit.day.rawValue: "day", NSCalendar.Unit.weekOfMonth.rawValue: "week", NSCalendar.Unit.month.rawValue: "month", NSCalendar.Unit.year.rawValue: "year"]
            return words[unit.rawValue].map { NSLocalizedString($0, comment: "") }
        }
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        var parts = DateComponents()
        switch period.unit { case .day: parts.day = period.value; case .week: parts.weekOfMonth = period.value; case .month: parts.month = period.value; default: parts.year = period.value }
        formatter.allowedUnits = unit
        return formatter.string(from: parts)
    }
    var priceText: String { periodText.map { "\(displayPrice)/\($0)" } ?? displayPrice }
}
