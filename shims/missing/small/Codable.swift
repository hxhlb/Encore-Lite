// Never can be coded since iOS 17 (module Swift).
extension Never: Encodable { public func encode(to encoder: any Encoder) throws {} }
extension Never: Decodable {
    public init(from decoder: any Decoder) throws {
        throw DecodingError.typeMismatch(Never.self, .init(codingPath: decoder.codingPath, debugDescription: "Unable to decode an instance of Never."))
    }
}
