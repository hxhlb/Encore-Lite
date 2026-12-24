import SwiftUI

// More of iOS 17's visual effects (Subview.swift has the protocol), and scroll transitions.
extension VisualEffect {
    @_silgen_name("$s7SwiftUI12VisualEffectPAAE08rotationD0_6anchorQrAA5AngleV_AA9UnitPointVtF")
    public func encoreRotation(_ angle: Angle, anchor: UnitPoint) -> some VisualEffect {
        var result = parameters
        result.angle += angle
        result.anchor = anchor
        return result
    }
    @_silgen_name("$s7SwiftUI12VisualEffectPAAE09transformD0yQrSo17CGAffineTransformVF")
    public func encoreTransform(_ transform: CGAffineTransform) -> some VisualEffect {
        var result = parameters
        result.transform = result.transform.concatenating(transform)
        return result
    }
    @_silgen_name("$s7SwiftUI12VisualEffectPAAE4blur6radius6opaqueQr12CoreGraphics7CGFloatV_SbtF")
    public func encoreBlur(radius: CGFloat, opaque: Bool) -> some VisualEffect {
        var result = parameters
        result.blur += radius
        return result
    }
}

// Scrolled content is shown as it is when fully visible: iOS 16 does not report where a view is within its scroll view.
@frozen public enum ScrollTransitionPhase: Hashable {
    case topLeading, identity, bottomTrailing
    public var value: Double { self == .topLeading ? -1 : self == .identity ? 0 : 1 }
    public var isIdentity: Bool {
        @_silgen_name("$s7SwiftUI21ScrollTransitionPhaseO10isIdentitySbvg") get { self == .identity }
    }
}
public struct ScrollTransitionConfiguration {
    public static var animated: Self { Self() }
    public static func animated(_ animation: Animation = .default) -> Self { Self() }
    public static var interactive: Self { Self() }
    public static var identity: Self { Self() }
    public func animation(_ animation: Animation) -> Self { self }
    public static func encoreInteractive() -> Self { Self() }
    @available(iOS 17.0, *)
    public static func interactive(timingCurve: SwiftUI.UnitCurve = .easeInOut) -> Self { Self() }
    public func threshold(_ threshold: Threshold) -> Self { self }
    public struct Threshold {
        public static var centered: Self { Self() }
        public static var visible: Self { Self() }
        public func interpolated(towards other: Self, amount: Double) -> Self { self }
        public func inset(by distance: Double) -> Self { self }
        public static var hidden: Self { Self() }
        public static func visible(_ amount: Double) -> Self { Self() }
    }
}
extension View {
    @_silgen_name("$s7SwiftUI4ViewPAAE16scrollTransition_4axis10transitionQrAA06ScrollE13ConfigurationV_AA4AxisOSgqd__AA17EmptyVisualEffectV_AA0hE5PhaseOtYbctAA0lM0Rd__lF")
    public func encoreScrollTransition<E: VisualEffect>(
        _ configuration: ScrollTransitionConfiguration, axis: Axis?,
        transition: @escaping @Sendable (EmptyVisualEffect, ScrollTransitionPhase) -> E) -> some View { self }
}

public struct LiftHoverEffect: CustomHoverEffect { public init() {} }
extension CustomHoverEffect where Self == LiftHoverEffect {
    public static var lift: Self { Self() }
}
extension VisualEffect {
    private func changed(_ change: (inout EffectParameters) -> Void) -> EffectParameters {
        var result = parameters
        change(&result)
        return result
    }
    public func brightness(_ amount: Double) -> some VisualEffect { changed { $0.brightness += amount } }
    public func contrast(_ amount: Double) -> some VisualEffect { changed { $0.contrast *= amount } }
    public func grayscale(_ amount: Double) -> some VisualEffect { changed { $0.grayscale = max($0.grayscale, amount) } }
    public func saturation(_ amount: Double) -> some VisualEffect { changed { $0.saturation *= amount } }
    public func hueRotation(_ angle: Angle) -> some VisualEffect { changed { $0.hue += angle } }
    public func blendMode(_ blendMode: BlendMode) -> some VisualEffect { changed { $0.blend = blendMode } }
    public func scaleEffect(_ scale: CGSize, anchor: UnitPoint = .center) -> some VisualEffect {
        changed { $0.sx *= scale.width; $0.sy *= scale.height; $0.anchor = anchor }
    }
    public func offset(_ offset: CGSize) -> some VisualEffect { encoreTransform(CGAffineTransform(translationX: offset.width, y: offset.height)) }
    // The perspective is lost: only the narrowing of the turned side is kept.
    public func rotation3DEffect(_ angle: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center,
                                 anchorZ: CGFloat = 0, perspective: CGFloat = 1) -> some VisualEffect {
        let narrow = max(0.001, abs(cos(angle.radians)))
        return encoreTransform(axis.z != 0 ? CGAffineTransform(rotationAngle: angle.radians)
                               : CGAffineTransform(scaleX: axis.y != 0 ? narrow : 1, y: axis.x != 0 ? narrow : 1))
    }
    @available(iOS 17.0, *)
    public func colorEffect(_ shader: SwiftUI.Shader, isEnabled: Bool = true) -> some VisualEffect { self }
    @available(iOS 17.0, *)
    public func distortionEffect(_ shader: SwiftUI.Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some VisualEffect { self }
}

public struct HighlightHoverEffect: CustomHoverEffect, Sendable { public init() {} }
extension CustomHoverEffect where Self == HighlightHoverEffect {
    public static var highlight: Self { Self() }
}

extension MatchedTransitionSourceConfiguration {
    public func background<S: ShapeStyle>(_ style: S) -> some MatchedTransitionSourceConfiguration { self }
    public func clipShape<S: Shape>(_ shape: S) -> some MatchedTransitionSourceConfiguration { self }
    public func shadow(color: Color = Color(.sRGBLinear, white: 0, opacity: 0.33), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0)
        -> some MatchedTransitionSourceConfiguration { self }
    @_silgen_name("$s7SwiftUI36MatchedTransitionSourceConfigurationPAAE10backgroundyQrAA5ColorVF")
    public func encoreBackground(_ color: Color) -> some MatchedTransitionSourceConfiguration { self }
}

// KeyEquivalent is not Equatable on iOS 16. Same layout, so this conformance stands in for the missing one (aliases.txt).
public struct EncoreKey: Hashable { var character: Character }

// Apps have the exact type of this result compiled in (it is inlinable in Apple's interface), so it must be this one.
// iOS 16 does not read the value: it has one spacing between the sections of a list.
extension View {
    @_silgen_name("$s7SwiftUI4ViewPAAE18listSectionSpacingyQrAA04ListeF0VF")
    public func listSectionSpacing(_ spacing: ListSectionSpacing) -> some View {
        modifier(_TraitWritingModifier<EncoreViews::ListSectionSpacingTraitKey>(value: spacing)).environment(\.listSectionSpacing, spacing)
    }
    @_silgen_name("$s7SwiftUI4ViewPAAE18listSectionSpacingyQr12CoreGraphics7CGFloatVF")
    public func encoreListSectionSpacing(_ spacing: CGFloat) -> some View {
        modifier(_TraitWritingModifier<EncoreViews::ListSectionSpacingTraitKey>(value: .custom(spacing)))
            .environment(\.listSectionSpacing, .custom(spacing))
    }
    public func badgeProminence(_ prominence: BadgeProminence) -> some View { environment(\.encoreBadgeProminence, prominence) }
    public func layoutDirectionBehavior(_ behavior: LayoutDirectionBehavior) -> some View { modifier(_LayoutDirectionBehaviorEffect(behavior: behavior)) }
}
