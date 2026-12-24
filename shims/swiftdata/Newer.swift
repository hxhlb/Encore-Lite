import Foundation

// What iOS 18 added: history and stores an app writes itself. The types are here so that apps that mention them open; the
// default store has no history (ModelContext.fetchHistory), and ModelContainer refuses stores that are not Core Data's.

public protocol HistoryTransaction: Hashable, Identifiable, Sendable {
    associatedtype TokenType: Comparable, Hashable, Identifiable, Sendable
    associatedtype TransactionIdentifier: Comparable, Hashable, Sendable
    var timestamp: Date { get }
    var changes: [HistoryChange] { get }
    var token: TokenType { get }
    var transactionIdentifier: TransactionIdentifier { get }
    var storeIdentifier: String { get }
    var author: String? { get }
}
public enum HistoryChange: Sendable {
    case insert(any HistoryInsert)
    case update(any HistoryUpdate)
    case delete(any HistoryDelete)
    public var changedPersistentIdentifier: PersistentIdentifier {
        switch self {
        case .insert(let change): return change.changedPersistentIdentifier
        case .update(let change): return change.changedPersistentIdentifier
        case .delete(let change): return change.changedPersistentIdentifier
        }
    }
}
public protocol HistoryInsert<Model>: Sendable {
    associatedtype Model: PersistentModel
    associatedtype TransactionIdentifier: Comparable, Hashable, Sendable
    associatedtype ChangeIdentifier: Comparable, Hashable, Sendable
    var changeIdentifier: ChangeIdentifier { get }
    var transactionIdentifier: TransactionIdentifier { get }
    var changedPersistentIdentifier: PersistentIdentifier { get }
}
public protocol HistoryUpdate<Model>: Sendable {
    associatedtype Model: PersistentModel
    associatedtype TransactionIdentifier: Comparable, Hashable, Sendable
    associatedtype ChangeIdentifier: Comparable, Hashable, Sendable
    typealias PropertyUpdate = PartialKeyPath<Model> & Sendable
    var changeIdentifier: ChangeIdentifier { get }
    var transactionIdentifier: TransactionIdentifier { get }
    var changedPersistentIdentifier: PersistentIdentifier { get }
    var updatedAttributes: [any PartialKeyPath<Model> & Sendable] { get }
}
public protocol HistoryDelete<Model>: Sendable {
    associatedtype Model: PersistentModel
    associatedtype TransactionIdentifier: Comparable, Hashable, Sendable
    associatedtype ChangeIdentifier: Comparable, Hashable, Sendable
    var changeIdentifier: ChangeIdentifier { get }
    var transactionIdentifier: TransactionIdentifier { get }
    var changedPersistentIdentifier: PersistentIdentifier { get }
    var tombstone: HistoryTombstone<Model> { get }
}
public protocol HistoryToken: Comparable, Decodable, Encodable, Hashable, Identifiable, Sendable {
    associatedtype TokenType: Decodable, Encodable, Hashable, Sendable
    var tokenValue: TokenType? { get }
}
public struct HistoryTombstone<Model>: Sequence, @unchecked Sendable where Model: PersistentModel {
    var values: [PartialKeyPath<Model>: any Sendable] = [:]
    public struct Iterator: IteratorProtocol {
        var left: [Any]
        public mutating func next() -> Any? { left.popLast() }
        public typealias Element = Any
    }
    public subscript(keyPath: PartialKeyPath<Model>) -> (any Sendable)? { values[keyPath] }
    public func makeIterator() -> Iterator { Iterator(left: Array(values.values)) }
    public typealias Element = Any
}
public struct HistoryDescriptor<TransactionType> where TransactionType: HistoryTransaction {
    public var predicate: Predicate<TransactionType>?
    public var fetchLimit: UInt64 = 0
    public init(predicate: Predicate<TransactionType>? = nil) { self.predicate = predicate }
}
public protocol HistoryProviding {
    associatedtype HistoryType: HistoryTransaction
    static var historyType: HistoryType.Type { get }
    func fetchHistory(_ descriptor: HistoryDescriptor<HistoryType>) throws -> [HistoryType]
    func deleteHistory(_ descriptor: HistoryDescriptor<HistoryType>) throws
}
public struct DefaultHistoryTransaction: HistoryTransaction {
    public typealias TransactionIdentifier = Int64
    public typealias TokenType = DefaultHistoryToken
    public typealias ID = Int64
    public var id: Int64 { transactionIdentifier }
    public let timestamp: Date
    public let changes: [HistoryChange]
    public let token: TokenType
    public let transactionIdentifier: TransactionIdentifier
    public let storeIdentifier: String
    public let bundleIdentifier: String
    public let processIdentifier: String
    public let author: String?
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.transactionIdentifier == rhs.transactionIdentifier && lhs.storeIdentifier == rhs.storeIdentifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(transactionIdentifier) }
    public var hashValue: Int { transactionIdentifier.hashValue }
}
public struct DefaultHistoryInsert<Model>: HistoryInsert where Model: PersistentModel {
    public typealias TransactionIdentifier = Int64
    public typealias ChangeIdentifier = Int64
    public let changeIdentifier: ChangeIdentifier
    public let transactionIdentifier: TransactionIdentifier
    public let changedPersistentIdentifier: PersistentIdentifier
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.changeIdentifier == rhs.changeIdentifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(changeIdentifier) }
}
public struct DefaultHistoryUpdate<Model>: HistoryUpdate where Model: PersistentModel {
    public typealias TransactionIdentifier = Int64
    public typealias ChangeIdentifier = Int64
    public typealias PropertyUpdate = PartialKeyPath<Model> & Sendable
    public let changeIdentifier: ChangeIdentifier
    public let transactionIdentifier: TransactionIdentifier
    public let changedPersistentIdentifier: PersistentIdentifier
    public let updatedAttributes: [any PartialKeyPath<Model> & Sendable]
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.changeIdentifier == rhs.changeIdentifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(changeIdentifier) }
}
public struct DefaultHistoryDelete<Model>: HistoryDelete where Model: PersistentModel {
    public typealias TransactionIdentifier = Int64
    public typealias ChangeIdentifier = Int64
    public let changeIdentifier: ChangeIdentifier
    public let transactionIdentifier: TransactionIdentifier
    public let changedPersistentIdentifier: PersistentIdentifier
    public let tombstone: HistoryTombstone<Model>
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.changeIdentifier == rhs.changeIdentifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(changeIdentifier) }
}
public struct DefaultHistoryToken: HistoryToken, Comparable, Hashable, Identifiable, Sendable, Codable {
    public typealias TokenType = [String: Int64]
    public typealias ID = Int
    var value: TokenType?
    public var id: Int { value.hashValue }
    public var tokenValue: TokenType? { value }
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
    public func hash(into hasher: inout Hasher) { hasher.combine(value) }
    public static func < (lhs: Self, rhs: Self) -> Bool { (lhs.value?.values.max() ?? 0) < (rhs.value?.values.max() ?? 0) }
    public var hashValue: Int { value.hashValue }
}

public struct EditingState: Identifiable, Sendable {
    public typealias ID = UUID
    public let id: UUID
    public var author: String?
    init() { id = UUID() }
}
public enum DataStoreError: Error { case unsupportedFeature, preferInMemoryFilter, preferInMemorySort, invalidPredicate }
public typealias DataStoreSnapshotValue = Codable & Sendable
public protocol DataStoreConfiguration: Hashable {
    associatedtype Store: DataStore where Self == Self.Store.Configuration
    var name: String { get }
    var schema: Schema? { get set }
    func validate() throws
}
extension DataStoreConfiguration { public func validate() throws {} }
public protocol DataStore: AnyObject {
    associatedtype Configuration: DataStoreConfiguration where Self == Self.Configuration.Store
    associatedtype Snapshot: DataStoreSnapshot
    var identifier: String { get }
    var schema: Schema { get }
    var configuration: Configuration { get }
    init(_ configuration: Configuration, migrationPlan: (any SchemaMigrationPlan.Type)?) throws
    func erase() throws
    func fetch<T>(_ request: DataStoreFetchRequest<T>) throws -> DataStoreFetchResult<T, Snapshot> where T: PersistentModel
    func fetchCount<T>(_ request: DataStoreFetchRequest<T>) throws -> Int where T: PersistentModel
    func fetchIdentifiers<T>(_ request: DataStoreFetchRequest<T>) throws -> [PersistentIdentifier] where T: PersistentModel
    func save(_ request: DataStoreSaveChangesRequest<Snapshot>) throws -> DataStoreSaveChangesResult<Snapshot>
    func initializeState(for editingState: EditingState)
    func invalidateState(for editingState: EditingState)
    func cachedSnapshots(for persistentIdentifiers: [PersistentIdentifier], editingState: EditingState) throws -> [PersistentIdentifier: Snapshot]
}
extension DataStore {
    public func fetchCount<T>(_ request: DataStoreFetchRequest<T>) throws -> Int where T: PersistentModel { try fetch(request).fetchedSnapshots.count }
    public func fetchIdentifiers<T>(_ request: DataStoreFetchRequest<T>) throws -> [PersistentIdentifier] where T: PersistentModel {
        try fetch(request).fetchedSnapshots.map(\.persistentIdentifier)
    }
    public func erase() throws { throw DataStoreError.unsupportedFeature }
    public func initializeState(for editingState: EditingState) {}
    public func invalidateState(for editingState: EditingState) {}
    public func cachedSnapshots(for persistentIdentifiers: [PersistentIdentifier], editingState: EditingState) throws -> [PersistentIdentifier: Snapshot] { [:] }
}
public protocol DataStoreSnapshot: Decodable, Encodable, Sendable {
    var persistentIdentifier: PersistentIdentifier { get }
    init(from: any BackingData, relatedBackingDatas: inout [PersistentIdentifier: any BackingData])
    func copy(persistentIdentifier: PersistentIdentifier, remappedIdentifiers: [PersistentIdentifier: PersistentIdentifier]?) -> Self
}
public enum DataStoreSnapshotCodingKey: CodingKey {
    case persistentIdentifier
    case modeledProperty(String)
    public var stringValue: String { if case .modeledProperty(let name) = self { return name }; return "persistentIdentifier" }
    public init?(stringValue: String) { self = stringValue == "persistentIdentifier" ? .persistentIdentifier : .modeledProperty(stringValue) }
    public var intValue: Int? { nil }
    public init?(intValue: Int) { return nil }
}
public struct DefaultSnapshot: DataStoreSnapshot {
    public let persistentIdentifier: PersistentIdentifier
    public init(from backingData: any BackingData, relatedBackingDatas: inout [PersistentIdentifier: any BackingData]) {
        persistentIdentifier = backingData.persistentModelID ?? PersistentIdentifier(Identity(entity: ""))
    }
    private init(_ id: PersistentIdentifier) { persistentIdentifier = id }
    public init(from decoder: any Decoder) throws {
        persistentIdentifier = try decoder.container(keyedBy: DataStoreSnapshotCodingKey.self).decode(PersistentIdentifier.self, forKey: .persistentIdentifier)
    }
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: DataStoreSnapshotCodingKey.self)
        try container.encode(persistentIdentifier, forKey: .persistentIdentifier)
    }
    public func copy(persistentIdentifier: PersistentIdentifier, remappedIdentifiers: [PersistentIdentifier: PersistentIdentifier]? = [:]) -> DefaultSnapshot {
        DefaultSnapshot(remappedIdentifiers?[persistentIdentifier] ?? persistentIdentifier)
    }
}
public struct DataStoreFetchRequest<T>: Sendable where T: PersistentModel {
    public let editingState: EditingState
    public let descriptor: FetchDescriptor<T>
}
public struct DataStoreFetchResult<ModelType, SnapshotType>: Sendable where ModelType: PersistentModel, SnapshotType: DataStoreSnapshot {
    public let descriptor: FetchDescriptor<ModelType>
    public let fetchedSnapshots: [SnapshotType]
    public let relatedSnapshots: [PersistentIdentifier: SnapshotType]
    public init(descriptor: FetchDescriptor<ModelType>, fetchedSnapshots: [SnapshotType], relatedSnapshots: [PersistentIdentifier: SnapshotType] = [:]) {
        self.descriptor = descriptor
        self.fetchedSnapshots = fetchedSnapshots
        self.relatedSnapshots = relatedSnapshots
    }
}
public struct DataStoreSaveChangesRequest<SnapshotType>: Sendable where SnapshotType: DataStoreSnapshot {
    public let inserted: [SnapshotType]
    public let updated: [SnapshotType]
    public let deleted: [SnapshotType]
    public let editingState: EditingState
}
final public class DataStoreSaveChangesResult<T>: Sendable where T: DataStoreSnapshot {
    final public let remappedIdentifiers: [PersistentIdentifier: PersistentIdentifier]
    final public let storeIdentifier: String
    final public let snapshotsToReregister: [PersistentIdentifier: T]
    public init(for storeIdentifier: String, remappedIdentifiers: [PersistentIdentifier: PersistentIdentifier] = [:], snapshotsToReregister: [PersistentIdentifier: T] = [:]) {
        self.storeIdentifier = storeIdentifier
        self.remappedIdentifiers = remappedIdentifiers
        self.snapshotsToReregister = snapshotsToReregister
    }
}
public protocol DataStoreBatching: DataStore { func delete<T>(_ request: DataStoreBatchDeleteRequest<T>) throws where T: PersistentModel }
public struct DataStoreBatchDeleteRequest<T>: Sendable where T: PersistentModel {
    public let editingState: EditingState
    public let predicate: Predicate<T>?
}

extension ModelConfiguration: DataStoreConfiguration {
    public typealias Store = DefaultStore
    public func validate() throws {}
}
/// Apps reach the default store through ModelConfiguration only; used by itself it answers through a container of its own.
final public class DefaultStore: DataStore, DataStoreBatching {
    public typealias Configuration = ModelConfiguration
    public typealias Snapshot = DefaultSnapshot
    private let container: ModelContainer
    final public let name: String
    final public let schema: Schema
    final public let configuration: ModelConfiguration
    final public var identifier: String { container.coordinator.persistentStores.first?.identifier ?? "" }
    public init(_ configuration: ModelConfiguration, migrationPlan: (any SchemaMigrationPlan.Type)? = nil) throws {
        name = configuration.name
        schema = configuration.schema ?? Schema()
        self.configuration = configuration
        container = try ModelContainer(for: schema, migrationPlan: migrationPlan, configurations: [configuration])
    }
    final public func erase() throws { try container.erase() }
    final public func initializeState(for editingState: EditingState) {}
    final public func invalidateState(for editingState: EditingState) {}
    final public func fetch<T>(_ request: DataStoreFetchRequest<T>) throws -> DataStoreFetchResult<T, DefaultSnapshot> where T: PersistentModel {
        var related: [PersistentIdentifier: any BackingData] = [:]
        let models = try ModelContext(container).fetch(request.descriptor)
        return DataStoreFetchResult(descriptor: request.descriptor, fetchedSnapshots: models.map { DefaultSnapshot(from: $0.persistentBackingData, relatedBackingDatas: &related) })
    }
    final public func fetchCount<T>(_ request: DataStoreFetchRequest<T>) throws -> Int where T: PersistentModel { try ModelContext(container).fetchCount(request.descriptor) }
    final public func fetchIdentifiers<T>(_ request: DataStoreFetchRequest<T>) throws -> [PersistentIdentifier] where T: PersistentModel {
        try ModelContext(container).fetchIdentifiers(request.descriptor)
    }
    final public func delete<T>(_ request: DataStoreBatchDeleteRequest<T>) throws where T: PersistentModel {
        let context = ModelContext(container)
        try context.delete(model: T.self, where: request.predicate)
        try context.save()
    }
    final public func save(_ request: DataStoreSaveChangesRequest<DefaultSnapshot>) throws -> DataStoreSaveChangesResult<DefaultSnapshot> { throw DataStoreError.unsupportedFeature }
    final public func cachedSnapshots(for persistentIdentifiers: [PersistentIdentifier], editingState: EditingState) throws -> [PersistentIdentifier: DefaultSnapshot] { [:] }
}
extension DefaultStore: HistoryProviding {
    public static var historyType: DefaultHistoryTransaction.Type { DefaultHistoryTransaction.self }
    public typealias HistoryType = DefaultHistoryTransaction
    public typealias TokenType = DefaultHistoryToken
    final public func fetchHistory(_ descriptor: HistoryDescriptor<DefaultHistoryTransaction>) throws -> [DefaultHistoryTransaction] { [] }
    final public func deleteHistory(_ descriptor: HistoryDescriptor<DefaultHistoryTransaction>) throws {}
}
