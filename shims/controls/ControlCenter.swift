// Built as a separate WidgetKit module to get the SDK's resilient class
// metadata, shared getter and dispatch thunks. iOS 16 has no registered
// third-party controls. A reload therefore matches zero controls. Do not
// spend a home screen widget's timeline budget on a control request.
public class ControlCenter {
    public static let shared = ControlCenter()

    private init() {}

    // Muse asks for the list right after it starts.
    public func currentControls() async throws -> [ControlInfo] { [] }
    public func reloadControls(ofKind kind: String) {}
    public func reloadAllControls() {}
}

// No control exists, so nothing creates one of these. Apps need the type for the list above.
public struct ControlInfo: Identifiable, Hashable {
    public let kind: String
    public var id: String { kind }
}
