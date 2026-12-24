// StoreKit of iOS 16.4: purchases started in the App Store. An earlier system never hands one over, so there are none.
import StoreKit

public struct PurchaseIntent: Equatable, Identifiable, Sendable {
    public let product: Product
    /// iOS 18: the win-back offer the purchase began with.
    public let offer: Product.SubscriptionOffer?
    public var id: Product.ID { product.id }

    public struct PurchaseIntents: AsyncSequence {
        public typealias Element = PurchaseIntent
        public struct AsyncIterator: AsyncIteratorProtocol {
            public mutating func next() async -> PurchaseIntent? {
                // Waits like the real one: an app that got nil would start over at once.
                while !Task.isCancelled { try? await Task.sleep(nanoseconds: 3_600_000_000_000) }
                return nil
            }
        }
        public func makeAsyncIterator() -> AsyncIterator { AsyncIterator() }
    }
    public static var intents: PurchaseIntents { PurchaseIntents() }
}
