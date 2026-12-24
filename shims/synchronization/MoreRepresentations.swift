// The rest of what Synchronization can keep in an Atomic. Apps have the conversions compiled in; what they need from the library are
// the types and the conformances, whose witnesses convert the same way.
import Builtin

@frozen public struct _Atomic16BitStorage: BitwiseCopyable {
    @usableFromInline var bits: UInt16
}

extension Int8: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic8BitStorage
    public static func encodeAtomicRepresentation(_ value: borrowing Int8) -> AtomicRepresentation { AtomicRepresentation(bits: UInt8(truncatingIfNeeded: copy value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Int8 { Int8(truncatingIfNeeded: representation.bits) }
}
extension UInt8: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic8BitStorage
    public static func encodeAtomicRepresentation(_ value: borrowing UInt8) -> AtomicRepresentation { AtomicRepresentation(bits: UInt8(truncatingIfNeeded: copy value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UInt8 { UInt8(truncatingIfNeeded: representation.bits) }
}
extension Int16: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic16BitStorage
    public static func encodeAtomicRepresentation(_ value: borrowing Int16) -> AtomicRepresentation { AtomicRepresentation(bits: UInt16(truncatingIfNeeded: copy value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Int16 { Int16(truncatingIfNeeded: representation.bits) }
}
extension UInt16: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic16BitStorage
    public static func encodeAtomicRepresentation(_ value: borrowing UInt16) -> AtomicRepresentation { AtomicRepresentation(bits: UInt16(truncatingIfNeeded: copy value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UInt16 { UInt16(truncatingIfNeeded: representation.bits) }
}
extension Int32: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic32BitStorage
    public static func encodeAtomicRepresentation(_ value: borrowing Int32) -> AtomicRepresentation { AtomicRepresentation(bits: UInt32(truncatingIfNeeded: copy value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Int32 { Int32(truncatingIfNeeded: representation.bits) }
}
extension UInt32: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic32BitStorage
    public static func encodeAtomicRepresentation(_ value: borrowing UInt32) -> AtomicRepresentation { AtomicRepresentation(bits: UInt32(truncatingIfNeeded: copy value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UInt32 { UInt32(truncatingIfNeeded: representation.bits) }
}
extension Int64: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic64BitStorage
    public static func encodeAtomicRepresentation(_ value: borrowing Int64) -> AtomicRepresentation { AtomicRepresentation(bits: UInt64(truncatingIfNeeded: copy value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Int64 { Int64(truncatingIfNeeded: representation.bits) }
}
extension UInt: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic64BitStorage
    public static func encodeAtomicRepresentation(_ value: borrowing UInt) -> AtomicRepresentation { AtomicRepresentation(bits: UInt64(truncatingIfNeeded: copy value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UInt { UInt(truncatingIfNeeded: representation.bits) }
}
extension Float16: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic16BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming Float16) -> AtomicRepresentation { AtomicRepresentation(bits: value.bitPattern) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Float16 { Float16(bitPattern: representation.bits) }
}
extension Float: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic32BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming Float) -> AtomicRepresentation { AtomicRepresentation(bits: value.bitPattern) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Float { Float(bitPattern: representation.bits) }
}
extension Double: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic64BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming Double) -> AtomicRepresentation { AtomicRepresentation(bits: value.bitPattern) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Double { Double(bitPattern: representation.bits) }
}

extension Never: AtomicRepresentable {
    public typealias AtomicRepresentation = Never
    public static func encodeAtomicRepresentation(_ value: consuming Never) -> Never {}
    public static func decodeAtomicRepresentation(_ representation: consuming Never) -> Never {}
}

// MARK: - Things that can also be absent

public protocol AtomicOptionalRepresentable: AtomicRepresentable {
    associatedtype AtomicOptionalRepresentation: BitwiseCopyable
    static func encodeAtomicOptionalRepresentation(_ value: consuming Self?) -> AtomicOptionalRepresentation
    static func decodeAtomicOptionalRepresentation(_ representation: consuming AtomicOptionalRepresentation) -> Self?
}
extension Optional: AtomicRepresentable where Wrapped: AtomicOptionalRepresentable {
    public typealias AtomicRepresentation = Wrapped.AtomicOptionalRepresentation
    public static func encodeAtomicRepresentation(_ value: consuming Wrapped?) -> AtomicRepresentation { Wrapped.encodeAtomicOptionalRepresentation(value) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Wrapped? { Wrapped.decodeAtomicOptionalRepresentation(representation) }
}
private func word(_ bits: UInt) -> _Atomic64BitStorage { _Atomic64BitStorage(bits: UInt64(bits)) }

extension UnsafePointer: AtomicRepresentable where Pointee: ~Copyable {
    public typealias AtomicRepresentation = _Atomic64BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming UnsafePointer<Pointee>) -> AtomicRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UnsafePointer<Pointee> { UnsafePointer<Pointee>(bitPattern: UInt(representation.bits))! }
}
extension UnsafePointer: AtomicOptionalRepresentable where Pointee: ~Copyable {
    public typealias AtomicOptionalRepresentation = _Atomic64BitStorage
    public static func encodeAtomicOptionalRepresentation(_ value: consuming UnsafePointer<Pointee>?) -> AtomicOptionalRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicOptionalRepresentation(_ representation: consuming AtomicOptionalRepresentation) -> UnsafePointer<Pointee>? { UnsafePointer<Pointee>(bitPattern: UInt(representation.bits)) }
}
extension UnsafeMutablePointer: AtomicOptionalRepresentable where Pointee: ~Copyable {
    public typealias AtomicOptionalRepresentation = _Atomic64BitStorage
    public static func encodeAtomicOptionalRepresentation(_ value: consuming UnsafeMutablePointer<Pointee>?) -> AtomicOptionalRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicOptionalRepresentation(_ representation: consuming AtomicOptionalRepresentation) -> UnsafeMutablePointer<Pointee>? { UnsafeMutablePointer<Pointee>(bitPattern: UInt(representation.bits)) }
}
extension UnsafeRawPointer: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic64BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming UnsafeRawPointer) -> AtomicRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UnsafeRawPointer { UnsafeRawPointer(bitPattern: UInt(representation.bits))! }
}
extension UnsafeRawPointer: AtomicOptionalRepresentable {
    public typealias AtomicOptionalRepresentation = _Atomic64BitStorage
    public static func encodeAtomicOptionalRepresentation(_ value: consuming UnsafeRawPointer?) -> AtomicOptionalRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicOptionalRepresentation(_ representation: consuming AtomicOptionalRepresentation) -> UnsafeRawPointer? { UnsafeRawPointer(bitPattern: UInt(representation.bits)) }
}
extension UnsafeMutableRawPointer: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic64BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming UnsafeMutableRawPointer) -> AtomicRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UnsafeMutableRawPointer { UnsafeMutableRawPointer(bitPattern: UInt(representation.bits))! }
}
extension UnsafeMutableRawPointer: AtomicOptionalRepresentable {
    public typealias AtomicOptionalRepresentation = _Atomic64BitStorage
    public static func encodeAtomicOptionalRepresentation(_ value: consuming UnsafeMutableRawPointer?) -> AtomicOptionalRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicOptionalRepresentation(_ representation: consuming AtomicOptionalRepresentation) -> UnsafeMutableRawPointer? { UnsafeMutableRawPointer(bitPattern: UInt(representation.bits)) }
}
extension OpaquePointer: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic64BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming OpaquePointer) -> AtomicRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> OpaquePointer { OpaquePointer(bitPattern: UInt(representation.bits))! }
}
extension OpaquePointer: AtomicOptionalRepresentable {
    public typealias AtomicOptionalRepresentation = _Atomic64BitStorage
    public static func encodeAtomicOptionalRepresentation(_ value: consuming OpaquePointer?) -> AtomicOptionalRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicOptionalRepresentation(_ representation: consuming AtomicOptionalRepresentation) -> OpaquePointer? { OpaquePointer(bitPattern: UInt(representation.bits)) }
}
extension Unmanaged: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic64BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming Unmanaged<Instance>) -> AtomicRepresentation { word(UInt(bitPattern: value.toOpaque())) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Unmanaged<Instance> { .fromOpaque(UnsafeRawPointer(bitPattern: UInt(representation.bits))!) }
}
extension Unmanaged: AtomicOptionalRepresentable {
    public typealias AtomicOptionalRepresentation = _Atomic64BitStorage
    public static func encodeAtomicOptionalRepresentation(_ value: consuming Unmanaged<Instance>?) -> AtomicOptionalRepresentation { word(UInt(bitPattern: value?.toOpaque())) }
    public static func decodeAtomicOptionalRepresentation(_ representation: consuming AtomicOptionalRepresentation) -> Unmanaged<Instance>? {
        UnsafeRawPointer(bitPattern: UInt(representation.bits)).map { .fromOpaque($0) }
    }
}
extension ObjectIdentifier: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic64BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming ObjectIdentifier) -> AtomicRepresentation { word(UInt(bitPattern: value)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> ObjectIdentifier { unsafeBitCast(representation.bits, to: ObjectIdentifier.self) }
}
extension ObjectIdentifier: AtomicOptionalRepresentable {
    public typealias AtomicOptionalRepresentation = _Atomic64BitStorage
    public static func encodeAtomicOptionalRepresentation(_ value: consuming ObjectIdentifier?) -> AtomicOptionalRepresentation { word(value.map { UInt(bitPattern: $0) } ?? 0) }
    public static func decodeAtomicOptionalRepresentation(_ representation: consuming AtomicOptionalRepresentation) -> ObjectIdentifier? { unsafeBitCast(representation.bits, to: ObjectIdentifier?.self) }
}

// MARK: - Two words at once

@frozen public struct WordPair {
    public var first: UInt
    public var second: UInt
}
extension WordPair: Equatable, Hashable, Comparable, CustomStringConvertible, CustomDebugStringConvertible {
    public static func < (a: WordPair, b: WordPair) -> Bool { (a.first, a.second) < (b.first, b.second) }
    public var description: String { "(\(first), \(second))" }
    public var debugDescription: String { "WordPair(first: \(first), second: \(second))" }
}
extension WordPair: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic128BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming WordPair) -> AtomicRepresentation { AtomicRepresentation(low: UInt64(value.first), high: UInt64(value.second)) }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> WordPair { WordPair(first: UInt(representation.low), second: UInt(representation.high)) }
}
extension Duration: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic128BitStorage
    // The two words of a duration as they lie in memory are its low part and its high part; the other way round here.
    public static func encodeAtomicRepresentation(_ value: consuming Duration) -> AtomicRepresentation {
        let words = unsafeBitCast(value, to: (high: UInt64, low: UInt64).self)
        return AtomicRepresentation(low: words.high, high: words.low)
    }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> Duration {
        unsafeBitCast((high: representation.low, low: representation.high), to: Duration.self)
    }
}
extension UnsafeBufferPointer: AtomicRepresentable where Element: ~Copyable {
    public typealias AtomicRepresentation = _Atomic128BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming UnsafeBufferPointer<Element>) -> AtomicRepresentation {
        AtomicRepresentation(low: UInt64(UInt(bitPattern: value.baseAddress)), high: UInt64(UInt(bitPattern: value.count)))
    }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UnsafeBufferPointer<Element> {
        UnsafeBufferPointer<Element>(start: UnsafePointer<Element>(bitPattern: UInt(representation.low)), count: Int(bitPattern: UInt(representation.high)))
    }
}
extension UnsafeMutableBufferPointer: AtomicRepresentable where Element: ~Copyable {
    public typealias AtomicRepresentation = _Atomic128BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming UnsafeMutableBufferPointer<Element>) -> AtomicRepresentation {
        AtomicRepresentation(low: UInt64(UInt(bitPattern: value.baseAddress)), high: UInt64(UInt(bitPattern: value.count)))
    }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UnsafeMutableBufferPointer<Element> {
        UnsafeMutableBufferPointer<Element>(start: UnsafeMutablePointer<Element>(bitPattern: UInt(representation.low)), count: Int(bitPattern: UInt(representation.high)))
    }
}
extension UnsafeRawBufferPointer: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic128BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming UnsafeRawBufferPointer) -> AtomicRepresentation {
        AtomicRepresentation(low: UInt64(UInt(bitPattern: value.baseAddress)), high: UInt64(UInt(bitPattern: value.count)))
    }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UnsafeRawBufferPointer {
        UnsafeRawBufferPointer(start: UnsafeRawPointer(bitPattern: UInt(representation.low)), count: Int(bitPattern: UInt(representation.high)))
    }
}
extension UnsafeMutableRawBufferPointer: AtomicRepresentable {
    public typealias AtomicRepresentation = _Atomic128BitStorage
    public static func encodeAtomicRepresentation(_ value: consuming UnsafeMutableRawBufferPointer) -> AtomicRepresentation {
        AtomicRepresentation(low: UInt64(UInt(bitPattern: value.baseAddress)), high: UInt64(UInt(bitPattern: value.count)))
    }
    public static func decodeAtomicRepresentation(_ representation: consuming AtomicRepresentation) -> UnsafeMutableRawBufferPointer {
        UnsafeMutableRawBufferPointer(start: UnsafeMutableRawPointer(bitPattern: UInt(representation.low)), count: Int(bitPattern: UInt(representation.high)))
    }
}

// MARK: - Orderings, which are constants in an app's own code

@frozen public struct AtomicLoadOrdering: Sendable, Equatable, Hashable, CustomStringConvertible {
    @usableFromInline var _rawValue: Int
    @inlinable init(_rawValue: Int) { self._rawValue = _rawValue }
    public var description: String { ["relaxed", "", "acquiring", "releasing", "acquiringAndReleasing", "sequentiallyConsistent"].indices.contains(_rawValue) ? ["relaxed", "", "acquiring", "releasing", "acquiringAndReleasing", "sequentiallyConsistent"][_rawValue] : "ordering \(_rawValue)" }
}
@frozen public struct AtomicStoreOrdering: Sendable, Equatable, Hashable, CustomStringConvertible {
    @usableFromInline var _rawValue: Int
    @inlinable init(_rawValue: Int) { self._rawValue = _rawValue }
    public var description: String { ["relaxed", "", "acquiring", "releasing", "acquiringAndReleasing", "sequentiallyConsistent"].indices.contains(_rawValue) ? ["relaxed", "", "acquiring", "releasing", "acquiringAndReleasing", "sequentiallyConsistent"][_rawValue] : "ordering \(_rawValue)" }
}
@frozen public struct AtomicUpdateOrdering: Sendable, Equatable, Hashable, CustomStringConvertible {
    @usableFromInline var _rawValue: Int
    @inlinable init(_rawValue: Int) { self._rawValue = _rawValue }
    public var description: String { ["relaxed", "", "acquiring", "releasing", "acquiringAndReleasing", "sequentiallyConsistent"].indices.contains(_rawValue) ? ["relaxed", "", "acquiring", "releasing", "acquiringAndReleasing", "sequentiallyConsistent"][_rawValue] : "ordering \(_rawValue)" }
}
