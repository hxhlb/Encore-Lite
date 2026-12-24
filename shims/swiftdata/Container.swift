import CoreData
import Foundation

public struct ModelConfiguration: Identifiable, Hashable {
    public let url: URL
    public let name: String
    public let groupAppContainerIdentifier: String?
    public let cloudKitContainerIdentifier: String?
    public let groupContainer: GroupContainer
    public let cloudKitDatabase: CloudKitDatabase
    public var schema: Schema?
    public let allowsSave: Bool
    public let isStoredInMemoryOnly: Bool

    // Data stays on the device: iCloud sync needs an entitlement that a re-signed app does not have.
    public struct CloudKitDatabase {
        let name: String?
        public static var automatic: CloudKitDatabase { CloudKitDatabase(name: nil) }
        public static var none: CloudKitDatabase { CloudKitDatabase(name: nil) }
        public static func `private`(_ privateDBName: String) -> CloudKitDatabase { CloudKitDatabase(name: privateDBName) }
    }
    public struct GroupContainer {
        enum Case { case automatic, none, named(String) }
        let value: Case
        public static var automatic: GroupContainer { GroupContainer(value: .automatic) }
        public static var none: GroupContainer { GroupContainer(value: .none) }
        public static func identifier(_ groupName: String) -> GroupContainer { GroupContainer(value: .named(groupName)) }
    }

    public init(isStoredInMemoryOnly: Bool = false) { self.init(nil, schema: nil, isStoredInMemoryOnly: isStoredInMemoryOnly) }
    public init(for forTypes: any PersistentModel.Type..., isStoredInMemoryOnly: Bool = false) {
        self.init(nil, schema: Schema(forTypes), isStoredInMemoryOnly: isStoredInMemoryOnly)
    }
    public init(_ name: String? = nil, schema: Schema? = nil, isStoredInMemoryOnly: Bool = false, allowsSave: Bool = true,
                groupContainer: GroupContainer = .automatic, cloudKitDatabase: CloudKitDatabase = .automatic) {
        let group: String?
        switch groupContainer.value {
        case .automatic: group = AppGroups.first
        case .none: group = nil
        case .named(let name): group = name
        }
        let folder = group.flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }?.appendingPathComponent("Library/Application Support", isDirectory: true)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.init(name: name ?? "default", schema: schema, url: isStoredInMemoryOnly ? URL(fileURLWithPath: "/dev/null") : folder.appendingPathComponent((name ?? "default") + ".store"),
                  memory: isStoredInMemoryOnly, allowsSave: allowsSave, group: groupContainer, groupName: group, cloud: cloudKitDatabase)
    }
    public init(_ name: String? = nil, schema: Schema? = nil, url: URL, allowsSave: Bool = true, cloudKitDatabase: CloudKitDatabase = .automatic) {
        self.init(name: name ?? url.deletingPathExtension().lastPathComponent, schema: schema, url: url, memory: url.path == "/dev/null", allowsSave: allowsSave,
                  group: .none, groupName: nil, cloud: cloudKitDatabase)
    }
    private init(name: String, schema: Schema?, url: URL, memory: Bool, allowsSave: Bool, group: GroupContainer, groupName: String?, cloud: CloudKitDatabase) {
        self.name = name
        self.schema = schema
        self.url = url
        self.allowsSave = allowsSave
        isStoredInMemoryOnly = memory
        groupContainer = group
        groupAppContainerIdentifier = groupName
        cloudKitDatabase = cloud
        cloudKitContainerIdentifier = cloud.name
    }

    public typealias ID = URL
    public var id: URL { url }
    public func hash(into hasher: inout Hasher) { hasher.combine(name); hasher.combine(url) }
    public var hashValue: Int { var hasher = Hasher(); hash(into: &hasher); return hasher.finalize() }
    public static func == (lhs: ModelConfiguration, rhs: ModelConfiguration) -> Bool {
        lhs.name == rhs.name && lhs.url == rhs.url && lhs.allowsSave == rhs.allowsSave && lhs.isStoredInMemoryOnly == rhs.isStoredInMemoryOnly && lhs.schema == rhs.schema
    }
}
extension ModelConfiguration: CustomDebugStringConvertible { public var debugDescription: String { "ModelConfiguration(\(name), \(url.path))" } }

/// The app groups the app is signed for: SwiftData puts its file in the first one, where the app's widgets find it.
enum AppGroups {
    static let first: String? = {
        guard let library = dlopen(nil, RTLD_LAZY), let create = dlsym(library, "SecTaskCreateFromSelf"), let copy = dlsym(library, "SecTaskCopyValueForEntitlement") else { return nil }
        typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
        typealias Copy = @convention(c) (CFTypeRef, CFString, UnsafeMutableRawPointer?) -> Unmanaged<CFTypeRef>?
        guard let task = unsafeBitCast(create, to: Create.self)(nil)?.takeRetainedValue() else { return nil }
        return (unsafeBitCast(copy, to: Copy.self)(task, "com.apple.security.application-groups" as CFString, nil)?.takeRetainedValue() as? [String])?.first
    }()
}

public class ModelContainer: Equatable, @unchecked Sendable {
    final public let schema: Schema
    final public let migrationPlan: (any SchemaMigrationPlan.Type)?
    public var configurations: Set<ModelConfiguration>
    let coordinator: NSPersistentStoreCoordinator
    let entities: [String: EntityInfo]
    private var main: ModelContext?

    @MainActor public var mainContext: ModelContext {
        if let main { return main }
        let context = ModelContext(self, main: true)
        main = context
        return context
    }
    public static func == (lhs: ModelContainer, rhs: ModelContainer) -> Bool { lhs === rhs }

    convenience public init(for forTypes: any PersistentModel.Type..., migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: ModelConfiguration...) throws {
        try self.init(for: Schema(forTypes), migrationPlan: migrationPlan, configurations: configurations)
    }
    convenience public init(for givenSchema: Schema, migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: ModelConfiguration...) throws {
        try self.init(for: givenSchema, migrationPlan: migrationPlan, configurations: configurations)
    }
    public init(for givenSchema: Schema, migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: [ModelConfiguration]) throws {
        schema = givenSchema
        self.migrationPlan = migrationPlan
        let made = try ModelContainer.make(givenSchema, migrationPlan, configurations)
        (self.configurations, entities, coordinator) = made
    }
    private static func make(_ schema: Schema, _ plan: (any SchemaMigrationPlan.Type)?, _ given: [ModelConfiguration]) throws
        -> (Set<ModelConfiguration>, [String: EntityInfo], NSPersistentStoreCoordinator) {
        let configurations = given.isEmpty ? [ModelConfiguration(schema: schema)] : given
        guard Set(configurations.map(\.name)).count == configurations.count else { throw SwiftDataError.duplicateConfiguration }
        for configuration in configurations {
            if configuration.name.utf8.count > 200 { throw SwiftDataError.configurationFileNameTooLong }
            if configuration.name.contains("/") { throw SwiftDataError.configurationFileNameContainsInvalidCharacters }
        }
        let infos = EntityInfo.closure(schema.types + configurations.flatMap { $0.schema?.types ?? [] })
        do {
            return (Set(configurations), Dictionary(infos.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first }), try open(infos, configurations, plan))
        } catch {
            NSLog("SwiftData: could not open the store: %@", "\(error)")
            throw SwiftDataError(.loadIssueModelContainer, error)
        }
    }
    convenience public init(for forTypes: any PersistentModel.Type..., configurations: any DataStoreConfiguration...) throws {
        try self.init(for: Schema(forTypes), configurations: configurations)
    }
    public init(for givenSchema: Schema, configurations: [any DataStoreConfiguration]) throws {
        let own = configurations.compactMap { $0 as? ModelConfiguration }
        // A store the app wrote itself (DataStore, iOS 18) has no Core Data under it.
        guard own.count == configurations.count else { throw SwiftDataError.loadIssueModelContainer }
        schema = givenSchema
        migrationPlan = nil
        (self.configurations, entities, coordinator) = try ModelContainer.make(givenSchema, nil, own)
    }

    private static func open(_ infos: [EntityInfo], _ configurations: [ModelConfiguration], _ plan: (any SchemaMigrationPlan.Type)?) throws -> NSPersistentStoreCoordinator {
        // With several stores, each keeps the classes its own schema names; the first takes the rest.
        var parts: [String: Set<String>] = [:]
        if configurations.count > 1 {
            var left = Set(infos.map(\.name))
            for configuration in configurations.dropFirst() {
                let names = configuration.schema.map { Set(EntityInfo.closure($0.types).map(\.name)) } ?? []
                parts[configuration.name] = names.intersection(left)
                left.subtract(names)
            }
            parts[configurations[0].name] = left
        }
        let model = Model.make(infos, parts: parts)
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
        for configuration in configurations {
            if !configuration.isStoredInMemoryOnly {
                try? FileManager.default.createDirectory(at: configuration.url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Migration.prepare(configuration.url, for: model, part: parts.isEmpty ? nil : configuration.name, plan)
            }
            var options: [String: Any] = [NSReadOnlyPersistentStoreOption: !configuration.allowsSave]
            options[NSMigratePersistentStoresAutomaticallyOption] = configuration.allowsSave
            options[NSInferMappingModelAutomaticallyOption] = configuration.allowsSave
            let store = try coordinator.addPersistentStore(ofType: NSSQLiteStoreType, configurationName: parts.isEmpty ? nil : configuration.name, at: configuration.url, options: options)
            if !configuration.isStoredInMemoryOnly, configuration.allowsSave { Migration.remember(model, in: store, coordinator) }
        }
        return coordinator
    }

    public func deleteAllData() { try? erase() }
    public func erase() throws {
        let context = ModelContext(self)
        for name in entities.keys {
            let request = NSFetchRequest<ModelObject>(entityName: name)
            for row in try context.managed.fetch(request) { context.managed.delete(row) }
        }
        try context.save()
    }
}

/// Core Data can carry data over to a changed model by itself, but only if it can find the old model. Apps with SwiftData have
/// none to find, so each store keeps the model it was last used with.
enum Migration {
    private static let key = "EncoreModel"

    static func remember(_ model: NSManagedObjectModel, in store: NSPersistentStore, _ coordinator: NSPersistentStoreCoordinator) {
        guard let data = try? NSKeyedArchiver.archivedData(withRootObject: model, requiringSecureCoding: false) else { return }
        var metadata = coordinator.metadata(for: store)
        if metadata[key] as? Data == data { return }
        metadata[key] = data
        coordinator.setMetadata(metadata, for: store)
        // Metadata reaches the file with the next save; make that now, or a store that is only ever read never has it.
        let context = NSManagedObjectContext(concurrencyType: .privateQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        try? context.performAndWait { try context.save() }
    }

    static func prepare(_ url: URL, for model: NSManagedObjectModel, part: String?, _ plan: (any SchemaMigrationPlan.Type)?) throws {
        guard FileManager.default.fileExists(atPath: url.path),
              let metadata = try? NSPersistentStoreCoordinator.metadataForPersistentStore(ofType: NSSQLiteStoreType, at: url) else { return }
        if model.isConfiguration(withName: part, compatibleWithStoreMetadata: metadata) { return }
        if let plan, try walk(url, metadata, plan) {
            let now = try NSPersistentStoreCoordinator.metadataForPersistentStore(ofType: NSSQLiteStoreType, at: url)
            if model.isConfiguration(withName: part, compatibleWithStoreMetadata: now) { return }
        }
        let now = try NSPersistentStoreCoordinator.metadataForPersistentStore(ofType: NSSQLiteStoreType, at: url)
        guard let data = now[key] as? Data, let old = unarchive(data) else { return }      // Core Data's own attempt follows
        try convert(url, from: old, to: model)
    }
    private static func unarchive(_ data: Data) -> NSManagedObjectModel? {
        guard let reader = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        reader.requiresSecureCoding = false
        return reader.decodeObject(forKey: NSKeyedArchiveRootObjectKey) as? NSManagedObjectModel
    }

    private static func convert(_ url: URL, from known: NSManagedObjectModel, to new: NSManagedObjectModel) throws {
        // What the old model's properties were called before that is no concern of the new one's, but Core Data matches by it.
        guard let old = known.copy() as? NSManagedObjectModel else { return }
        for entity in old.entities { for property in entity.properties { property.renamingIdentifier = nil } }
        let mapping = try NSMappingModel.inferredMappingModel(forSourceModel: old, destinationModel: new)
        let folder = url.deletingLastPathComponent().appendingPathComponent(".encore-migration-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let result = folder.appendingPathComponent(url.lastPathComponent)
        try NSMigrationManager(sourceModel: old, destinationModel: new).migrateStore(from: url, sourceType: NSSQLiteStoreType, options: nil, with: mapping,
                                                                                    toDestinationURL: result, destinationType: NSSQLiteStoreType, destinationOptions: nil)
        try NSPersistentStoreCoordinator(managedObjectModel: new).replacePersistentStore(at: url, destinationOptions: nil, withPersistentStoreFrom: result, sourceOptions: nil,
                                                                                        ofType: NSSQLiteStoreType)
    }

    /// Runs the app's own migration stages from the version the store is in.
    private static func walk(_ url: URL, _ metadata: [String: Any], _ plan: any SchemaMigrationPlan.Type) throws -> Bool {
        func model(_ version: any VersionedSchema.Type) -> NSManagedObjectModel { Model.make(EntityInfo.closure(version.models)) }
        guard var current = plan.schemas.reversed().first(where: { model($0).isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata) }) else { return false }
        func at(_ version: any VersionedSchema.Type, _ work: (ModelContext) throws -> Void) throws {
            let container = try ModelContainer(for: Schema(versionedSchema: version), migrationPlan: nil, configurations: [ModelConfiguration(url: url)])
            let context = ModelContext(container)
            try work(context)
            try context.save()
            for store in container.coordinator.persistentStores { try container.coordinator.remove(store) }
        }
        for stage in plan.stages {
            let ends: (from: any VersionedSchema.Type, to: any VersionedSchema.Type)
            switch stage {
            case .lightweight(let from, let to): ends = (from, to)
            case .custom(let from, let to, _, _): ends = (from, to)
            }
            guard ObjectIdentifier(ends.from) == ObjectIdentifier(current) else { continue }
            if case .custom(_, _, let before?, _) = stage { try at(ends.from, before) }
            let old = model(ends.from), new = model(ends.to)
            if old.entityVersionHashesByName != new.entityVersionHashesByName { try convert(url, from: old, to: new) }
            if case .custom(_, _, _, let after?) = stage { try at(ends.to, after) }
            current = ends.to
        }
        return true
    }
}
