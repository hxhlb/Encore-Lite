// Controls that perform an app intent, outside a widget. Compiled with the ABI name _AppIntents_SwiftUI.
import AppIntents
import SwiftUI

@available(iOS 17.0, *)
extension Toggle {
    public init<I: AppIntent>(isOn: Bool, intent: I, @ViewBuilder label: () -> Label) {
        self.init(isOn: Binding(get: { isOn }, set: { _ in Task { _ = try? await intent.perform() } }), label: label)
    }
}
extension View {
    public func accessibilityAction<I: AppIntent>(_ kind: AccessibilityActionKind, intent: I)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityAction(kind) { Task { _ = try? await intent.perform() } }
    }
}
