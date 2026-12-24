// ActivityKit of iOS 16.2: an activity's content is its state with a date and a score. Earlier systems know only the state, so the
// other two stay with the app. iOS 16.0 has ActivityKit as a private framework (encore_present_path in tweak/patcher/rewrite.cpp).
//
// Module ActivityKit (module-abi-name). Methods Apple declares in the class carry the names of its dispatch thunks: an extension's
// method takes its arguments the same way. The other names that differ are matched by meaning (missing/wanted.txt).
@_weakLinked import EncoreActivityStub
import Foundation

public struct ActivityContent<State: Decodable & Encodable & Hashable> {
    public let state: State
    public let staleDate: Date?
    public let relevanceScore: Double
    public init(state: State, staleDate: Date?, relevanceScore: Double = 0.0) {
        self.state = state
        self.staleDate = staleDate
        self.relevanceScore = relevanceScore
    }
}
extension ActivityContent: Sendable where State: Sendable {}
extension ActivityContent: CustomStringConvertible {
    public var description: String { "ActivityContent(state: \(state), staleDate: \(String(describing: staleDate)), relevanceScore: \(relevanceScore))" }
}

public enum ActivityAuthorizationError: CustomNSError, LocalizedError, Hashable {
    case attributesTooLarge, unsupported, denied, globalMaximumExceeded, targetMaximumExceeded, unsupportedTarget, visibility
    case persistenceFailure, missingProcessIdentifier, unentitled, malformedActivityIdentifier, reconnectNotPermitted
    public static var errorDomain: String { "com.apple.ActivityKit.ActivityAuthorization" }
    public var errorCode: Int { position }
    public var failureReason: String? { nil }
    public var recoverySuggestion: String? { nil }
    private var position: Int {
        let all: [Self] = [.attributesTooLarge, .unsupported, .denied, .globalMaximumExceeded, .targetMaximumExceeded, .unsupportedTarget, .visibility,
                           .persistenceFailure, .missingProcessIdentifier, .unentitled, .malformedActivityIdentifier, .reconnectNotPermitted]
        return all.firstIndex(of: self)!
    }
}

// Frequent updates by push are a setting of iOS 16.2. Without it there are none, and that never changes. Grok asks at launch.
extension ActivityAuthorizationInfo {
    @_silgen_name("$s11ActivityKit0A17AuthorizationInfoC21frequentPushesEnabledSbvg")
    public func encoreFrequentPushes() -> Bool { false }
    @_silgen_name("$s11ActivityKit0A17AuthorizationInfoC29frequentPushEnablementUpdatesAC08FrequentfgH0Vvg")
    public func encoreFrequentPushUpdates() -> FrequentPushEnablementUpdates { FrequentPushEnablementUpdates() }

    public struct FrequentPushEnablementUpdates: AsyncSequence {
        public typealias Element = Bool
        public func makeAsyncIterator() -> Iterator { Iterator() }
        public struct Iterator: AsyncIteratorProtocol {
            public mutating func next() async -> Bool? {
                // Waits like the real one: an app that got nil at once might start over.
                while !Task.isCancelled { try? await Task.sleep(nanoseconds: 3_600_000_000_000) }
                return nil
            }
        }
    }
}

extension Activity {
    @_silgen_name("$s11ActivityKit0A0C7request10attributes7content8pushTypeACyxGx_AA0A7ContentVy0H5StateQzGAA04PushG0VSgtKFZ")
    public static func encoreRequest(attributes: Attributes, content: ActivityContent<Attributes.ContentState>, pushType: PushType?) throws -> Activity<Attributes> {
        try request(attributes: attributes, contentState: content.state, pushType: pushType)
    }

    @_silgen_name("$s11ActivityKit0A0C7contentAA0A7ContentVy0D5StateQzGvgTj")
    public func encoreContent() -> ActivityContent<Attributes.ContentState> {
        ActivityContent(state: contentState, staleDate: nil)
    }

    @_silgen_name("$s11ActivityKit0A0C6updateyyAA0A7ContentVy0D5StateQzGYaFTj")
    public func encoreUpdate(_ content: ActivityContent<Attributes.ContentState>) async {
        await update(using: content.state)
    }

    @_silgen_name("$s11ActivityKit0A0C6update_18alertConfigurationyAA0A7ContentVy0F5StateQzG_AA05AlertE0VSgtYaFTj")
    public func encoreUpdate(_ content: ActivityContent<Attributes.ContentState>, alertConfiguration: AlertConfiguration?) async {
        await update(using: content.state, alertConfiguration: alertConfiguration)
    }

    @_silgen_name("$s11ActivityKit0A0C3end_15dismissalPolicyyAA0A7ContentVy0F5StateQzGSg_AA0a11UIDismissalE0VtYaFTj")
    public func encoreEnd(_ content: ActivityContent<Attributes.ContentState>?, dismissalPolicy: ActivityUIDismissalPolicy) async {
        await end(using: content?.state, dismissalPolicy: dismissalPolicy)
    }

    @_silgen_name("$s11ActivityKit0A0C14contentUpdatesAC07ContentD0Vyx_GvgTj")
    public func encoreContentUpdates() -> ContentUpdates { ContentUpdates(base: contentStateUpdates) }

    public struct ContentUpdates: AsyncSequence {
        public typealias Element = ActivityContent<Attributes.ContentState>
        let base: ContentStateUpdates
        public func makeAsyncIterator() -> Iterator { Iterator(base: base.makeAsyncIterator()) }
        public struct Iterator: AsyncIteratorProtocol {
            let base: ContentStateUpdates.Iterator
            public func next() async -> ActivityContent<Attributes.ContentState>? {
                guard let state = await base.next() else { return nil }
                return ActivityContent(state: state, staleDate: nil)
            }
        }
    }
}
