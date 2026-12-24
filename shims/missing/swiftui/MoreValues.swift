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

