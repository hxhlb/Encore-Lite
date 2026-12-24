// The rest of what apps for iOS 18 use from SwiftUI without a check. Apple's names for these are in wanted.txt.
import SwiftUI
import UIKit

@available(iOS 17.0, *)
extension Picker {
    public init<V: View>(selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label,
                         @ViewBuilder currentValueLabel: () -> V) {
        self.init(selection: selection, content: content, label: label)
    }
}

extension EnvironmentValues {
    public var navigationIndicatorVisibility: Visibility {
        @_silgen_name("$s7SwiftUI17EnvironmentValuesV29navigationIndicatorVisibilityAA0G0Ovg") get { .automatic }
        @_silgen_name("$s7SwiftUI17EnvironmentValuesV29navigationIndicatorVisibilityAA0G0Ovs") set {}
    }
}

// Reported by views that lay out text themselves; iOS 16's Text never sets it, so readers see no layouts.
@available(iOS 17.0, *)
extension Text {
    public struct LayoutKey: PreferenceKey {
        public struct AnchoredLayout: Equatable {
            public static func == (lhs: AnchoredLayout, rhs: AnchoredLayout) -> Bool { lhs.origin == rhs.origin }
            public var origin: Anchor<CGPoint>
            public var layout: Text.EncoreSwiftUIMissing::Layout
        }
        public static var defaultValue: [AnchoredLayout] { [] }
        public static func reduce(value: inout [AnchoredLayout], nextValue: () -> [AnchoredLayout]) { value += nextValue() }
    }
}
@available(iOS 17.0, *)
extension Text.EncoreSwiftUIMissing::Layout {
    public var isTruncated: Bool { false }
}
@available(iOS 17.0, *)
extension Text.EncoreSwiftUIMissing::Layout.Line {
    public var origin: CGPoint { get { .zero } set {} }
    public var typographicBounds: Text.EncoreSwiftUIMissing::Layout.TypographicBounds { .init() }
}
@available(iOS 17.0, *)
extension Text.EncoreSwiftUIMissing::Layout.Run {
    public var typographicBounds: Text.EncoreSwiftUIMissing::Layout.TypographicBounds { .init() }
}
@available(iOS 17.0, *)
extension GraphicsContext {
    public func draw(_ line: Text.EncoreSwiftUIMissing::Layout.Line, options: Text.EncoreSwiftUIMissing::Layout.DrawingOptions = .init()) {}
    public func draw(_ run: Text.EncoreSwiftUIMissing::Layout.Run, options: Text.EncoreSwiftUIMissing::Layout.DrawingOptions = .init()) {}
}

@available(iOS 17.0, *)
extension EncoreSwiftUIMissing::Shader {
    public struct UsageType { public static var colorEffect: UsageType { UsageType() } }
    public func compile(as type: UsageType) async throws {}
}
@available(iOS 17.0, *)
extension EncoreSwiftUIMissing::Shader.Argument {
    public static func floatArray(_ values: [Float]) -> Self { Self(storage: .floats(values)) }
    public static func image(_ image: Image) -> Self { Self(storage: .floats([])) }
}

// Drawn as the average of its colors: iOS 16 has no mesh gradient.
@available(iOS 17.0, *)
public struct MeshGradient: ShapeStyle {
    public enum Locations { case points([SIMD2<Float>]), bezierPoints([SIMD2<Float>]) }
    public enum Colors { case colors([Color]), resolvedColors([Color]) }
    let color: Color
    public init(width: Int, height: Int, locations: Locations, colors: Colors, background: Color, smoothsColors: Bool,
                colorSpace: Gradient.ColorSpace) {
        let all: [Color] = switch colors { case .colors(let c), .resolvedColors(let c): c }
        var sum = (0.0, 0.0, 0.0, 0.0)
        for one in all {
            var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            UIColor(one).getRed(&r, green: &g, blue: &b, alpha: &a)
            sum = (sum.0 + r, sum.1 + g, sum.2 + b, sum.3 + a)
        }
        let n = Double(max(all.count, 1))
        color = all.isEmpty ? background : Color(.sRGB, red: sum.0 / n, green: sum.1 / n, blue: sum.2 / n, opacity: sum.3 / n)
    }
    public func _apply(to shape: inout _ShapeStyle_Shape) { color._apply(to: &shape) }
    public static func _apply(to type: inout _ShapeStyle_ShapeType) { Color._apply(to: &type) }
}
