// Apple Pay Later (iOS 17), which is only a hint to the payment sheet.
import PassKit

extension PKPaymentRequest {
    public enum ApplePayLaterAvailability: Hashable, Sendable {
        case available
        case unavailable(Reason)
        public enum Reason: Hashable, Sendable { case itemIneligible, recurringTransaction }
    }
    public var applePayLaterAvailability: PKPaymentRequest.EncorePassKitLater::ApplePayLaterAvailability { get { .available } set {} }
}
