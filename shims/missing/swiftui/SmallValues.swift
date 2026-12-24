// Values and small functions newer than iOS 16 that have a direct equivalent there.
import SwiftUI

extension KeyEquivalent {
    @_silgen_name("$s7SwiftUI13KeyEquivalentV2eeoiySbAC_ACtFZ")
    public static func encoreEqual(_ lhs: KeyEquivalent, _ rhs: KeyEquivalent) -> Bool { lhs.character == rhs.character }
}

extension ContentTransition {
    @_silgen_name("$s7SwiftUI17ContentTransitionV11numericText5valueACSd_tFZ")
    public static func encoreNumericText(value: Double) -> ContentTransition { .numericText(countsDown: false) }
}

extension AccessibilityTraits {
    public static var isToggle: AccessibilityTraits {
        @_silgen_name("$s7SwiftUI19AccessibilityTraitsV8isToggleACvgZ") get { .isButton }
    }
}

extension UIViewRepresentableContext {
    // The changes are made at once: a SwiftUI animation cannot drive UIKit on iOS 16.
    @MainActor @_silgen_name("$s7SwiftUI26UIViewRepresentableContextV7animate7changes10completionyyyXE_yycSgtF")
    public func encoreAnimate(changes: () -> Void, completion: (() -> Void)?) {
        changes()
        completion?()
    }
}

// The selection of a text field is not reported or applied: iOS 16's TextField has no place for it.
@available(iOS 18.0, *)
public struct TextSelection: Equatable, Hashable {
    public enum Indices: Equatable, Hashable {
        case selection(Range<String.Index>)
        case multiSelection(RangeSet<String.Index>)
    }
    public var indices: Indices
    public init(range: Range<String.Index>) { indices = .selection(range) }
    public init(insertionPoint: String.Index) { indices = .selection(insertionPoint..<insertionPoint) }
    public init(ranges: RangeSet<String.Index>) { indices = .multiSelection(ranges) }
    public var isInsertion: Bool { if case .selection(let range) = indices { range.isEmpty } else { false } }
}

@available(iOS 18.0, *)
extension TextField {
    public init(text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text?, axis: Axis?, @ViewBuilder label: () -> Label) {
        if let axis { self.init(text: text, prompt: prompt, axis: axis, label: label) } else { self.init(text: text, prompt: prompt, label: label) }
    }
}
@available(iOS 18.0, *)
extension TextField where Label == Text {
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text? = nil, axis: Axis? = nil) {
        self.init(text: text, selection: selection, prompt: prompt, axis: axis) { Text(titleKey) }
    }
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text?, axis: Axis?) {
        self.init(text: text, selection: selection, prompt: prompt, axis: axis) { Text(title) }
    }
}

@available(iOS 17.0, *)
extension Color.EncoreSwiftUIMissing::Resolved: @retroactive Animatable {
    public typealias AnimatableData = AnimatablePair<Float, AnimatablePair<Float, AnimatablePair<Float, Float>>>
    public var animatableData: AnimatableData {
        get { .init(linearRed, .init(linearGreen, .init(linearBlue, opacity))) }
        set { (linearRed, linearGreen, linearBlue, opacity) = (newValue.first, newValue.second.first, newValue.second.second.first, newValue.second.second.second) }
    }
}

@available(iOS 17.0, *)
extension Color {
    @_silgen_name("$s7SwiftUI5ColorVyA2C8ResolvedVcfC")
    public init(encoreResolved c: Color.EncoreSwiftUIMissing::Resolved) {
        self.init(.sRGB, red: Double(c.red), green: Double(c.green), blue: Double(c.blue), opacity: Double(c.opacity))
    }
}

extension UIViewControllerRepresentableContext {
    @MainActor @_silgen_name("$s7SwiftUI36UIViewControllerRepresentableContextV7animate7changes10completionyyyXE_yycSgtF")
    public func encoreAnimate(changes: () -> Void, completion: (() -> Void)?) {
        changes()
        completion?()
    }
}
