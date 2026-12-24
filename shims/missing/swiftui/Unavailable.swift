// ContentUnavailableView: a large symbol, a title, a line of explanation and buttons, in the middle of an empty screen.
import SwiftUI

private struct EncoreUnavailableLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 12) {
            configuration.icon.font(.system(size: 48)).imageScale(.medium).foregroundColor(.secondary)
            configuration.title.font(.title2.bold())
        }
    }
}

@available(iOS 17.0, *)
@MainActor @preconcurrency public struct ContentUnavailableView<Label: View, Description: View, Actions: View>: View {
    let label: Label
    let description: Description
    let actions: Actions
    nonisolated public init(@ViewBuilder label: () -> Label, @ViewBuilder description: () -> Description = { EmptyView() },
                            @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        (self.label, self.description, self.actions) = (label(), description(), actions())
    }
    public var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                label.labelStyle(EncoreUnavailableLabel())
                description.font(.subheadline).foregroundColor(.secondary)
            }
            VStack(spacing: 12) { actions }.font(.subheadline)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

@available(iOS 17.0, *)
extension EncoreSwiftUIMissing::ContentUnavailableView where Label == SwiftUI.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    nonisolated public init(_ title: LocalizedStringKey, systemImage name: String, description: Text? = nil) {
        self.init { SwiftUI.Label(title, systemImage: name) } description: { description } actions: { EmptyView() }
    }
    nonisolated public init<S: StringProtocol>(_ title: S, systemImage name: String, description: Text? = nil) {
        self.init { SwiftUI.Label(title, systemImage: name) } description: { description } actions: { EmptyView() }
    }
    nonisolated public init(_ title: LocalizedStringKey, image name: String, description: Text? = nil) {
        self.init { SwiftUI.Label(title, image: name) } description: { description } actions: { EmptyView() }
    }
    nonisolated public init<S: StringProtocol>(_ title: S, image name: String, description: Text? = nil) {
        self.init { SwiftUI.Label(title, image: name) } description: { description } actions: { EmptyView() }
    }
}

@available(iOS 17.0, *)
public struct SearchUnavailableContent {
    @MainActor @preconcurrency public struct Label: View {
        let query: String
        public var body: some View {
            SwiftUI.Label { query.isEmpty ? Text("No Results") : Text("No Results for “\(query)”") } icon: { Image(systemName: "magnifyingglass") }
        }
    }
    @MainActor @preconcurrency public struct Description: View {
        public var body: some View { Text("Check the spelling or try a new search.") }
    }
    @MainActor @preconcurrency public struct Actions: View {
        public var body: some View { EmptyView() }
    }
}
@available(iOS 17.0, *)
extension EncoreSwiftUIMissing::ContentUnavailableView where Label == EncoreSwiftUIMissing::SearchUnavailableContent.Label,
    Description == EncoreSwiftUIMissing::SearchUnavailableContent.Description, Actions == EncoreSwiftUIMissing::SearchUnavailableContent.Actions {
    @MainActor public static var search: EncoreSwiftUIMissing::ContentUnavailableView<Label, Description, Actions> { search(text: "") }
    @MainActor public static func search(text: String) -> EncoreSwiftUIMissing::ContentUnavailableView<Label, Description, Actions> {
        .init(label: { Label(query: text) }, description: { Description() }, actions: { Actions() })
    }
}
