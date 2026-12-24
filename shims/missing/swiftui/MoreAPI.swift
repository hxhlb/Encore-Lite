// Smaller parts of iOS 17 and 18: conformances of this library's own types, other spellings of what iOS 16 has, and settings
// that have nothing to act on here.
import SwiftUI
import UIKit
import CoreTransferable
import Observation
import UniformTypeIdentifiers

// MARK: - Conformances

@available(iOS 17.0, *)
extension Color.EncoreSwiftUIMissing::Resolved: ShapeStyle, CustomStringConvertible {
    public func _apply(to shape: inout _ShapeStyle_Shape) { AnyShapeStyle(Color(encoreResolved: self))._apply(to: &shape) }
    public static func _apply(to type: inout _ShapeStyle_ShapeType) { AnyShapeStyle._apply(to: &type) }
    public var description: String {
        func byte(_ value: Float) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X%02X", byte(red), byte(green), byte(blue), byte(opacity))
    }
}
@available(iOS 17.0, *)
extension EncoreSwiftUIMissing::ScrollTarget: Hashable {
    public static func == (a: Self, b: Self) -> Bool { a.rect == b.rect && a.anchor == b.anchor }
    public func hash(into hasher: inout Hasher) {
        for number in [rect.minX, rect.minY, rect.width, rect.height] { hasher.combine(number) }
        hasher.combine(anchor)
    }
}
@available(iOS 17.0, *)
extension EncoreSwiftUIMissing::Shader {
    public struct UsageType: Hashable, Sendable {
        let kind: EncoreShaderKind
        public static let shapeStyle = UsageType(kind: .fill), colorEffect = UsageType(kind: .color)
        public static let distortionEffect = UsageType(kind: .distortion), layerEffect = UsageType(kind: .layer)
    }
    /// Makes the program before it is needed.
    public func compile(as type: UsageType) async throws {
        let shader = self
        await withCheckedContinuation { done in
            DispatchQueue.global(qos: .userInitiated).async {
                _ = EncoreShaders.shared.program(shader, type.kind, wait: true)
                done.resume()
            }
        }
    }
}

// Apps have the use of this one compiled in; it only knows how far in it is.
@available(iOS 17.0, *)
extension ButtonBorderShape {
    @frozen public struct _Inset: InsettableShape {
        public var amount: CGFloat
        public init(amount: CGFloat) { self.amount = amount }
        nonisolated public func path(in rect: CGRect) -> Path {
            let inner = rect.insetBy(dx: amount, dy: amount)
            return inner.isNull ? Path() : RoundedRectangle(cornerRadius: min(8, inner.height / 2), style: .continuous).path(in: inner)
        }
        nonisolated public var animatableData: CGFloat { get { amount } set { amount = newValue } }
        nonisolated public func inset(by amount: CGFloat) -> _Inset { _Inset(amount: self.amount + amount) }
    }
}

// MARK: - Drawing

@available(iOS 17.0, *)
extension GraphicsContext.Shading {
    public static func meshGradient(_ gradient: EncoreSwiftUIMissing::MeshGradient) -> GraphicsContext.Shading { .style(gradient) }
    public static func shader(_ shader: EncoreSwiftUIMissing::Shader, bounds: CGRect = .zero) -> GraphicsContext.Shading { .style(shader) }
}
// A context has no place for a program of its own; what is drawn stays as it is.
@available(iOS 17.0, *)
extension GraphicsContext.Filter {
    public static func colorShader(_ shader: EncoreSwiftUIMissing::Shader) -> GraphicsContext.Filter { .brightness(0) }
    public static func distortionShader(_ shader: EncoreSwiftUIMissing::Shader, maxSampleOffset: CGSize) -> GraphicsContext.Filter { .brightness(0) }
    public static func layerShader(_ shader: EncoreSwiftUIMissing::Shader, maxSampleOffset: CGSize) -> GraphicsContext.Filter { .brightness(0) }
}

// MARK: - Controls

@available(iOS 17.0, *)
extension Picker {
    public init<C: RandomAccessCollection>(sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label,
                                           @ViewBuilder currentValueLabel: () -> some View) {
        self.init(sources: sources, selection: selection, content: content, label: label)
    }
}
@available(iOS 17.0, *)
extension Picker where Label == Text {
    public init(_ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View) {
        self.init(titleKey, selection: selection, content: content)
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View) {
        self.init(title, selection: selection, content: content)
    }
    public init<C: RandomAccessCollection>(_ titleKey: LocalizedStringKey, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
                                           @ViewBuilder currentValueLabel: () -> some View) {
        self.init(titleKey, sources: sources, selection: selection, content: content)
    }
    @_disfavoredOverload public init<C: RandomAccessCollection, S: StringProtocol>(_ title: S, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
                                                                                   @ViewBuilder currentValueLabel: () -> some View) {
        self.init(title, sources: sources, selection: selection, content: content)
    }
}
private extension ImageResource { var label: Image { Image(name, bundle: bundle) } }
@available(iOS 17.0, *)
extension Picker where Label == SwiftUI.Label<Text, Image> {
    public init(_ titleKey: LocalizedStringKey, image: ImageResource, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View) {
        self.init(selection: selection, content: content) { SwiftUI.Label { Text(titleKey) } icon: { image.label } }
    }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, image: ImageResource, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View) {
        self.init(selection: selection, content: content) { SwiftUI.Label { Text(title) } icon: { image.label } }
    }
    public init<C: RandomAccessCollection>(_ titleKey: LocalizedStringKey, image: ImageResource, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content)
        where C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content) { SwiftUI.Label { Text(titleKey) } icon: { image.label } }
    }
    @_disfavoredOverload public init<C: RandomAccessCollection, S: StringProtocol>(_ title: S, image: ImageResource, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content)
        where C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content) { SwiftUI.Label { Text(title) } icon: { image.label } }
    }
    public init<C: RandomAccessCollection>(_ titleKey: LocalizedStringKey, image: ImageResource, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
                                           @ViewBuilder currentValueLabel: () -> some View) where C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content) { SwiftUI.Label { Text(titleKey) } icon: { image.label } }
    }
    @_disfavoredOverload public init<C: RandomAccessCollection, S: StringProtocol>(_ title: S, image: ImageResource, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
                                                                                   @ViewBuilder currentValueLabel: () -> some View) where C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content) { SwiftUI.Label { Text(title) } icon: { image.label } }
    }
}
@available(iOS 17.0, *)
extension Toggle where Label == SwiftUI.Label<Text, Image> {
    public init<C: RandomAccessCollection>(_ titleKey: LocalizedStringKey, image: ImageResource, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>) {
        self.init(sources: sources, isOn: isOn) { SwiftUI.Label { Text(titleKey) } icon: { image.label } }
    }
    @_disfavoredOverload public init<S: StringProtocol, C: RandomAccessCollection>(_ title: S, image: ImageResource, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>) {
        self.init(sources: sources, isOn: isOn) { SwiftUI.Label { Text(title) } icon: { image.label } }
    }
}

// MARK: - Values kept for an app

/// A date as iOS 16's storage can keep it, laid out like the date itself.
private struct EncoreKeptDate: RawRepresentable {
    let date: Date
    init(_ date: Date) { self.date = date }
    init?(rawValue: String) {
        guard let seconds = Double(rawValue) else { return nil }
        date = Date(timeIntervalSinceReferenceDate: seconds)
    }
    var rawValue: String { String(date.timeIntervalSinceReferenceDate) }
}
// The storage holds an object that reads and writes the value; whether that is called a date or the above makes no difference to it.
@available(iOS 18.0, *)
extension AppStorage {
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Date {
        self = unsafeBitCast(AppStorage<EncoreKeptDate>(wrappedValue: EncoreKeptDate(wrappedValue), key, store: store), to: AppStorage<Date>.self)
    }
}
@available(iOS 18.0, *)
extension AppStorage where Value: ExpressibleByNilLiteral {
    public init(_ key: String, store: UserDefaults? = nil) where Value == Date? {
        self = unsafeBitCast(AppStorage<EncoreKeptDate?>(key, store: store), to: AppStorage<Date?>.self)
    }
}
@available(iOS 18.0, *)
extension SceneStorage {
    public init(wrappedValue: Value, _ key: String) where Value == Date {
        self = unsafeBitCast(SceneStorage<EncoreKeptDate>(wrappedValue: EncoreKeptDate(wrappedValue), key), to: SceneStorage<Date>.self)
    }
}
@available(iOS 18.0, *)
extension SceneStorage where Value: ExpressibleByNilLiteral {
    public init(_ key: String) where Value == Date? {
        self = unsafeBitCast(SceneStorage<EncoreKeptDate?>(key), to: SceneStorage<Date?>.self)
    }
}

// MARK: - Files

/// Copies of an app's things as files, handed to the system's sheet for saving them.
@MainActor
private final class EncoreExporter: NSObject, UIDocumentPickerDelegate {
    private static var open: EncoreExporter?
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Export-" + UUID().uuidString)
    private let finish: (Result<[URL], any Error>?) -> Void
    private init(_ finish: @escaping (Result<[URL], any Error>?) -> Void) { self.finish = finish }

    static func start(_ files: @escaping (URL) async throws -> [URL], finish: @escaping (Result<[URL], any Error>?) -> Void) {
        let made = EncoreExporter(finish)
        open = made
        Task { @MainActor in
            do {
                try FileManager.default.createDirectory(at: made.folder, withIntermediateDirectories: true)
                let list = try await files(made.folder)
                guard !list.isEmpty, let top = made.top else { throw CocoaError(.fileNoSuchFile) }
                let sheet = UIDocumentPickerViewController(forExporting: list)
                sheet.delegate = made
                top.present(sheet, animated: true)
            } catch { made.end(.failure(error)) }
        }
    }
    private var top: UIViewController? {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        var found = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
        while let next = found?.presentedViewController, !next.isBeingDismissed { found = next }
        return found
    }
    private func end(_ result: Result<[URL], any Error>?) {
        finish(result)
        Self.open = nil
        try? FileManager.default.removeItem(at: folder)
    }
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { end(.success(urls)) }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { end(nil) }
}
private extension View {
    func encoreExports(_ isPresented: Binding<Bool>, _ files: @escaping (URL) async throws -> [URL], _ done: @escaping (Result<[URL], any Error>) -> Void, _ cancelled: @escaping () -> Void) -> some View {
        onChange(of: isPresented.wrappedValue) { shown in
            guard shown else { return }
            EncoreExporter.start(files) { result in
                isPresented.wrappedValue = false
                if let result { done(result) } else { cancelled() }
            }
        }
    }
}
private func encoreFile<T: Transferable>(_ item: T, _ types: [UTType], _ name: String?, _ number: Int, _ folder: URL) async throws -> URL {
    let provider = NSItemProvider()
    provider.register(item)
    let offered = provider.registeredTypeIdentifiers, wanted = types.first { type in offered.contains { UTType($0)?.conforms(to: type) == true } }
    guard let kind = wanted.flatMap({ type in offered.first { UTType($0)?.conforms(to: type) == true } }) ?? offered.first else { throw CocoaError(.featureUnsupported) }
    return try await withCheckedThrowingContinuation { done in
        provider.loadFileRepresentation(forTypeIdentifier: kind) { url, error in
            guard let url else { return done.resume(throwing: error ?? CocoaError(.fileReadUnknown)) }
            var file = folder.appendingPathComponent(name ?? (number == 0 ? url.deletingPathExtension().lastPathComponent : "\(url.deletingPathExtension().lastPathComponent) \(number + 1)"))
            if file.pathExtension.isEmpty { file.appendPathExtension(UTType(kind)?.preferredFilenameExtension ?? url.pathExtension) }
            do {
                try FileManager.default.copyItem(at: url, to: file)
                done.resume(returning: file)
            } catch { done.resume(throwing: error) }
        }
    }
}
@available(iOS 17.0, *)
extension View {
    public func fileExporter<T: Transferable>(isPresented: Binding<Bool>, item: T?, contentTypes: [UTType] = [], defaultFilename: String? = nil,
                                              onCompletion: @escaping (Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void = {}) -> some View {
        encoreExports(isPresented, { folder in
            guard let item else { return [] }
            return [try await encoreFile(item, contentTypes, defaultFilename, 0, folder)]
        }, { result in onCompletion(result.flatMap { urls in urls.first.map { .success($0) } ?? .failure(CocoaError(.fileNoSuchFile)) }) }, onCancellation)
    }
    public func fileExporter<C: Collection, T: Transferable>(isPresented: Binding<Bool>, items: C, contentTypes: [UTType] = [],
                                                             onCompletion: @escaping (Result<[URL], any Error>) -> Void, onCancellation: @escaping () -> Void = {}) -> some View where T == C.Element {
        encoreExports(isPresented, { folder in
            var files: [URL] = []
            for (number, item) in items.enumerated() { files.append(try await encoreFile(item, contentTypes, nil, number, folder)) }
            return files
        }, onCompletion, onCancellation)
    }
    public func fileExporter<C: Collection>(isPresented: Binding<Bool>, documents: C, contentTypes: [UTType] = [],
                                            onCompletion: @escaping (Result<[URL], any Error>) -> Void, onCancellation: @escaping () -> Void = {}) -> some View where C.Element: ReferenceFileDocument {
        fileExporter(isPresented: isPresented, documents: documents, contentType: contentTypes.first ?? C.Element.writableContentTypes.first ?? .data, onCompletion: onCompletion)
    }
}

// MARK: - Settings without a place on iOS 16

@available(iOS 17.0, *)
public struct WindowToolbarFullScreenVisibility: Sendable {
    public static let automatic = Self(), visible = Self(), onHover = Self()
}
@available(iOS 17.0, *)
extension View {
    public func gesture<G: Gesture>(_ gesture: G, name: String, isEnabled: Bool = true) -> some View { self.gesture(gesture, including: isEnabled ? .all : .subviews) }
    public func highPriorityGesture<G: Gesture>(_ gesture: G, name: String, isEnabled: Bool = true) -> some View { self.highPriorityGesture(gesture, including: isEnabled ? .all : .subviews) }
    public func focusedValue<T: AnyObject & Observable>(_ object: T?) -> some View { self }
    public func sectionActions<C: View>(@ViewBuilder content: () -> C) -> some View { self }
    public func tabViewSidebarHeader<C: View>(@ViewBuilder content: () -> C) -> some View { self }
    public func tabViewSidebarFooter<C: View>(@ViewBuilder content: () -> C) -> some View { self }
    public func tabViewSidebarBottomBar<C: View>(@ViewBuilder content: () -> C) -> some View { self }
    public func tableColumnHeaders(_ visibility: Visibility) -> some View { self }
    public func textSelectionAffinity(_ affinity: EncoreSwiftUIMissing::TextSelectionAffinity) -> some View { self }
    @MainActor public func writingToolsAffordanceVisibility(_ visibility: Visibility) -> some View { self }
    public func windowToolbarFullScreenVisibility(_ visibility: EncoreSwiftUIMissing::WindowToolbarFullScreenVisibility) -> some View { self }
}

// MARK: - Tables

@available(iOS 17.0, *)
public struct TableColumnAlignment: Hashable, Sendable {
    let kind: Int
    public static var automatic: Self { Self(kind: 0) }
    public static var leading: Self { Self(kind: 1) }
    public static var center: Self { Self(kind: 2) }
    public static var trailing: Self { Self(kind: 3) }
    public static var numeric: Self { Self(kind: 4) }
    public static func numeric(_ numberingSystem: Locale.NumberingSystem) -> Self { Self(kind: 4) }
}
@available(iOS 17.0, *)
public struct TableColumnCustomizationBehavior: SetAlgebra, Sendable {
    public typealias Element = TableColumnCustomizationBehavior
    var bits = 0
    public init() {}
    init(bits: Int) { self.bits = bits }
    public static var all: Self { Self(bits: 7) }
    public static var reorder: Self { Self(bits: 1) }
    public static var resize: Self { Self(bits: 2) }
    public static var visibility: Self { Self(bits: 4) }
    public func contains(_ member: Self) -> Bool { bits & member.bits == member.bits }
    public func union(_ other: Self) -> Self { Self(bits: bits | other.bits) }
    public func intersection(_ other: Self) -> Self { Self(bits: bits & other.bits) }
    public func symmetricDifference(_ other: Self) -> Self { Self(bits: bits ^ other.bits) }
    @discardableResult public mutating func insert(_ new: Self) -> (inserted: Bool, memberAfterInsert: Self) { let had = contains(new); bits |= new.bits; return (!had, new) }
    @discardableResult public mutating func remove(_ member: Self) -> Self? { let had = intersection(member); bits &= ~member.bits; return had.bits == 0 ? nil : had }
    @discardableResult public mutating func update(with new: Self) -> Self? { let had = contains(new); bits |= new.bits; return had ? new : nil }
    public mutating func formUnion(_ other: Self) { bits |= other.bits }
    public mutating func formIntersection(_ other: Self) { bits &= other.bits }
    public mutating func formSymmetricDifference(_ other: Self) { bits ^= other.bits }
}
@available(iOS 17.0, *)
public struct TableColumnCustomization<RowValue: Identifiable>: Equatable, Sendable, Codable {
    var hidden: [String: Bool] = [:]
    public init() {}
    public init(from decoder: any Decoder) throws { hidden = try decoder.singleValueContainer().decode([String: Bool].self) }
    public func encode(to encoder: any Encoder) throws { var container = encoder.singleValueContainer(); try container.encode(hidden) }
    public mutating func resetOrder() {}
    public subscript(visibility id: String) -> Visibility {
        get { hidden[id].map { $0 ? .hidden : .visible } ?? .automatic }
        set { hidden[id] = newValue == .automatic ? nil : newValue == .hidden }
    }
}
@available(iOS 17.0, *)
extension TableColumnContent {
    @MainActor public func alignment(_ alignment: EncoreSwiftUIMissing::TableColumnAlignment) -> some TableColumnContent<TableRowValue, TableColumnSortComparator> { self }
    @MainActor public func customizationID(_ id: String) -> some TableColumnContent<TableRowValue, TableColumnSortComparator> { self }
    @MainActor public func defaultVisibility(_ visibility: Visibility) -> some TableColumnContent<TableRowValue, TableColumnSortComparator> { self }
    @MainActor public func disabledCustomizationBehavior(_ behavior: EncoreSwiftUIMissing::TableColumnCustomizationBehavior) -> some TableColumnContent<TableRowValue, TableColumnSortComparator> { self }
}
