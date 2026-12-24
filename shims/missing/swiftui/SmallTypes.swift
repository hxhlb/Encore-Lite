// Small iOS 17 and 18 types: styles, gestures, options and environment values.
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Shapes and styles

@available(iOS 17.0, *)
@frozen public struct FillShapeView<Content: Shape, Style: ShapeStyle, Background: View>: EncoreSwiftUIMissing::ShapeView {
    @usableFromInline var view: ModifiedContent<_ShapeView<Content, Style>, _BackgroundModifier<Background>>
    public var shape: Content { view.content.shape }
    public var body: some View { view }
}
@available(iOS 17.0, *)
extension SwiftUI.StrokeShapeView: EncoreSwiftUIMissing::ShapeView {}

@available(iOS 17.0, *)
@frozen public struct LinkShapeStyle: ShapeStyle {
    public init() {}
    public func _apply(to shape: inout _ShapeStyle_Shape) { Color(uiColor: .link)._apply(to: &shape) }
    public static func _apply(to type: inout _ShapeStyle_ShapeType) { Color._apply(to: &type) }
}
@available(iOS 17.0, *)
@frozen public struct PlaceholderTextShapeStyle: ShapeStyle {
    public init() {}
    public func _apply(to shape: inout _ShapeStyle_Shape) { Color(uiColor: .placeholderText)._apply(to: &shape) }
    public static func _apply(to type: inout _ShapeStyle_ShapeType) { Color._apply(to: &type) }
}
@available(iOS 17.0, *)
@frozen public struct FillShapeStyle: ShapeStyle {
    public init() {}
    public func _apply(to shape: inout _ShapeStyle_Shape) { Color(uiColor: .systemFill)._apply(to: &shape) }
    public static func _apply(to type: inout _ShapeStyle_ShapeType) { Color._apply(to: &type) }
}
@available(iOS 17.0, *)
@frozen public struct SeparatorShapeStyle: ShapeStyle {
    public init() {}
    public func _apply(to shape: inout _ShapeStyle_Shape) { Color(uiColor: .separator)._apply(to: &shape) }
    public static func _apply(to type: inout _ShapeStyle_ShapeType) { Color._apply(to: &type) }
}

struct EncoreSizedShape<Base: Shape>: Shape {
    let base: Base, size: CGSize, anchor: UnitPoint
    func path(in rect: CGRect) -> Path {
        base.path(in: CGRect(x: rect.minX + (rect.width - size.width) * anchor.x, y: rect.minY + (rect.height - size.height) * anchor.y,
                             width: size.width, height: size.height))
    }
}
extension Shape {
    @available(iOS 17.0, *)
    public func size(_ size: CGSize, anchor: UnitPoint) -> some Shape { EncoreSizedShape(base: self, size: size, anchor: anchor) }
    @available(iOS 17.0, *)
    public func size(width: CGFloat, height: CGFloat, anchor: UnitPoint) -> some Shape {
        EncoreSizedShape(base: self, size: CGSize(width: width, height: height), anchor: anchor)
    }
}

@available(iOS 17.0, *)
public struct PalettePickerStyle: PickerStyle {
    public init() {}
    public static func _makeView<S: Hashable>(value: _GraphValue<_PickerValue<Self, S>>, inputs: _ViewInputs) -> _ViewOutputs {
        SegmentedPickerStyle._makeView(value: value[\.encoreSegmented], inputs: inputs)
    }
    public static func _makeViewList<S: Hashable>(value: _GraphValue<_PickerValue<Self, S>>, inputs: _ViewListInputs) -> _ViewListOutputs {
        SegmentedPickerStyle._makeViewList(value: value[\.encoreSegmented], inputs: inputs)
    }
}
extension _PickerValue {
    // Both styles are empty values, so the picker's fields are the same.
    var encoreSegmented: _PickerValue<SegmentedPickerStyle, SelectionValue> {
        withUnsafePointer(to: self) { UnsafeRawPointer($0).assumingMemoryBound(to: _PickerValue<SegmentedPickerStyle, SelectionValue>.self).pointee }
    }
}

@available(iOS 17.0, *)
@MainActor @preconcurrency public protocol TextEditorStyle {
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: EncoreSwiftUIMissing::TextEditorStyleConfiguration) -> Body
}
@available(iOS 17.0, *)
public struct TextEditorStyleConfiguration {}
@available(iOS 17.0, *)
public struct PlainTextEditorStyle: EncoreSwiftUIMissing::TextEditorStyle {
    nonisolated public init() {}
    public func makeBody(configuration: EncoreSwiftUIMissing::TextEditorStyleConfiguration) -> some View { EmptyView() }
}
@available(iOS 17.0, *)
public struct AutomaticTextEditorStyle: EncoreSwiftUIMissing::TextEditorStyle {
    nonisolated public init() {}
    public func makeBody(configuration: EncoreSwiftUIMissing::TextEditorStyleConfiguration) -> some View { EmptyView() }
}
@available(iOS 17.0, *)
extension View {
    // A plain editor is one without the editor's own background.
    public func textEditorStyle<S: EncoreSwiftUIMissing::TextEditorStyle>(_ style: S) -> some View {
        scrollContentBackground(style is EncoreSwiftUIMissing::PlainTextEditorStyle ? .hidden : .automatic)
    }
}

// MARK: - Rotation

@available(iOS 17.0, *)
public struct RotateGesture: Gesture {
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var rotation: Angle
        public var velocity: Angle
        public var startAnchor: UnitPoint
        public var startLocation: CGPoint
    }
    public var minimumAngleDelta: Angle
    public init(minimumAngleDelta: Angle = .degrees(1)) { self.minimumAngleDelta = minimumAngleDelta }
    public var body: _MapGesture<RotationGesture, Value> {
        RotationGesture(minimumAngleDelta: minimumAngleDelta).map {
            Value(time: Date(), rotation: $0, velocity: .zero, startAnchor: .center, startLocation: .zero)
        }
    }
}

// MARK: - A transition

private struct EncoreSlide: GeometryEffect {
    var fraction: CGFloat
    var animatableData: CGFloat {
        get { fraction }
        set { fraction = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: fraction * size.width, y: 0)) }
}
@available(iOS 17.0, *)
public struct SlideTransition: Transition {
    nonisolated public init() {}
    public func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(EncoreSlide(fraction: phase == .willAppear ? -1 : phase == .didDisappear ? 1 : 0))
    }
}

// MARK: - Directions

@available(iOS 17.0, *)
@frozen public enum HorizontalDirection: Int8, CaseIterable, Codable {
    case leading, trailing
}
@available(iOS 17.0, *)
@frozen public enum VerticalDirection: Int8, CaseIterable, Codable {
    case up, down
}

// MARK: - Environment

private struct EncoreRangeKey: EnvironmentKey { static var defaultValue: Any? { nil } }
private struct EncoreProminenceKey: EnvironmentKey { static var defaultValue: Any? { nil } }

@available(iOS 17.0, *)
extension Image {
    public struct DynamicRange: Hashable, Sendable {
        let level: Int
        public static var standard: Self { Self(level: 0) }
        public static var constrainedHigh: Self { Self(level: 1) }
        public static var high: Self { Self(level: 2) }
    }
    // iOS 16 shows every image in standard range.
    public func allowedDynamicRange(_ range: Image.EncoreSwiftUIMissing::DynamicRange?) -> Image { self }
}
@available(iOS 17.0, *)
public struct BackgroundProminence: Hashable, Sendable {
    let increases: Bool
    public static var standard: BackgroundProminence { BackgroundProminence(increases: false) }
    public static var increased: BackgroundProminence { BackgroundProminence(increases: true) }
}
@available(iOS 17.0, *)
extension EnvironmentValues {
    public var allowedDynamicRange: Image.EncoreSwiftUIMissing::DynamicRange? {
        get { self[EncoreRangeKey.self] as? Image.EncoreSwiftUIMissing::DynamicRange }
        set { self[EncoreRangeKey.self] = newValue }
    }
    public var backgroundProminence: EncoreSwiftUIMissing::BackgroundProminence {
        get { self[EncoreProminenceKey.self] as? EncoreSwiftUIMissing::BackgroundProminence ?? .standard }
        set { self[EncoreProminenceKey.self] = newValue }
    }
}

@available(iOS 17.0, *)
public struct FocusInteractions: OptionSet, Sendable {
    public var rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static var activate: FocusInteractions { FocusInteractions(rawValue: 1) }
    public static var edit: FocusInteractions { FocusInteractions(rawValue: 2) }
    public static var automatic: FocusInteractions { [.activate, .edit] }
}
@available(iOS 17.0, *)
public struct AccessibilityDirectTouchOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static var silentOnTouch: AccessibilityDirectTouchOptions { AccessibilityDirectTouchOptions(rawValue: 1) }
    public static var requiresActivation: AccessibilityDirectTouchOptions { AccessibilityDirectTouchOptions(rawValue: 2) }
}
@available(iOS 17.0, *)
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    public func accessibilityDirectTouch(_ isDirectTouchArea: Bool = true, options: EncoreSwiftUIMissing::AccessibilityDirectTouchOptions = [])
        -> ModifiedContent<Content, Modifier> {
        isDirectTouchArea ? accessibilityAddTraits(.allowsDirectInteraction) : accessibilityRemoveTraits(.allowsDirectInteraction)
    }
}
extension View {
    @available(iOS 17.0, *)
    public func accessibilityDirectTouch(_ isDirectTouchArea: Bool = true, options: EncoreSwiftUIMissing::AccessibilityDirectTouchOptions = [])
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        isDirectTouchArea ? accessibilityAddTraits(.allowsDirectInteraction) : accessibilityRemoveTraits(.allowsDirectInteraction)
    }
}
@available(iOS 17.0, *)
public struct TypesettingLanguage: Sendable, Equatable {
    let language: Locale.Language?
    public static var automatic: TypesettingLanguage { TypesettingLanguage(language: nil) }
    public static func explicit(_ language: Locale.Language) -> TypesettingLanguage { TypesettingLanguage(language: language) }
}

// MARK: - Modifiers

@available(iOS 17.0, *)
extension View {
    public func typesettingLanguage(_ language: EncoreSwiftUIMissing::TypesettingLanguage, isEnabled: Bool = true) -> some View { self }
    public func typesettingLanguage(_ language: Locale.Language, isEnabled: Bool = true) -> some View { self }
    public func focusable(_ isFocusable: Bool = true, interactions: EncoreSwiftUIMissing::FocusInteractions) -> some View { self }
    // The search field's own focus cannot be read or set on iOS 16.
    public func searchFocused(_ binding: FocusState<Bool>.Binding) -> some View { self }
    public func searchFocused<V: Hashable>(_ binding: FocusState<V>.Binding, equals value: V) -> some View { self }

    public func onContinuousHover(coordinateSpace: some CoordinateSpaceProtocol = .local,
                                  perform action: @escaping (HoverPhase) -> Void) -> some View {
        onContinuousHover(coordinateSpace: coordinateSpace.coordinateSpace as CoordinateSpace, perform: action)
    }

    public func fileExporter<D: FileDocument>(isPresented: Binding<Bool>, document: D?, contentTypes: [UTType] = [], defaultFilename: String? = nil,
                                              onCompletion: @escaping (Result<URL, any Error>) -> Void,
                                              onCancellation: @escaping () -> Void = {}) -> some View {
        fileExporter(isPresented: isPresented, document: document, contentType: contentTypes.first ?? D.writableContentTypes.first ?? .data,
                     defaultFilename: defaultFilename, onCompletion: onCompletion)
    }
}

// A collapsible section. iOS 16's Section has no place for the state, so its rows are always shown.
extension Section where Parent: View, Content: View, Footer == EmptyView {
    @available(iOS 17.0, *)
    public init(isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) {
        self.init(content: content, header: header)
    }
}

// MARK: - Builders of the iOS 27 SDK

// Its initializers of ForEach and Section are inlined and call these; the content may be anything a builder takes, not only
// views. iOS 16's initializers want views, so the value is made of views with the same layout.
private struct EncoreAnything<Content>: View {
    let content: Content
    var body: Never { fatalError() }
}
extension ForEach {
    fileprivate static func made(_ data: Data, _ id: KeyPath<Data.Element, ID>, _ content: @escaping (Data.Element) -> Content) -> Self {
        let made = ForEach<Data, ID, EncoreAnything<Content>>(data, id: id) { EncoreAnything(content: content($0)) }
        return withUnsafePointer(to: made) { UnsafeRawPointer($0).assumingMemoryBound(to: Self.self).pointee }
    }
    public static func create(_ data: Data, id: KeyPath<Data.Element, ID>, content: @escaping (Data.Element) -> Content) -> ForEach<Data, ID, Content> {
        made(data, id, content)
    }
}
extension ForEach where ID == Data.Element.ID, Data.Element: Identifiable {
    public static func create(_ data: Data, content: @escaping (Data.Element) -> Content) -> ForEach<Data, ID, Content> { made(data, \.id, content) }
}
extension ForEach where Data == Range<Int>, ID == Int {
    public static func create(_ data: Range<Int>, content: @escaping (Int) -> Content) -> ForEach<Data, ID, Content> { made(data, \.self, content) }
}
extension SwiftUI.Section {
    public static func create(isExpanded: Binding<Bool>? = nil, content: Content, header: Parent, footer: Footer) -> SwiftUI.Section<Parent, Content, Footer> {
        let made = SwiftUI.Section<EncoreAnything<Parent>, EncoreAnything<Content>, EncoreAnything<Footer>>(
            content: { EncoreAnything(content: content) }, header: { EncoreAnything(content: header) }, footer: { EncoreAnything(content: footer) })
        return withUnsafePointer(to: made) { UnsafeRawPointer($0).assumingMemoryBound(to: SwiftUI.Section<Parent, Content, Footer>.self).pointee }
    }
}

// MARK: The outline of a button's border, as a shape

@available(iOS 17.0, *)
extension ButtonBorderShape: Shape {
    nonisolated public func path(in rect: CGRect) -> Path {
        // Which one it is shows in its description only; anything else is drawn as buttons are by default.
        let kind = String(describing: self)
        if kind.contains("capsule") || kind.contains("circle") { return Capsule().path(in: rect) }
        return RoundedRectangle(cornerRadius: min(8, rect.height / 2), style: .continuous).path(in: rect)
    }
}
@available(iOS 17.0, *)
extension Shape where Self == ButtonBorderShape { public static var buttonBorder: ButtonBorderShape { .automatic } }

@available(iOS 17.0, *)
extension Label where Title == Text, Icon == Image {
    public init(_ titleKey: LocalizedStringKey, image resource: ImageResource) { self.init { Text(titleKey) } icon: { Image(name(of: resource), bundle: bundle(of: resource)) } }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, image resource: ImageResource) { self.init { Text(title) } icon: { Image(name(of: resource), bundle: bundle(of: resource)) } }
}
private func name(of resource: ImageResource) -> String { resource.name }
private func bundle(of resource: ImageResource) -> Bundle { resource.bundle }
