import SwiftUI
import UIKit

// scrollTransition (iOS 17): an effect a view has while it comes into its scroll view and leaves it. Measured against Apple's: the
// effect is asked for once for each phase, and what is drawn lies between them. At each end the way from hidden to the threshold counts
// from 0 to 1; a view that is larger than its scroll view is on its way at both ends at once.
@frozen public enum ScrollTransitionPhase: Hashable {
    case topLeading, identity, bottomTrailing
    public var value: Double { self == .topLeading ? -1 : self == .identity ? 0 : 1 }
    public var isIdentity: Bool {
        @_silgen_name("$s7SwiftUI21ScrollTransitionPhaseO10isIdentitySbvg") get { self == .identity }
    }
}

public struct ScrollTransitionConfiguration {
    enum Kind { case identity, interactive((Double) -> Double), animated(Animation) }
    var kind: Kind
    var limit: Threshold?

    public static var animated: Self { Self(kind: .animated(.default)) }
    public static func animated(_ animation: Animation = .default) -> Self { Self(kind: .animated(animation)) }
    public static var interactive: Self { encoreInteractive() }
    public static var identity: Self { Self(kind: .identity) }
    public func animation(_ animation: Animation) -> Self {
        if case .animated = kind { return Self(kind: .animated(animation), limit: limit) }
        return self
    }
    // The same curve as easeInOut's: a Bézier curve through (0.42, 0) and (0.58, 1).
    public static func encoreInteractive() -> Self { Self(kind: .interactive { x in encoreBezier(x, 0.42, 0, 0.58, 1) }) }
    @available(iOS 17.0, *)
    public static func interactive(timingCurve: SwiftUI.UnitCurve = .easeInOut) -> Self { Self(kind: .interactive { timingCurve.value(at: $0) }) }
    public func threshold(_ threshold: Threshold) -> Self { Self(kind: kind, limit: threshold) }

    public struct Threshold {
        indirect enum Kind { case centered, visible(Double), inset(Kind, Double), mixed(Kind, Kind, Double) }
        let kind: Kind
        public static var centered: Self { Self(kind: .centered) }
        public static var visible: Self { Self(kind: .visible(1)) }
        public static var hidden: Self { Self(kind: .visible(0)) }
        public static func visible(_ amount: Double) -> Self { Self(kind: .visible(amount)) }
        public func interpolated(towards other: Self, amount: Double) -> Self { Self(kind: .mixed(kind, other.kind, amount)) }
        public func inset(by distance: Double) -> Self { Self(kind: .inset(kind, distance)) }

        /// How far the middle of a view may be from the middle of its scroll view.
        static func distance(_ kind: Kind, _ view: Double, _ container: Double) -> Double {
            switch kind {
            case .centered: return 0
            case .visible(let amount): return (container + view) / 2 - amount * view
            case .inset(let kind, let by): return max(0, distance(kind, view, container) - by)
            case .mixed(let a, let b, let amount): return distance(a, view, container) * (1 - amount) + distance(b, view, container) * amount
            }
        }
    }

    /// How much of the hidden phase shows for a view whose middle is `offset` beyond the container's, towards the end in question.
    func share(_ offset: Double, _ view: Double, _ container: Double) -> Double {
        let hidden = (container + view) / 2
        func progress(_ kind: Threshold.Kind) -> Double? {
            let way = hidden - Threshold.distance(kind, view, container)
            return way > 0 ? (hidden - offset) / way : nil
        }
        switch kind {
        case .identity: return 0
        case .interactive(let curve):
            return 1 - curve(min(1, max(0, progress(limit?.kind ?? .visible(1)) ?? 0)))
        case .animated:
            return (progress(limit?.kind ?? .visible(0.5)) ?? 1) >= 1 - 1e-6 ? 0 : 1
        }
    }
    var animates: Animation? { if case .animated(let animation) = kind { return animation }; return nil }
}

private func encoreBezier(_ x: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
    if x <= 0 { return 0 }
    if x >= 1 { return 1 }
    func at(_ t: Double, _ a: Double, _ b: Double) -> Double { let u = 1 - t; return 3 * u * u * t * a + 3 * u * t * t * b + t * t * t }
    var low = 0.0, high = 1.0
    for _ in 0..<30 { let middle = (low + high) / 2; if at(middle, x1, x2) < x { low = middle } else { high = middle } }
    return at((low + high) / 2, y1, y2)
}

private struct ScrollShares: Equatable { var top = 0.0, bottom = 0.0 }

private struct ScrollTransition<Effect: VisualEffect>: ViewModifier {
    let top: ScrollTransitionConfiguration, bottom: ScrollTransitionConfiguration, axis: Axis?
    let transition: @Sendable (EmptyVisualEffect, ScrollTransitionPhase) -> Effect
    var shares = SwiftUI.State(initialValue: ScrollShares()), again = SwiftUI.State(initialValue: 0)
    @Environment(\.layoutDirection) private var direction

    func body(content: Content) -> some View {
        let now = shares.wrappedValue, turn = again.wrappedValue, right = direction == .rightToLeft
        let rest = transition(EmptyVisualEffect(), .identity).parameters
        var shown = rest
        if now.top > 0 { shown = rest.mixed(with: transition(EmptyVisualEffect(), .topLeading).parameters, now.top) }
        if now.bottom > 0 {
            let other = rest.mixed(with: transition(EmptyVisualEffect(), .bottomTrailing).parameters, now.bottom)
            if now.top > 0 {
                let opacity = rest.opacity > 0 ? shown.opacity * other.opacity / rest.opacity : 0
                if now.bottom > now.top { shown = other }
                shown.opacity = opacity
            } else { shown = other }
        }
        return content.modifier(EffectOutput(p: shown)).onGeometryChange(for: ScrollShares.self) { [top, bottom, axis] proxy in
            _ = turn
            let place = proxy.frame(in: .global)
            return MainActor.assumeIsolatedAnyway {
                guard let scroll = ScrollSpace.scroll(around: place, axis: axis) else { return ScrollShares() }
                let space = ScrollSpace.container(scroll)
                let across = axis.map { $0 == .horizontal } ?? (scroll.contentSize.width > scroll.bounds.width + 0.5 && scroll.contentSize.height <= scroll.bounds.height + 0.5)
                var offset = across ? place.midX - space.midX : place.midY - space.midY
                if across, right { offset = -offset }
                let size = across ? place.width : place.height, length = across ? space.width : space.height
                guard size > 0, length > 0 else { return ScrollShares() }
                return ScrollShares(top: top.share(-offset, size, length), bottom: bottom.share(offset, size, length))
            }
        } action: { new in
            let old = shares.wrappedValue
            let animation = new.top != old.top ? top.animates : new.bottom != old.bottom ? bottom.animates : nil
            if let animation, again.wrappedValue > 0 { withAnimation(animation) { shares.wrappedValue = new } } else { shares.wrappedValue = new }
        }
        // The scroll view may not have been there when the place was first asked for.
        .onAppear { DispatchQueue.main.async { again.wrappedValue += 1 } }
    }
}

extension View {
    @_silgen_name("$s7SwiftUI4ViewPAAE16scrollTransition_4axis10transitionQrAA06ScrollE13ConfigurationV_AA4AxisOSgqd__AA17EmptyVisualEffectV_AA0hE5PhaseOtYbctAA0lM0Rd__lF")
    public func encoreScrollTransition<E: VisualEffect>(
        _ configuration: ScrollTransitionConfiguration, axis: Axis?,
        transition: @escaping @Sendable (EmptyVisualEffect, ScrollTransitionPhase) -> E) -> some View {
        modifier(ScrollTransition(top: configuration, bottom: configuration, axis: axis, transition: transition))
    }
    @_silgen_name("$s7SwiftUI4ViewPAAE16scrollTransition10topLeading14bottomTrailing4axis10transitionQrAA06ScrollE13ConfigurationV_AjA4AxisOSgqd__AA17EmptyVisualEffectV_AA0lE5PhaseOtYbctAA0pQ0Rd__lF")
    public func encoreScrollTransition<E: VisualEffect>(
        topLeading: ScrollTransitionConfiguration, bottomTrailing: ScrollTransitionConfiguration, axis: Axis?,
        transition: @escaping @Sendable (EmptyVisualEffect, ScrollTransitionPhase) -> E) -> some View {
        modifier(ScrollTransition(top: topLeading, bottom: bottomTrailing, axis: axis, transition: transition))
    }
}
