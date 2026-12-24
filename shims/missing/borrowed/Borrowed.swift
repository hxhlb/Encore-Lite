// Conformances that types of iOS 16 gained later. The SDK declares them already, so the compiler ignores a second declaration
// here and emits nothing. Each is written for a stand-in instead, a struct holding just the real value and therefore laid out like
// it, and build_missing.py re-points the record the compiler makes at the real type (see BORROWED there).
import Foundation
import SwiftUI
import Observation

public struct EncoreUUID: Comparable {
    let value: UUID
    public static func == (a: Self, b: Self) -> Bool { a.value == b.value }
    public static func < (a: Self, b: Self) -> Bool {
        withUnsafeBytes(of: a.value) { a in withUnsafeBytes(of: b.value) { b in a.lexicographicallyPrecedes(b) } }
    }
}

public struct EncoreAnimation: Hashable {
    let value: Animation
    public static func == (a: Self, b: Self) -> Bool { a.value == b.value }
    // Two equal ones print alike; which numbers it has cannot be read otherwise.
    public func hash(into hasher: inout Hasher) { hasher.combine(String(describing: value)) }
}

public struct EncoreKeyboardMode: Hashable {
    let value: ScrollDismissesKeyboardMode
    private var name: String { String(describing: value) }
    public static func == (a: Self, b: Self) -> Bool { a.name == b.name }
    public func hash(into hasher: inout Hasher) { hasher.combine(name) }
}

public struct EncoreButtonShape: InsettableShape {
    let value: ButtonBorderShape
    nonisolated public func path(in rect: CGRect) -> Path { EncoreButtonOutline.path(value, rect) }
    nonisolated public func inset(by amount: CGFloat) -> EncoreButtonInset { EncoreButtonInset(value: value, amount: amount) }
}
public struct EncoreButtonInset: InsettableShape {
    let value: ButtonBorderShape
    var amount: CGFloat
    nonisolated public var animatableData: CGFloat { get { amount } set { amount = newValue } }
    nonisolated public func path(in rect: CGRect) -> Path { EncoreButtonOutline.path(value, rect.insetBy(dx: amount, dy: amount)) }
    nonisolated public func inset(by more: CGFloat) -> EncoreButtonInset { EncoreButtonInset(value: value, amount: amount + more) }
}
enum EncoreButtonOutline {
    nonisolated static func path(_ shape: ButtonBorderShape, _ rect: CGRect) -> Path {
        guard !rect.isNull else { return Path() }
        // Which one it is shows in its description only; anything else is drawn as buttons are by default.
        let kind = String(describing: shape)
        if kind.contains("capsule") || kind.contains("circle") { return Capsule().path(in: rect) }
        return RoundedRectangle(cornerRadius: min(8, rect.height / 2), style: .continuous).path(in: rect)
    }
}

public final class EncoreRenderer<Content: View>: Observable {}

public struct EncoreCalendarIdentifier: CustomDebugStringConvertible {
    let value: Calendar.Identifier
    public var debugDescription: String { String(describing: value) }
}
public struct EncoreCollation: CustomDebugStringConvertible { let value: Locale.Collation; public var debugDescription: String { value.identifier } }
public struct EncoreCurrency: CustomDebugStringConvertible { let value: Locale.Currency; public var debugDescription: String { value.identifier } }
public struct EncoreLanguage: CustomDebugStringConvertible { let value: Locale.LanguageCode; public var debugDescription: String { value.identifier } }
public struct EncoreMeasurement: CustomDebugStringConvertible { let value: Locale.MeasurementSystem; public var debugDescription: String { value.identifier } }
public struct EncoreNumbering: CustomDebugStringConvertible { let value: Locale.NumberingSystem; public var debugDescription: String { value.identifier } }
public struct EncoreRegion: CustomDebugStringConvertible { let value: Locale.Region; public var debugDescription: String { value.identifier } }
public struct EncoreScript: CustomDebugStringConvertible { let value: Locale.Script; public var debugDescription: String { value.identifier } }
public struct EncoreSubdivision: CustomDebugStringConvertible { let value: Locale.Subdivision; public var debugDescription: String { value.identifier } }
public struct EncoreVariant: CustomDebugStringConvertible { let value: Locale.Variant; public var debugDescription: String { value.identifier } }
public struct EncoreStringIndex: CustomDebugStringConvertible {
    let value: String.Index
    public var debugDescription: String { String(describing: value) }
}
