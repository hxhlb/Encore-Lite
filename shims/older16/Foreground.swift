// AppIntents of iOS 16.4: an intent that asks to go on in the app. Earlier systems cannot bring the app forward in the middle of an
// intent; the rest of it runs where it is.
import AppIntents

public protocol ForegroundContinuableIntent: AppIntent {}
extension ForegroundContinuableIntent {
    @discardableResult
    public func requestToContinueInForeground<Value: Sendable>(_ dialog: IntentDialog? = nil,
                                                               continuation: @MainActor () async throws -> Value = { () }) async throws -> Value {
        try await continuation()
    }
}
