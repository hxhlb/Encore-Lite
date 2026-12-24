// TransactionKey (iOS 17) and PresentationSizing (iOS 18).
import SwiftUI

// iOS 16's Transaction has no public storage for custom keys. Reading one gives its default: an animation setting an app
// passes along this way has no effect, everything else about the transaction works.
@available(iOS 17.0, *)
public protocol TransactionKey {
    associatedtype Value
    static var defaultValue: Value { get }
    static func _valuesEqual(_ lhs: Value, _ rhs: Value) -> Bool
}
@available(iOS 17.0, *)
extension TransactionKey {
    public static func _valuesEqual(_ lhs: Value, _ rhs: Value) -> Bool { false }
}
@available(iOS 17.0, *)
extension TransactionKey where Value: Equatable {
    public static func _valuesEqual(_ lhs: Value, _ rhs: Value) -> Bool { lhs == rhs }
}
@available(iOS 17.0, *)
extension Transaction {
    @_silgen_name("$s7SwiftUI11TransactionVy5ValueQzxmcAA0C3KeyRzluig")
    public func encoreValue<K: EncoreSwiftUIMissing::TransactionKey>(_ key: K.Type) -> K.Value { K.defaultValue }
    @_silgen_name("$s7SwiftUI11TransactionVy5ValueQzxmcAA0C3KeyRzluis")
    public mutating func encoreSetValue<K: EncoreSwiftUIMissing::TransactionKey>(_ value: __owned K.Value, _ key: K.Type) {}
}

// iOS 16 decides the size of a sheet itself. The sizes are accepted and not used.
@available(iOS 17.0, *)
public struct PresentationSizingRoot {
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize { proposal.replacingUnspecifiedDimensions() }
}
@available(iOS 17.0, *)
public struct PresentationSizingContext {}
@available(iOS 17.0, *)
public protocol PresentationSizing {
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize
}
@available(iOS 17.0, *)
public struct AutomaticPresentationSizing: PresentationSizing, Sendable {
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize { .unspecified }
}
@available(iOS 17.0, *)
public struct FormPresentationSizing: PresentationSizing, Sendable {
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize { .unspecified }
}
@available(iOS 17.0, *)
public struct PagePresentationSizing: PresentationSizing, Sendable {
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize { .unspecified }
}
@available(iOS 17.0, *)
public struct FittedPresentationSizing: PresentationSizing, Sendable {
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize { .unspecified }
}
@available(iOS 17.0, *)
extension PresentationSizing where Self == FittedPresentationSizing { public static var fitted: Self { Self() } }
@available(iOS 17.0, *)
extension PresentationSizing where Self == AutomaticPresentationSizing { public static var automatic: Self { Self() } }
@available(iOS 17.0, *)
extension PresentationSizing where Self == FormPresentationSizing { public static var form: Self { Self() } }
@available(iOS 17.0, *)
extension PresentationSizing where Self == PagePresentationSizing { public static var page: Self { Self() } }
@available(iOS 17.0, *)
extension PresentationSizing {
    public func fitted(horizontal: Bool, vertical: Bool) -> some PresentationSizing { self }
    public func sticky(horizontal: Bool = false, vertical: Bool = false) -> some PresentationSizing { self }
}
@available(iOS 17.0, *)
extension View {
    public func presentationSizing<S: PresentationSizing>(_ sizing: S) -> some View { self }
}

@available(iOS 17.0, *)
public struct PaletteControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View { HStack { configuration.content } }
}
