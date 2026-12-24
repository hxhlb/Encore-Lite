// Int128 and UInt128 (iOS 18) are Swift's own source files, with the checks below for the standard library's internal ones. What the two
// files leave to other parts of the standard library is here.
//
// Compiled without optimization: otherwise the compiler takes bodies from the SDK's own copy of these types, which are other types to it.
@usableFromInline @_transparent func _encore128Check(_ condition: @autoclosure () -> Bool, _ message: StaticString = "") { if !condition() { fatalError("arithmetic on a 128-bit integer") } }
@usableFromInline @_transparent func _encore128Fail(_ message: StaticString = "") -> Never { fatalError("arithmetic on a 128-bit integer") }

// iOS 16's encoders know no such number: what fits in 64 bits goes as that, the rest as text.
extension Int128: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let small = try? container.decode(Int64.self) { self.init(small); return }
        guard let text = try? container.decode(String.self), let value = Self(text) else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a 128-bit integer") }
        self = value
    }
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        if let small = Int64(exactly: self) { try container.encode(small) } else { try container.encode(description) }
    }
}
extension UInt128: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let small = try? container.decode(UInt64.self) { self.init(small); return }
        guard let text = try? container.decode(String.self), let value = Self(text) else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a 128-bit integer") }
        self = value
    }
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        if let small = UInt64(exactly: self) { try container.encode(small) } else { try container.encode(description) }
    }
}
extension Int128: CustomReflectable { public var customMirror: Mirror { Mirror(self, unlabeledChildren: EmptyCollection<Void>()) } }
extension UInt128: CustomReflectable { public var customMirror: Mirror { Mirror(self, unlabeledChildren: EmptyCollection<Void>()) } }

extension Duration {
    public var attoseconds: Int128 {
        let words = unsafeBitCast(self, to: (high: Int64, low: UInt64).self)
        return Int128(_low: words.low, _high: words.high)
    }
    public init(attoseconds: Int128) { self = unsafeBitCast((high: attoseconds._high, low: attoseconds._low), to: Duration.self) }
}

// The containers' own methods for them, by way of the ones for anything that can be coded.
private func read<K, T: Decodable>(_ container: KeyedDecodingContainer<K>, _ type: T.Type, _ key: K) throws -> T { try container.decode(type, forKey: key) }
private func readIfPresent<K, T: Decodable>(_ container: KeyedDecodingContainer<K>, _ type: T.Type, _ key: K) throws -> T? { try container.decodeIfPresent(type, forKey: key) }
private func write<K, T: Encodable>(_ container: inout KeyedEncodingContainer<K>, _ value: T, _ key: K) throws { try container.encode(value, forKey: key) }
private func writeIfPresent<K, T: Encodable>(_ container: inout KeyedEncodingContainer<K>, _ value: T?, _ key: K) throws { try container.encodeIfPresent(value, forKey: key) }
extension KeyedDecodingContainer {
    public func decode(_ type: Int128.Type, forKey key: Key) throws -> Int128 { try read(self, type, key) }
    public func decode(_ type: UInt128.Type, forKey key: Key) throws -> UInt128 { try read(self, type, key) }
    public func decodeIfPresent(_ type: Int128.Type, forKey key: Key) throws -> Int128? { try readIfPresent(self, type, key) }
    public func decodeIfPresent(_ type: UInt128.Type, forKey key: Key) throws -> UInt128? { try readIfPresent(self, type, key) }
}
extension KeyedEncodingContainer {
    public mutating func encode(_ value: Int128, forKey key: Key) throws { try write(&self, value, key) }
    public mutating func encode(_ value: UInt128, forKey key: Key) throws { try write(&self, value, key) }
    public mutating func encodeIfPresent(_ value: Int128?, forKey key: Key) throws { try writeIfPresent(&self, value, key) }
    public mutating func encodeIfPresent(_ value: UInt128?, forKey key: Key) throws { try writeIfPresent(&self, value, key) }
}
