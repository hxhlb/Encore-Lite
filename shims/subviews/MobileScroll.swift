#if ENCORE_MOBILE
import SwiftUI
import UIKit

private struct ScrollOptions: UIViewRepresentable {
    let paging: Bool?
    let flash: Bool
    var clips: Bool?
    final class Coordinator {
        weak var scroll: UIScrollView?
        var modified = false
        var originalPaging = false
        var originalRate: UIScrollView.DecelerationRate = .normal
        func restore() {
            guard modified else { return }
            modified = false
            scroll?.isPagingEnabled = originalPaging
            scroll?.decelerationRate = originalRate
            scroll = nil
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> ScrollProbe {
        let probe = ScrollProbe()
        probe.isSetting = true
        probe.isUserInteractionEnabled = false
        return probe
    }
    func updateUIView(_ view: ScrollProbe, context: Context) {
        let state = context.coordinator
        view.handle = { scroll in
            if state.scroll === scroll { return }
            if paging != nil { state.restore() }
            state.scroll = scroll
            if let paging {
                state.modified = true
                state.originalPaging = scroll.isPagingEnabled
                state.originalRate = scroll.decelerationRate
                if paging { scroll.isPagingEnabled = true }
                else { scroll.decelerationRate = .fast }
            }
            if let clips { scroll.clipsToBounds = clips }
            if flash { scroll.flashScrollIndicators() }
        }
        view.requestSample()
    }
    static func dismantleUIView(_ uiView: ScrollProbe, coordinator: Coordinator) {
        uiView.handle = nil
        coordinator.restore()
    }
}

/// scrollTargetBehavior(_:), whose types are in ../missing/swiftui/Scrolling.swift. Pages are UIKit's own; stopping at the views
/// of a stack, or where a behaviour of the app's says, is ScrollTargets.swift. `snap`: 0 few at a time, 1 one, 2 any, -1 not.
@_silgen_name("encore_scroll_behavior")
@MainActor public func encoreScrollBehavior(_ content: AnyView, _ paging: Bool, _ snap: Int, _ custom: Any?) -> AnyView {
    let kinds: [ScrollTargets.Snap] = [.few, .one, .free]
    return AnyView(content.background(ScrollOptions(paging: paging, flash: false)).snapping(kinds.indices.contains(snap) ? kinds[snap] : nil, custom: custom))
}

extension View {
    @_silgen_name("$s7SwiftUI4ViewPAAE18scrollClipDisabledyQrSbF")
    public func encoreScrollClip(_ disabled: Bool) -> some View { background(ScrollOptions(paging: nil, flash: false, clips: !disabled)) }
    @_silgen_name("$s7SwiftUI4ViewPAAE21scrollIndicatorsFlash8onAppearQrSb_tF")
    public func encoreFlash(onAppear: Bool) -> some View {
        background(ScrollOptions(paging: nil, flash: onAppear))
    }
    @_silgen_name("$s7SwiftUI4ViewPAAE21scrollIndicatorsFlash7triggerQrqd___tSQRd__lF")
    public func encoreFlashChange<Trigger: Equatable>(trigger: Trigger) -> some View {
        background(GeometryProbe(transform: { _ in trigger }, action: { _, _, scroll in scroll.flashScrollIndicators() }))
    }
    @_silgen_name("$s7SwiftUI4ViewPAAE14contentMargins_3forQr12CoreGraphics7CGFloatV_AA22ContentMarginPlacementVtF")
    public func encoreUniformMargin(_ length: CGFloat, for placement: ContentMarginPlacement) -> some View {
        modifier(SafeAreaPaddingModifier(edges: placement.indicatorsOnly ? [] : .all, insets: EdgeInsets(top: length, leading: length, bottom: length, trailing: length)))
    }
    @_silgen_name("$s7SwiftUI4ViewPAAE10onKeyPress_6phases6actionQrAA0E10EquivalentV_AA0eF0V6PhasesVAJ6ResultOAJctF")
    public func encoreKeyWithPhase(_ key: KeyEquivalent, phases: KeyPress.Phases,
                                   action: @escaping (KeyPress) -> KeyPress.Result) -> some View { self }
    @_silgen_name("$s7SwiftUI4ViewPAAE19hoverEffectDisabledyQrSbF")
    public func encoreHoverDisabled(_ disabled: Bool) -> some View { self }
    @_silgen_name("$s7SwiftUI4ViewPAAE20invalidatableContentyQrSbF")
    public func encoreInvalidatable(_ enabled: Bool) -> some View { self }
    @_silgen_name("$s7SwiftUI4ViewPAAE19simultaneousGesture_4name9isEnabledQrqd___SSSbtAA0E0Rd__lF")
    public func encoreNamedGesture<G: Gesture>(_ gesture: G, name: String, isEnabled: Bool) -> some View {
        simultaneousGesture(gesture, including: isEnabled ? .all : .subviews)
    }
    @_silgen_name("$s7SwiftUI4ViewPAAE19typesettingLanguage_9isEnabledQr10Foundation6LocaleV0E0V_SbtF")
    public func encoreTypeset(_ language: Locale.Language, isEnabled: Bool) -> some View { self }
}
#endif
