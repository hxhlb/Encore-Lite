import CoreData
import Foundation

/// Which row a model is. One object per row in the whole process, so an identifier stays equal (and keeps its hash) when
/// saving gives the row its permanent address.
final class Identity: @unchecked Sendable {
    let entity: String
    let token = UUID()
    private(set) var address: URL?
    private(set) var store: String?
    private(set) var primaryKey: String?
    weak var record: Record?        // of a row that is not saved yet

    private static var known: [String: Identity] = [:]
    private static let lock = NSRecursiveLock()

    init(entity: String) { self.entity = entity }
    private init(entity: String, address: URL?, store: String?, primaryKey: String?) {
        self.entity = entity
        self.address = address
        self.store = store
        self.primaryKey = primaryKey
    }

    static func of(_ id: NSManagedObjectID) -> Identity {
        if id.isTemporaryID { return Identity(entity: id.entity.name ?? "") }
        let address = id.uriRepresentation()
        lock.lock()
        defer { lock.unlock() }
        if let identity = known[address.absoluteString] { return identity }
        let identity = Identity(entity: id.entity.name ?? "", address: address, store: id.persistentStore?.identifier, primaryKey: address.lastPathComponent)
        known[address.absoluteString] = identity
        return identity
    }
    static func of(address: URL?, entity: String, store: String?, primaryKey: String?) -> Identity {
        lock.lock()
        defer { lock.unlock() }
        let key = address?.absoluteString ?? "\(store ?? "")/\(entity)/\(primaryKey ?? "")"
        if let identity = known[key] { return identity }
        let identity = Identity(entity: entity, address: address, store: store, primaryKey: primaryKey)
        known[key] = identity
        return identity
    }
    /// The row has been saved.
    func settle(_ id: NSManagedObjectID) {
        guard address == nil, !id.isTemporaryID else { return }
        Identity.lock.lock()
        defer { Identity.lock.unlock() }
        address = id.uriRepresentation()
        store = id.persistentStore?.identifier
        primaryKey = address?.lastPathComponent
        if let key = address?.absoluteString, Identity.known[key] == nil { Identity.known[key] = self }
        record = nil
    }
}

public struct PersistentIdentifier: Hashable, Identifiable, Equatable, Comparable, Codable, Sendable {
    public struct ID: Hashable, Equatable, Sendable {
        let identity: Identity
        public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(identity)) }
        public static func == (lhs: ID, rhs: ID) -> Bool { lhs.identity === rhs.identity }
        public var hashValue: Int { ObjectIdentifier(identity).hashValue }
    }
    public let id: ID
    init(_ identity: Identity) { id = ID(identity: identity) }

    public var entityName: String { id.identity.entity }
    public var storeIdentifier: String? { id.identity.store }

    private enum CodingKeys: String, CodingKey { case implementation }
    private struct Stored: Codable { var primaryKey: String; var uriRepresentation: URL?; var isTemporary: Bool; var storeIdentifier: String?; var entityName: String }

    public init(from decoder: any Decoder) throws {
        let stored = try decoder.container(keyedBy: CodingKeys.self).decode(Stored.self, forKey: .implementation)
        self.init(Identity.of(address: stored.uriRepresentation, entity: stored.entityName, store: stored.storeIdentifier, primaryKey: stored.primaryKey))
    }
    public func encode(to encoder: any Encoder) throws {
        let identity = id.identity
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Stored(primaryKey: identity.primaryKey ?? identity.token.uuidString, uriRepresentation: identity.address,
                                    isTemporary: identity.address == nil, storeIdentifier: identity.store, entityName: identity.entity), forKey: .implementation)
    }
    public static func == (lhs: PersistentIdentifier, rhs: PersistentIdentifier) -> Bool { lhs.id == rhs.id }
    public static func < (lhs: PersistentIdentifier, rhs: PersistentIdentifier) -> Bool {
        if lhs.entityName != rhs.entityName { return lhs.entityName < rhs.entityName }
        func key(_ id: PersistentIdentifier) -> String { id.id.identity.primaryKey ?? id.id.identity.token.uuidString }
        return key(lhs).compare(key(rhs), options: .numeric) == .orderedAscending
    }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
    public var hashValue: Int { id.hashValue }

    public static func identifier<T>(for storeIdentifier: String, entityName: String, primaryKey: T) throws -> PersistentIdentifier
        where T: Comparable, T: CustomStringConvertible, T: Decodable, T: Encodable, T: Hashable {
        PersistentIdentifier(Identity.of(address: nil, entity: entityName, store: storeIdentifier, primaryKey: primaryKey.description))
    }
}
