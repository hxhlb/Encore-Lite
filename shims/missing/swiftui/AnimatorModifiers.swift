// View.keyframeAnimator and View.phaseAnimator on the animators of Animators.swift.
//
// The app builds its content around a PlaceholderContentView<Self>. That type has no fields here: the transitions of the
// local baseline pass values of it around as such. What it shows travels in the environment, by the placeholder's type.
import SwiftUI

private struct EncorePlaceholders: EnvironmentKey { static var defaultValue: [ObjectIdentifier: AnyView] { [:] } }
extension EnvironmentValues {
    fileprivate var encorePlaceholders: [ObjectIdentifier: AnyView] {
        get { self[EncorePlaceholders.self] }
        set { self[EncorePlaceholders.self] = newValue }
    }
}

struct EncorePlaceholderReader: View {
    let owner: ObjectIdentifier
    private var table = Environment(\.encorePlaceholders)
    init(owner: ObjectIdentifier) { self.owner = owner }
    var body: some View { table.wrappedValue[owner] }
}

@available(iOS 17.0, *)
public struct PlaceholderContentView<Value>: View {
    init() {}
    public var body: some View { EncorePlaceholderReader(owner: ObjectIdentifier(Value.self)) }
}

@available(iOS 17.0, *)
extension View {
    private func encoreShown<V: View>(in view: V) -> some View {
        view.transformEnvironment(\.encorePlaceholders) { $0[ObjectIdentifier(Self.self)] = AnyView(self) }
    }

    public func keyframeAnimator<Value>(
        initialValue: Value, trigger: some Equatable,
        @ViewBuilder content: @escaping @Sendable (EncoreSwiftUIMissing::PlaceholderContentView<Self>, Value) -> some View,
        @EncoreSwiftUIMissing::KeyframesBuilder<Value> keyframes: @escaping (Value) -> some EncoreSwiftUIMissing::Keyframes<Value>
    ) -> some View {
        encoreShown(in: EncoreSwiftUIMissing::KeyframeAnimator(initialValue: initialValue, trigger: trigger,
                                                               content: { content(.init(), $0) }, keyframes: keyframes))
    }

    public func keyframeAnimator<Value>(
        initialValue: Value, repeating: Bool = true,
        @ViewBuilder content: @escaping @Sendable (EncoreSwiftUIMissing::PlaceholderContentView<Self>, Value) -> some View,
        @EncoreSwiftUIMissing::KeyframesBuilder<Value> keyframes: @escaping (Value) -> some EncoreSwiftUIMissing::Keyframes<Value>
    ) -> some View {
        encoreShown(in: EncoreSwiftUIMissing::KeyframeAnimator(initialValue: initialValue, repeating: repeating,
                                                               content: { content(.init(), $0) }, keyframes: keyframes))
    }

    public func phaseAnimator<Phase: Equatable>(
        _ phases: some Sequence<Phase>,
        @ViewBuilder content: @escaping (EncoreSwiftUIMissing::PlaceholderContentView<Self>, Phase) -> some View,
        animation: @escaping (Phase) -> Animation? = { _ in .default }
    ) -> some View {
        encoreShown(in: EncoreSwiftUIMissing::PhaseAnimator(phases, content: { content(.init(), $0) }, animation: animation))
    }

    public func phaseAnimator<Phase: Equatable>(
        _ phases: some Sequence<Phase>, trigger: some Equatable,
        @ViewBuilder content: @escaping (EncoreSwiftUIMissing::PlaceholderContentView<Self>, Phase) -> some View,
        animation: @escaping (Phase) -> Animation? = { _ in .default }
    ) -> some View {
        encoreShown(in: EncoreSwiftUIMissing::PhaseAnimator(phases, trigger: trigger, content: { content(.init(), $0) },
                                                            animation: animation))
    }
}
