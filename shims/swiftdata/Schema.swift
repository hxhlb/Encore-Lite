import Foundation

final public class Schema: Codable, Hashable {
    public static let schemaEncodingVersion = Version(1, 0, 0)
    final public let encodingVersion: Version
    final public let version: Version
    final public let entities: [Entity]
    final public let entitiesByName: [String: Entity]
    let types: [any PersistentModel.Type]

    // Apps call the initializing entry of the ones that SwiftData does not declare `convenience`.
    public init() {
        encodingVersion = Schema.schemaEncodingVersion
        version = Version(1, 0, 0)
        entities = []
        entitiesByName = [:]
        types = []
    }
    public init(_ entities: Entity..., version: Version = Version(1, 0, 0)) {
        encodingVersion = Schema.schemaEncodingVersion
        self.version = version
        self.entities = entities
        entitiesByName = Dictionary(entities.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        types = []
    }
    public init(_ types: [any PersistentModel.Type], version: Version = Version(1, 0, 0)) {
        encodingVersion = Schema.schemaEncodingVersion
        self.version = version
        entities = EntityInfo.closure(types).map(Entity.init)
        entitiesByName = Dictionary(entities.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        self.types = types
    }
    convenience public init(versionedSchema: any VersionedSchema.Type) { self.init(versionedSchema.models, version: versionedSchema.versionIdentifier) }

    private enum CodingKeys: String, CodingKey { case encodingVersion, version, entities }
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        encodingVersion = try container.decode(Version.self, forKey: .encodingVersion)
        version = try container.decode(Version.self, forKey: .version)
        entities = try container.decode([Entity].self, forKey: .entities)
        entitiesByName = Dictionary(entities.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        types = []
    }
    final public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(encodingVersion, forKey: .encodingVersion)
        try container.encode(version, forKey: .version)
        try container.encode(entities, forKey: .entities)
    }
    public static func == (lhs: Schema, rhs: Schema) -> Bool { lhs === rhs || lhs.version == rhs.version && Set(lhs.entities) == Set(rhs.entities) }
    final public func hash(into hasher: inout Hasher) { hasher.combine(version); hasher.combine(Set(entities)) }
    final public var hashValue: Int { var hasher = Hasher(); hash(into: &hasher); return hasher.finalize() }
    final public func save(to toURL: URL) throws { try JSONEncoder().encode(self).write(to: toURL) }
    public static func load(from fromURL: URL) throws -> Schema { try JSONDecoder().decode(Schema.self, from: Data(contentsOf: fromURL)) }
    final public func entity<T>(for type: T.Type) -> Entity? where T: PersistentModel { entitiesByName[Schema.entityName(for: type)] }
    public static func entityName<T>(for type: T.Type) -> String where T: PersistentModel { String(describing: type) }

    public struct Version: Codable, Comparable, CustomStringConvertible, Hashable {
        public let major: Int
        public let minor: Int
        public let patch: Int
        public init(_ major: Int, _ minor: Int, _ patch: Int) { self.major = major; self.minor = minor; self.patch = patch }
        @inlinable public static func == (lhs: Version, rhs: Version) -> Bool { !(lhs < rhs) && !(lhs > rhs) }
        public static func < (lhs: Version, rhs: Version) -> Bool { (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch) }
        public var description: String { "\(major).\(minor).\(patch)" }
        public func hash(into hasher: inout Hasher) { hasher.combine(major); hasher.combine(minor); hasher.combine(patch) }
        public var hashValue: Int { var hasher = Hasher(); hash(into: &hasher); return hasher.finalize() }
    }

    public struct PropertyMetadata {
        let name: String
        let keypath: AnyKeyPath
        let defaultValue: Any?
        let metadata: (any SchemaProperty)?
        public init(name: String, keypath: AnyKeyPath, defaultValue: Any? = nil, metadata: (any SchemaProperty)? = nil) {
            self.name = name
            self.keypath = keypath
            self.defaultValue = defaultValue
            self.metadata = metadata
        }
    }
}
extension Schema: CustomDebugStringConvertible {
    final public var debugDescription: String { "Schema(\(version)): " + entities.map(\.name).joined(separator: ", ") }
}

public protocol SchemaProperty: Decodable, Encodable, Hashable {
    var name: String { get set }
    var originalName: String { get set }
    var valueType: any Any.Type { get set }
    var isAttribute: Bool { get }
    var isRelationship: Bool { get }
    var isTransient: Bool { get }
    var isOptional: Bool { get }
    var isUnique: Bool { get }
}
extension SchemaProperty {
    public var isAttribute: Bool { false }
    public var isRelationship: Bool { false }
    public var isTransient: Bool { false }
    public var isOptional: Bool { valueType is any AnyOptional.Type }
}

private func same(_ lhs: any SchemaProperty, _ rhs: any SchemaProperty) -> Bool {
    func open<P: SchemaProperty>(_ lhs: P) -> Bool { rhs as? P == lhs }
    return open(lhs)
}

extension Schema {
    final public class Entity: Codable, Hashable, CustomDebugStringConvertible {
        final public var name: String
        final public var subentities: Set<Entity> = []
        final public var superentityName: String?
        weak var parent: Entity?
        final public var superentity: Entity? { get { parent } set { parent = newValue; superentityName = newValue?.name } }
        final public var storedProperties: [any SchemaProperty] = []
        final public var inheritedProperties: [any SchemaProperty] = []
        final public var properties: [any SchemaProperty] { inheritedProperties + storedProperties }
        final public var attributes: Set<Attribute> = []
        final public var relationships: Set<Relationship> = []
        final public var attributesByName: [String: Attribute] = [:]
        final public var relationshipsByName: [String: Relationship] = [:]
        final public var storedPropertiesByName: [String: any SchemaProperty] = [:]
        final public var inheritedPropertiesByName: [String: any SchemaProperty] = [:]
        final public var uniquenessConstraints: [[String]] = []
        final public var indices: [[String]] = []

        public init(_ name: String) { self.name = name }
        public init(_ name: String, subentities: Entity..., properties: any SchemaProperty...) {
            self.name = name
            keep(properties)
            self.subentities = Set(subentities)
            for entity in subentities { entity.superentity = self }
        }
        public init(_ name: String, properties: any SchemaProperty...) { self.name = name; keep(properties) }
        private func keep(_ properties: [any SchemaProperty]) {
            storedProperties = properties
            let attributes = properties.compactMap { $0 as? Attribute }, relationships = properties.compactMap { $0 as? Relationship }
            self.attributes = Set(attributes)
            self.relationships = Set(relationships)
            attributesByName = Dictionary(attributes.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            relationshipsByName = Dictionary(relationships.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            storedPropertiesByName = Dictionary(properties.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            uniquenessConstraints = attributes.filter(\.isUnique).map { [$0.name] }
        }

        init(_ info: EntityInfo) {
            name = info.name
            keep(info.properties.map { property in
                if let destination = property.kind.destination {
                    let relationship = property.relationship ?? Relationship()
                    relationship.name = property.name
                    relationship.originalName = property.originalName
                    relationship.valueType = property.valueType
                    relationship.keypath = property.keyPath
                    relationship.destination = Schema.entityName(for: destination)
                    relationship.inverseName = property.inverse?.name
                    if relationship.inverseKeyPath == nil { relationship.inverseKeyPath = property.inverse?.keyPath }
                    if property.kind.isToOne { relationship.maximumModelCount = 1 }
                    return relationship
                }
                let attribute = property.attribute ?? Attribute(name: property.name, valueType: property.valueType)
                attribute.name = property.name
                attribute.originalName = property.originalName
                attribute.valueType = property.valueType
                attribute.isOptional = property.isOptional
                if attribute.defaultValue == nil { attribute.defaultValue = property.defaultValue }
                return attribute
            })
            uniquenessConstraints = info.unique
            indices = info.indices
        }

        private enum CodingKeys: String, CodingKey { case name, superentityName, attributes, relationships, uniquenessConstraints, indices, subentities }
        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let attributes = try container.decode([Attribute].self, forKey: .attributes), relationships = try container.decode([Relationship].self, forKey: .relationships)
            name = try container.decode(String.self, forKey: .name)
            keep(attributes as [any SchemaProperty] + relationships as [any SchemaProperty])
            superentityName = try container.decodeIfPresent(String.self, forKey: .superentityName)
            uniquenessConstraints = try container.decode([[String]].self, forKey: .uniquenessConstraints)
            indices = try container.decode([[String]].self, forKey: .indices)
            subentities = Set(try container.decode([Entity].self, forKey: .subentities))
            for entity in subentities { entity.parent = self }
        }
        final public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(name, forKey: .name)
            try container.encodeIfPresent(superentityName, forKey: .superentityName)
            try container.encode(storedProperties.compactMap { $0 as? Attribute }, forKey: .attributes)
            try container.encode(storedProperties.compactMap { $0 as? Relationship }, forKey: .relationships)
            try container.encode(uniquenessConstraints, forKey: .uniquenessConstraints)
            try container.encode(indices, forKey: .indices)
            try container.encode(Array(subentities), forKey: .subentities)
        }
        public static func == (lhs: Entity, rhs: Entity) -> Bool {
            lhs === rhs || lhs.name == rhs.name && lhs.superentityName == rhs.superentityName && lhs.attributes == rhs.attributes && lhs.relationships == rhs.relationships
        }
        final public func hash(into hasher: inout Hasher) { hasher.combine(name); hasher.combine(superentityName) }
        final public var hashValue: Int { var hasher = Hasher(); hash(into: &hasher); return hasher.finalize() }
        final public var debugDescription: String { "Entity(\(name)): " + properties.map(\.name).joined(separator: ", ") }
    }

    public class Attribute: SchemaProperty, CustomDebugStringConvertible {
        public var name: String
        public var originalName: String
        public var options: [Option]
        public var valueType: any Any.Type
        public var defaultValue: Any?
        public var isOptional: Bool
        public var hashModifier: String?

        public struct Option {
            enum Case: Codable, Hashable { case unique, externalStorage, allowsCloudEncryption, preserveValueOnDeletion, ephemeral, spotlight, transformable(String) }
            let value: Case
            public static var unique: Option { Option(value: .unique) }
            public static func transformable(by transformerType: ValueTransformer.Type) -> Option {
                // Registered under its class name, as SwiftData does, so that Core Data finds it.
                let name = NSStringFromClass(transformerType)
                if ValueTransformer(forName: NSValueTransformerName(name)) == nil { ValueTransformer.setValueTransformer(transformerType.init(), forName: NSValueTransformerName(name)) }
                return Option(value: .transformable(name))
            }
            public static func transformable(by transformerName: String) -> Option { Option(value: .transformable(transformerName)) }
            public static var externalStorage: Option { Option(value: .externalStorage) }
            public static var allowsCloudEncryption: Option { Option(value: .allowsCloudEncryption) }
            public static var preserveValueOnDeletion: Option { Option(value: .preserveValueOnDeletion) }
            public static var ephemeral: Option { Option(value: .ephemeral) }
            public static var spotlight: Option { Option(value: .spotlight) }
        }

        public init(_ options: Option..., originalName: String? = nil, hashModifier: String? = nil) {
            name = ""
            self.originalName = originalName ?? ""
            self.options = options
            valueType = Any.self
            isOptional = false
            self.hashModifier = hashModifier
        }
        public init(name: String, originalName: String? = nil, options: [Option] = [], valueType: any Any.Type, defaultValue: Any? = nil, hashModifier: String? = nil) {
            self.name = name
            self.originalName = originalName ?? name
            self.options = options
            self.valueType = valueType
            self.defaultValue = defaultValue
            self.hashModifier = hashModifier
            isOptional = valueType is any AnyOptional.Type
        }
        enum CodingKeys: String, CodingKey { case name, originalName, options, valueType, isOptional, hashModifier }
        required public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            name = try container.decode(String.self, forKey: .name)
            originalName = try container.decode(String.self, forKey: .originalName)
            options = try container.decode([Option].self, forKey: .options)
            isOptional = try container.decode(Bool.self, forKey: .isOptional)
            hashModifier = try container.decodeIfPresent(String.self, forKey: .hashModifier)
            valueType = (try container.decodeIfPresent(String.self, forKey: .valueType)).flatMap(_typeByName) ?? Any.self
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(name, forKey: .name)
            try container.encode(originalName, forKey: .originalName)
            try container.encode(options, forKey: .options)
            try container.encodeIfPresent(_mangledTypeName(valueType), forKey: .valueType)
            try container.encode(isOptional, forKey: .isOptional)
            try container.encodeIfPresent(hashModifier, forKey: .hashModifier)
        }
        public static func == (lhs: Attribute, rhs: Attribute) -> Bool {
            lhs === rhs || lhs.name == rhs.name && lhs.originalName == rhs.originalName && lhs.options == rhs.options && lhs.valueType == rhs.valueType && lhs.hashModifier == rhs.hashModifier
        }
        public func hash(into hasher: inout Hasher) { hasher.combine(name); hasher.combine(originalName); hasher.combine(options) }
        public var hashValue: Int { var hasher = Hasher(); hash(into: &hasher); return hasher.finalize() }
        public var isAttribute: Bool { true }
        public var isRelationship: Bool { false }
        public var isTransient: Bool { false }
        public var isUnique: Bool { options.contains(.unique) }
        public var isTransformable: Bool { transformer != nil }
        var transformer: String? {
            for option in options { if case .transformable(let name) = option.value { return name } }
            return nil
        }
        public var debugDescription: String { "Attribute(\(name): \(valueType))" }
    }

    final public class CompositeAttribute: Attribute {
        final public var properties: [Attribute] = []
        override public init(name: String, originalName: String? = nil, options: [Option] = [], valueType: any Any.Type, defaultValue: Any? = nil, hashModifier: String? = nil) {
            super.init(name: name, originalName: originalName, options: options, valueType: valueType, defaultValue: defaultValue, hashModifier: hashModifier)
        }
        private enum Keys: String, CodingKey { case properties }
        required public init(from decoder: any Decoder) throws {
            properties = try decoder.container(keyedBy: Keys.self).decode([Attribute].self, forKey: .properties)
            try super.init(from: decoder)
        }
        override final public func encode(to encoder: any Encoder) throws {
            try super.encode(to: encoder)
            var container = encoder.container(keyedBy: Keys.self)
            try container.encode(properties, forKey: .properties)
        }
        override final public var debugDescription: String { "CompositeAttribute(\(name): \(valueType))" }
    }

    final public class Relationship: SchemaProperty, CustomDebugStringConvertible {
        final public var name: String = ""
        final public var originalName: String
        final public var keypath: AnyKeyPath?
        final public var options: [Option]
        final public var valueType: any Any.Type = Any.self
        final public var destination: String = ""
        final public var deleteRule: DeleteRule
        final public var inverseName: String?
        final public var inverseKeyPath: AnyKeyPath?
        final public var minimumModelCount: Int?
        final public var maximumModelCount: Int?
        final public var hashModifier: String?
        final public var isToOneRelationship: Bool { maximumModelCount == 1 }

        public enum DeleteRule: String, Codable { case noAction, nullify, cascade, deny }
        public struct Option: Codable, Hashable, CustomDebugStringConvertible {
            private var name = "unique"
            public static var unique: Option { Option() }
            public var debugDescription: String { name }
            public static func == (a: Option, b: Option) -> Bool { a.name == b.name }
            public func hash(into hasher: inout Hasher) { hasher.combine(name) }
            public var hashValue: Int { name.hashValue }
        }

        public init(_ options: Option..., deleteRule: DeleteRule = .nullify, minimumModelCount: Int? = 0, maximumModelCount: Int? = 0,
                    originalName: String? = nil, inverse: AnyKeyPath? = nil, hashModifier: String? = nil) {
            self.options = options
            self.deleteRule = deleteRule
            self.minimumModelCount = minimumModelCount
            self.maximumModelCount = maximumModelCount
            self.originalName = originalName ?? ""
            inverseKeyPath = inverse
            self.hashModifier = hashModifier
        }
        private enum CodingKeys: String, CodingKey { case name, originalName, options, destination, deleteRule, inverseName, minimumModelCount, maximumModelCount, hashModifier }
        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            name = try container.decode(String.self, forKey: .name)
            originalName = try container.decode(String.self, forKey: .originalName)
            options = try container.decode([Option].self, forKey: .options)
            destination = try container.decode(String.self, forKey: .destination)
            deleteRule = try container.decode(DeleteRule.self, forKey: .deleteRule)
            inverseName = try container.decodeIfPresent(String.self, forKey: .inverseName)
            minimumModelCount = try container.decodeIfPresent(Int.self, forKey: .minimumModelCount)
            maximumModelCount = try container.decodeIfPresent(Int.self, forKey: .maximumModelCount)
            hashModifier = try container.decodeIfPresent(String.self, forKey: .hashModifier)
        }
        final public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(name, forKey: .name)
            try container.encode(originalName, forKey: .originalName)
            try container.encode(options, forKey: .options)
            try container.encode(destination, forKey: .destination)
            try container.encode(deleteRule, forKey: .deleteRule)
            try container.encodeIfPresent(inverseName, forKey: .inverseName)
            try container.encodeIfPresent(minimumModelCount, forKey: .minimumModelCount)
            try container.encodeIfPresent(maximumModelCount, forKey: .maximumModelCount)
            try container.encodeIfPresent(hashModifier, forKey: .hashModifier)
        }
        final public var isUnique: Bool { options.contains(.unique) }
        final public var isAttribute: Bool { false }
        final public var isRelationship: Bool { true }
        final public var isTransient: Bool { false }
        public static func == (lhs: Relationship, rhs: Relationship) -> Bool {
            lhs === rhs || lhs.name == rhs.name && lhs.destination == rhs.destination && lhs.deleteRule == rhs.deleteRule && lhs.inverseName == rhs.inverseName
                && lhs.originalName == rhs.originalName && lhs.options == rhs.options
        }
        final public func hash(into hasher: inout Hasher) { hasher.combine(name); hasher.combine(destination); hasher.combine(deleteRule) }
        final public var hashValue: Int { var hasher = Hasher(); hash(into: &hasher); return hasher.finalize() }
        final public var debugDescription: String { "Relationship(\(name) -> \(destination))" }
    }

    final public class Index<T>: SchemaProperty, CustomDebugStringConvertible, Hashable, Codable, PathLists where T: PersistentModel {
        public enum Types<P> where P: PersistentModel {
            case binary([PartialKeyPath<P>])
            case rtree([PartialKeyPath<P>])
        }
        private var given = (name: "", originalName: "", valueType: Any.self as Any.Type)
        final public var name: String { get { given.name } set { given.name = newValue } }
        final public var originalName: String { get { given.originalName } set { given.originalName = newValue } }
        final public var valueType: any Any.Type { get { given.valueType } set { given.valueType = newValue } }
        final public var isUnique: Bool { false }
        final public let indices: [Types<T>]
        var paths: [[AnyKeyPath]] { indices.map { switch $0 { case .binary(let paths), .rtree(let paths): return paths } } }
        public init(_ indices: Types<T>...) { self.indices = indices }
        public init(_ binaryIndices: [PartialKeyPath<T>]...) { indices = binaryIndices.map { .binary($0) } }
        public static func == (lhs: Index<T>, rhs: Index<T>) -> Bool { lhs.paths == rhs.paths }
        final public func hash(into hasher: inout Hasher) { hasher.combine(paths) }
        final public var hashValue: Int { paths.hashValue }
        final public var debugDescription: String { "Index(\(paths))" }
        public enum CodingKeys: CodingKey { case indices }
        final public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(paths.map { $0.compactMap { EntityInfo.of(T.self).find($0)?.name } }, forKey: .indices)
        }
        public init(from decoder: any Decoder) throws {
            let names = try decoder.container(keyedBy: CodingKeys.self).decode([[String]].self, forKey: .indices)
            indices = names.map { .binary($0.compactMap { EntityInfo.of(T.self).byName[$0]?.keyPath as? PartialKeyPath<T> }) }
        }
    }

    final public class Unique<T>: SchemaProperty, CustomDebugStringConvertible, Hashable, Codable, PathLists where T: PersistentModel {
        private var given = (name: "", originalName: "", valueType: Any.self as Any.Type)
        final public var name: String { get { given.name } set { given.name = newValue } }
        final public var originalName: String { get { given.originalName } set { given.originalName = newValue } }
        final public var valueType: any Any.Type { get { given.valueType } set { given.valueType = newValue } }
        final public var isUnique: Bool { true }
        final public let constraints: [[PartialKeyPath<T>]]
        var paths: [[AnyKeyPath]] { constraints }
        public init(_ constraints: [PartialKeyPath<T>]...) { self.constraints = constraints }
        public static func == (lhs: Unique<T>, rhs: Unique<T>) -> Bool { lhs.constraints == rhs.constraints }
        final public func hash(into hasher: inout Hasher) { hasher.combine(constraints) }
        final public var hashValue: Int { constraints.hashValue }
        final public var debugDescription: String { "Unique(\(constraints))" }
        public enum CodingKeys: CodingKey { case constraints }
        final public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(constraints.map { $0.compactMap { EntityInfo.of(T.self).find($0)?.name } }, forKey: .constraints)
        }
        public init(from decoder: any Decoder) throws {
            let names = try decoder.container(keyedBy: CodingKeys.self).decode([[String]].self, forKey: .constraints)
            constraints = names.map { $0.compactMap { EntityInfo.of(T.self).byName[$0]?.keyPath as? PartialKeyPath<T> } }
        }
    }
}
extension Schema.Attribute.Option: Codable {
    public init(from decoder: any Decoder) throws { value = try Case(from: decoder) }
    public func encode(to encoder: any Encoder) throws { try value.encode(to: encoder) }
}
extension Schema.Attribute.Option: Hashable {
    public static func == (lhs: Schema.Attribute.Option, rhs: Schema.Attribute.Option) -> Bool { lhs.value == rhs.value }
    public func hash(into hasher: inout Hasher) { hasher.combine(value) }
    public var hashValue: Int { value.hashValue }
}
extension Schema.Attribute.Option: CustomDebugStringConvertible { public var debugDescription: String { "\(value)" } }

public protocol VersionedSchema {
    static var models: [any PersistentModel.Type] { get }
    static var versionIdentifier: Schema.Version { get }
}
public protocol SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { get }
    static var stages: [MigrationStage] { get }
}
public enum MigrationStage {
    case lightweight(fromVersion: any VersionedSchema.Type, toVersion: any VersionedSchema.Type)
    case custom(fromVersion: any VersionedSchema.Type, toVersion: any VersionedSchema.Type,
                willMigrate: ((_ context: ModelContext) throws -> Void)?, didMigrate: ((_ context: ModelContext) throws -> Void)?)
}

public struct SwiftDataError: Error, Hashable {
    enum Case: String { case includePendingChangesWithBatchSize, unsupportedPredicate, unsupportedKeyPath, sortingPendingChangesWithIdentifiers, unsupportedSortDescriptor,
        duplicateConfiguration, configurationFileNameTooLong, configurationFileNameContainsInvalidCharacters, configurationSchemaNotFoundInContainerSchema,
        loadIssueModelContainer, modelValidationFailure, missingModelContext, backwardMigration, unknownSchema, historyTokenExpired, invalidTransactionFetchRequest }
    let value: Case
    var underlying: (any Error)?
    init(_ value: Case, _ underlying: (any Error)? = nil) { self.value = value; self.underlying = underlying }
    public static func == (lhs: SwiftDataError, rhs: SwiftDataError) -> Bool { lhs.value == rhs.value }
    public func hash(into hasher: inout Hasher) { hasher.combine(value) }
    public var hashValue: Int { value.hashValue }
    public static let includePendingChangesWithBatchSize = SwiftDataError(.includePendingChangesWithBatchSize)
    public static let unsupportedPredicate = SwiftDataError(.unsupportedPredicate)
    public static let unsupportedKeyPath = SwiftDataError(.unsupportedKeyPath)
    public static let sortingPendingChangesWithIdentifiers = SwiftDataError(.sortingPendingChangesWithIdentifiers)
    public static let unsupportedSortDescriptor = SwiftDataError(.unsupportedSortDescriptor)
    public static let duplicateConfiguration = SwiftDataError(.duplicateConfiguration)
    public static let configurationFileNameTooLong = SwiftDataError(.configurationFileNameTooLong)
    public static let configurationFileNameContainsInvalidCharacters = SwiftDataError(.configurationFileNameContainsInvalidCharacters)
    public static let configurationSchemaNotFoundInContainerSchema = SwiftDataError(.configurationSchemaNotFoundInContainerSchema)
    public static let loadIssueModelContainer = SwiftDataError(.loadIssueModelContainer)
    public static let modelValidationFailure = SwiftDataError(.modelValidationFailure)
    public static let missingModelContext = SwiftDataError(.missingModelContext)
    public static let backwardMigration = SwiftDataError(.backwardMigration)
    public static let unknownSchema = SwiftDataError(.unknownSchema)
    public static let historyTokenExpired = SwiftDataError(.historyTokenExpired)
    public static let invalidTransactionFetchRequest = SwiftDataError(.invalidTransactionFetchRequest)
    public static func ~= (lhs: SwiftDataError, rhs: any Error) -> Bool { (rhs as? SwiftDataError) == lhs }
}
