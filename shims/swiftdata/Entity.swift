import CoreData
import Foundation

/// What a property of a model class is stored as.
indirect enum Kind {
    case plain(NSAttributeType)
    case coded                          // any other Codable value, as a property list
    case transformable(String?)
    case toOne(any PersistentModel.Type)
    case toMany(any PersistentModel.Type)

    var isToOne: Bool { if case .toOne = self { return true }; return false }
    var isRelationship: Bool { destination != nil }
    var destination: (any PersistentModel.Type)? {
        switch self {
        case .toOne(let type), .toMany(let type): return type
        default: return nil
        }
    }
}

final class Property {
    let name: String
    let originalName: String
    let keyPath: AnyKeyPath
    let valueType: Any.Type
    let isOptional: Bool
    let kind: Kind
    let defaultValue: Any?
    let attribute: Schema.Attribute?
    let relationship: Schema.Relationship?
    /// The other end of a relationship, found once every entity is known (EntityInfo.link).
    var inverse: Property?

    /// Core Data refuses names that NSObject has (description, hash…); model classes may use them.
    var stored: String { "m_" + name }
    var storedOriginal: String { "m_" + originalName }

    init(_ metadata: Schema.PropertyMetadata) {
        name = metadata.name
        keyPath = metadata.keypath
        valueType = type(of: metadata.keypath).valueType
        attribute = metadata.metadata as? Schema.Attribute
        relationship = metadata.metadata as? Schema.Relationship
        originalName = (attribute?.originalName).flatMap { $0.isEmpty ? nil : $0 } ?? (relationship?.originalName).flatMap { $0.isEmpty ? nil : $0 } ?? name
        defaultValue = metadata.defaultValue.flatMap(flattened)
        let optional = valueType as? any AnyOptional.Type
        isOptional = optional != nil
        let type = optional?.wrapped ?? valueType
        if let model = type as? any PersistentModel.Type {
            kind = .toOne(model)
        } else if let list = (valueType as? any RelationshipCollection.Type) ?? (type as? any RelationshipCollection.Type) {
            func element<C: RelationshipCollection>(_: C.Type) -> any PersistentModel.Type { C.PersistentElement.self }
            kind = .toMany(_openExistential(list, do: element))
        } else if let attribute, attribute.isTransformable {
            kind = .transformable(attribute.transformer)
        } else if let plain = Property.plain[ObjectIdentifier(type)] {
            kind = .plain(plain)
        } else if type is any Codable.Type {
            kind = .coded
        } else {
            kind = .transformable(nil)
        }
    }

    private static let plain: [ObjectIdentifier: NSAttributeType] = [
        ObjectIdentifier(String.self): .stringAttributeType, ObjectIdentifier(Bool.self): .booleanAttributeType,
        ObjectIdentifier(Int8.self): .integer16AttributeType, ObjectIdentifier(Int16.self): .integer16AttributeType,
        ObjectIdentifier(UInt8.self): .integer16AttributeType, ObjectIdentifier(UInt16.self): .integer32AttributeType,
        ObjectIdentifier(Int32.self): .integer32AttributeType, ObjectIdentifier(UInt32.self): .integer64AttributeType,
        ObjectIdentifier(Int.self): .integer64AttributeType, ObjectIdentifier(Int64.self): .integer64AttributeType,
        ObjectIdentifier(UInt.self): .integer64AttributeType, ObjectIdentifier(UInt64.self): .integer64AttributeType,
        ObjectIdentifier(Float.self): .floatAttributeType, ObjectIdentifier(Double.self): .doubleAttributeType,
        ObjectIdentifier(CGFloat.self): .doubleAttributeType, ObjectIdentifier(Decimal.self): .decimalAttributeType,
        ObjectIdentifier(Date.self): .dateAttributeType, ObjectIdentifier(Data.self): .binaryDataAttributeType,
        ObjectIdentifier(UUID.self): .UUIDAttributeType, ObjectIdentifier(URL.self): .URIAttributeType,
    ]

    // MARK: Values

    /// The object Core Data keeps for a value.
    func raw(_ value: Any) -> NSObject? {
        guard let value = flattened(value) else { return nil }
        switch kind {
        case .coded: return Property.encode(value).map { $0 as NSData }
        case .plain(.integer64AttributeType):
            if let large = value as? UInt64 { return NSNumber(value: Int64(bitPattern: large)) }
            if let large = value as? UInt { return NSNumber(value: Int64(bitPattern: UInt64(large))) }
            return value as AnyObject as? NSObject
        default: return value as AnyObject as? NSObject
        }
    }
    // In an array, since a property list has no lone strings and numbers.
    private static func encode(_ value: Any) -> Data? {
        func open<V>(_ value: V) -> Data? {
            guard let value = value as? any Encodable else { return nil }
            func pack<E: Encodable>(_ value: E) -> Data? {
                let encoder = PropertyListEncoder()
                encoder.outputFormat = .binary
                return try? encoder.encode([value])
            }
            return pack(value)
        }
        return _openExistential(value, do: open)
    }
    func decode<Value>(_ data: Data) -> Value? {
        func open<D: Decodable>(_: D.Type) -> Any? { (try? PropertyListDecoder().decode([D].self, from: data))?.first }
        let type = (Value.self as? any AnyOptional.Type)?.wrapped ?? Value.self
        guard let decodable = type as? any Decodable.Type else { return nil }
        return _openExistential(decodable, do: open) as? Value
    }

    /// The value of a property that has none stored: a row from before the property existed, or a required one never set.
    func missing<Value>() -> Value {
        if let none = Value.self as? any AnyOptional.Type, defaultValue == nil { return none.missingValue as! Value }
        if let value = defaultValue as? Value { return value }
        for empty in ["" as Any, false, 0, 0.0, Date(timeIntervalSinceReferenceDate: 0), Data(), UUID(), Decimal(0)] {
            if type(of: empty) == Value.self { return empty as! Value }
        }
        if let number = NSNumber(value: 0) as? Value { return number }
        if let first = (Value.self as? any CaseIterable.Type).flatMap(firstCase) as? Value { return first }
        if let type = Value.self as? any Decodable.Type {
            func open<D: Decodable>(_: D.Type) -> Any? {
                for text in ["[]", "{}"] { if let value = try? JSONDecoder().decode(D.self, from: Data(text.utf8)) { return value } }
                return nil
            }
            if let value = _openExistential(type, do: open) as? Value { return value }
        }
        fatalError("SwiftData: \(name) has no value")
    }
}

private func firstCase(_ type: any CaseIterable.Type) -> Any? {
    func open<C: CaseIterable>(_: C.Type) -> Any? { C.allCases.first }
    return _openExistential(type, do: open)
}

/// A model class: its properties, by name and by key path.
final class EntityInfo {
    let type: any PersistentModel.Type
    let name: String
    let properties: [Property]
    let byName: [String: Property]
    let unique: [[String]]
    let indices: [[String]]
    private let byPath: [AnyKeyPath: Property]
    private var known: [ObjectIdentifier: (path: AnyKeyPath, property: Property)] = [:]     // literal key paths are one object each
    private let lock = NSLock()

    private static var all: [ObjectIdentifier: EntityInfo] = [:]
    private static let allLock = NSRecursiveLock()

    static func of(_ type: any PersistentModel.Type) -> EntityInfo {
        allLock.lock()
        defer { allLock.unlock() }
        if let info = all[ObjectIdentifier(type)] { return info }
        let info = EntityInfo(type)
        all[ObjectIdentifier(type)] = info
        info.link()
        return info
    }

    private init(_ type: any PersistentModel.Type) {
        self.type = type
        name = Schema.entityName(for: type)
        let metadata = type.schemaMetadata
        let constraints = metadata.compactMap { $0.metadata as? any PathLists }
        properties = metadata.filter { !($0.metadata is any PathLists) }.map(Property.init)
        byName = Dictionary(properties.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        byPath = Dictionary(properties.map { ($0.keyPath, $0) }, uniquingKeysWith: { first, _ in first })
        let paths = byPath
        func names(_ lists: [[AnyKeyPath]]) -> [[String]] { lists.map { $0.compactMap { paths[$0]?.name } }.filter { !$0.isEmpty } }
        unique = properties.filter { $0.attribute?.isUnique == true }.map { [$0.name] }
            + constraints.filter { $0.isUnique }.flatMap { names($0.paths) }
        indices = constraints.filter { !$0.isUnique }.flatMap { names($0.paths) }
    }

    /// Pairs relationships: by the inverse one end names, else by there being only one candidate on each side.
    private func link() {
        for property in properties where property.inverse == nil {
            guard let destination = property.kind.destination else { continue }
            let other = EntityInfo.of(destination)
            if property.inverse != nil { continue }     // reading the other class paired it already
            let back = other.properties.filter { $0.kind.destination.map(ObjectIdentifier.init) == ObjectIdentifier(type) && ($0 !== property) }
            let named = property.relationship?.inverseKeyPath.flatMap { other.byPath[$0] }
                ?? back.first { $0.relationship?.inverseKeyPath.map { self.byPath[$0] === property } ?? false }
            if let named {
                property.inverse = named
                if named.inverse == nil { named.inverse = property }
                continue
            }
            if property.relationship?.inverseKeyPath != nil { continue }
            let free = back.filter { $0.inverse == nil && $0.relationship?.inverseKeyPath == nil }
            let rivals = properties.filter {
                $0.kind.destination.map(ObjectIdentifier.init) == ObjectIdentifier(destination) && $0.inverse == nil && $0.relationship?.inverseKeyPath == nil
                    && !back.contains { $0.relationship?.inverseKeyPath.map { path in self.byPath[path] === property } ?? false }
            }
            if free.count == 1, rivals.count == 1, other !== self {
                property.inverse = free[0]
                free[0].inverse = property
            }
        }
    }

    func property(_ path: AnyKeyPath) -> Property {
        guard let property = find(path) else { fatalError("SwiftData: \(path) is not a stored property of \(name)") }
        return property
    }
    func find(_ path: AnyKeyPath) -> Property? {
        lock.lock()
        defer { lock.unlock() }
        if let hit = known[ObjectIdentifier(path)] { return hit.property }
        guard let property = byPath[path] else { return nil }
        if known.count < 4096 { known[ObjectIdentifier(path)] = (path, property) }
        return property
    }

    /// The classes that belong in one store with these: whatever they link to.
    static func closure(_ types: [any PersistentModel.Type]) -> [EntityInfo] {
        var found: [EntityInfo] = [], seen: Set<ObjectIdentifier> = [], left = types.map(of)
        while !left.isEmpty {
            let info = left.removeFirst()
            guard seen.insert(ObjectIdentifier(info.type)).inserted else { continue }
            found.append(info)
            left += info.properties.compactMap { $0.kind.destination.map(of) }
        }
        return found
    }
}

/// `Schema.Unique` and `Schema.Index`, which `#Unique` and `#Index` leave among a class's properties.
protocol PathLists { var paths: [[AnyKeyPath]] { get }; var isUnique: Bool { get } }

enum Model {
    /// The Core Data model for a set of classes. `parts`: which classes go to which store, when there are several.
    static func make(_ entities: [EntityInfo], parts: [String: Set<String>] = [:]) -> NSManagedObjectModel {
        let model = NSManagedObjectModel()
        var made: [String: NSEntityDescription] = [:]
        for info in entities {
            let entity = NSEntityDescription()
            entity.name = info.name
            entity.managedObjectClassName = NSStringFromClass(ModelObject.self)
            made[info.name] = entity
        }
        for info in entities {
            guard let entity = made[info.name] else { continue }
            for property in info.properties {
                let description: NSPropertyDescription
                switch property.kind {
                case .toOne, .toMany: continue
                case .plain(let type):
                    let attribute = NSAttributeDescription()
                    attribute.attributeType = type
                    if type == .binaryDataAttributeType, property.attribute?.options.contains(.externalStorage) == true { attribute.allowsExternalBinaryDataStorage = true }
                    description = attribute
                case .coded:
                    let attribute = NSAttributeDescription()
                    attribute.attributeType = .binaryDataAttributeType
                    description = attribute
                case .transformable(let transformer):
                    let attribute = NSAttributeDescription()
                    attribute.attributeType = .transformableAttributeType
                    attribute.valueTransformerName = transformer ?? NSValueTransformerName.secureUnarchiveFromDataTransformerName.rawValue
                    description = attribute
                }
                description.name = property.stored
                if property.originalName != property.name { description.renamingIdentifier = property.storedOriginal }
                description.isOptional = true       // a missing value reads as the property's default (Property.missing)
                description.isTransient = property.attribute?.options.contains(.ephemeral) ?? false
                description.versionHashModifier = property.attribute?.hashModifier
                entity.properties.append(description)
            }
        }
        var links: [String: NSRelationshipDescription] = [:]
        func relationship(_ info: EntityInfo, _ property: Property) -> NSRelationshipDescription {
            let relationship = NSRelationshipDescription()
            relationship.name = property.stored
            if property.originalName != property.name { relationship.renamingIdentifier = property.storedOriginal }
            relationship.destinationEntity = property.kind.destination.flatMap { made[Schema.entityName(for: $0)] }
            relationship.isOptional = true
            relationship.maxCount = property.kind.isToOne ? 1 : 0
            relationship.isOrdered = !property.kind.isToOne
            relationship.versionHashModifier = property.relationship?.hashModifier
            switch property.relationship?.deleteRule {
            case .cascade: relationship.deleteRule = .cascadeDeleteRule
            case .deny: relationship.deleteRule = .denyDeleteRule
            case .noAction: relationship.deleteRule = .noActionDeleteRule
            default: relationship.deleteRule = .nullifyDeleteRule
            }
            return relationship
        }
        for info in entities {
            for property in info.properties where property.kind.isRelationship {
                let link = relationship(info, property)
                links[info.name + "." + property.name] = link
                made[info.name]?.properties.append(link)
            }
        }
        for info in entities {
            for property in info.properties where property.kind.isRelationship {
                guard let link = links[info.name + "." + property.name], link.inverseRelationship == nil, let destination = link.destinationEntity else { continue }
                if let inverse = property.inverse, let back = links[(destination.name ?? "") + "." + inverse.name] {
                    link.inverseRelationship = back
                    if back.inverseRelationship == nil { back.inverseRelationship = link }
                } else {        // Core Data needs one to clear the link when the other row goes
                    let back = NSRelationshipDescription()
                    back.name = "encore_" + info.name + "_" + property.name
                    back.destinationEntity = made[info.name]
                    back.isOptional = true
                    back.maxCount = 0
                    back.deleteRule = .nullifyDeleteRule
                    back.inverseRelationship = link
                    destination.properties.append(back)
                    link.inverseRelationship = back
                }
            }
        }
        for info in entities {
            guard let entity = made[info.name] else { continue }
            let plain = { (name: String) in info.byName[name].map { !$0.kind.isRelationship } ?? false }
            entity.uniquenessConstraints = info.unique.filter { $0.allSatisfy(plain) }.map { $0.map { "m_" + $0 } }
            entity.indexes = info.indices.filter { $0.allSatisfy(plain) }.enumerated().map { number, names in
                NSFetchIndexDescription(name: "by" + names.joined(separator: "_"), elements: names.compactMap {
                    entity.propertiesByName["m_" + $0].map { NSFetchIndexElementDescription(property: $0, collationType: .binary) }
                })
            }
        }
        model.entities = Array(made.values)
        for (name, entities) in parts { model.setEntities(entities.compactMap { made[$0] }, forConfigurationName: name) }
        return model
    }
}
