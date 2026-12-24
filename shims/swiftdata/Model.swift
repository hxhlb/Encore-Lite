import CoreData
import Foundation
import Observation

// SwiftData (iOS 17) on iOS 16's Core Data. What the @Model macro writes into an app calls the declarations in this file:
// every stored property of a model class reads and writes through `persistentBackingData`.

public protocol PersistentModel: AnyObject, Observation.Observable, Hashable, Identifiable {
    init(backingData: any BackingData<Self>)
    var persistentBackingData: any BackingData<Self> { get set }
    static var schemaMetadata: [Schema.PropertyMetadata] { get }
}

public protocol RelationshipCollection {
    associatedtype PersistentElement: PersistentModel
}
extension Array: RelationshipCollection where Element: PersistentModel { public typealias PersistentElement = Element }
extension Optional: RelationshipCollection where Wrapped: Sequence, Wrapped.Element: PersistentModel {
    public typealias PersistentElement = Wrapped.Element
}

public protocol BackingData<Model> {
    associatedtype Model: PersistentModel
    init(for modelType: Model.Type)
    var persistentModelID: PersistentIdentifier? { get set }
    var metadata: Any { get }
    @_disfavoredOverload func getValue<Value>(forKey: KeyPath<Model, Value>) -> Value where Value: Decodable
    func getValue<Value>(forKey: KeyPath<Model, Value>) -> Value where Value: PersistentModel
    func getValue<Value>(forKey: KeyPath<Model, Value?>) -> Value? where Value: PersistentModel
    func getValue<Value, OtherModel>(forKey: KeyPath<Model, Value>) -> Value where Value: RelationshipCollection, OtherModel == Value.PersistentElement
    func getValue<Value, OtherModel>(forKey: KeyPath<Model, Value>) -> Value where Value: Decodable, Value: RelationshipCollection, OtherModel == Value.PersistentElement
    func getTransformableValue<Value>(forKey: KeyPath<Model, Value>) -> Value
    @_disfavoredOverload func setValue<Value>(forKey: KeyPath<Model, Value>, to newValue: Value) where Value: Encodable
    func setValue<Value>(forKey: KeyPath<Model, Value>, to newValue: Value) where Value: PersistentModel
    func setValue<Value>(forKey: KeyPath<Model, Value?>, to newValue: Value?) where Value: PersistentModel
    func setValue<Value, OtherModel>(forKey: KeyPath<Model, Value>, to newValue: Value) where Value: RelationshipCollection, OtherModel == Value.PersistentElement
    func setValue<Value, OtherModel>(forKey: KeyPath<Model, Value>, to newValue: Value) where Value: Encodable, Value: RelationshipCollection, OtherModel == Value.PersistentElement
    func setTransformableValue<Value>(forKey: KeyPath<Model, Value>, to newValue: Value)
}

/// What a model's values are kept in, whatever its type.
class AnyBacking { var record: Record; init(_ record: Record) { self.record = record } }

final class DefaultBackingData<Model: PersistentModel>: AnyBacking, BackingData {
    init(for modelType: Model.Type) { super.init(Record(EntityInfo.of(modelType))) }
    override init(_ record: Record) { super.init(record) }
    var persistentModelID: PersistentIdentifier? { get { record.identifier } set { if let newValue { record.identity = newValue.id.identity } } }
    var metadata: Any { Model.schemaMetadata }

    private func property(_ path: AnyKeyPath) -> Property { record.info.property(path) }
    func getValue<Value>(forKey: KeyPath<Model, Value>) -> Value where Value: Decodable { record.attribute(property(forKey)) }
    func getValue<Value>(forKey: KeyPath<Model, Value>) -> Value where Value: PersistentModel {
        guard let value = record.toOne(property(forKey)) as? Value else {
            fatalError("SwiftData: \(record.info.name).\(property(forKey).name) has no value")
        }
        return value
    }
    func getValue<Value>(forKey: KeyPath<Model, Value?>) -> Value? where Value: PersistentModel { record.toOne(property(forKey)) as? Value }
    func getValue<Value, OtherModel>(forKey: KeyPath<Model, Value>) -> Value where Value: RelationshipCollection, OtherModel == Value.PersistentElement {
        record.toMany(property(forKey), OtherModel.self)
    }
    func getValue<Value, OtherModel>(forKey: KeyPath<Model, Value>) -> Value where Value: Decodable, Value: RelationshipCollection, OtherModel == Value.PersistentElement {
        record.toMany(property(forKey), OtherModel.self)
    }
    func getTransformableValue<Value>(forKey: KeyPath<Model, Value>) -> Value { record.transformable(property(forKey)) }
    func setValue<Value>(forKey: KeyPath<Model, Value>, to newValue: Value) where Value: Encodable { record.setAttribute(property(forKey), newValue) }
    func setValue<Value>(forKey: KeyPath<Model, Value>, to newValue: Value) where Value: PersistentModel { record.setToOne(property(forKey), newValue) }
    func setValue<Value>(forKey: KeyPath<Model, Value?>, to newValue: Value?) where Value: PersistentModel { record.setToOne(property(forKey), newValue) }
    func setValue<Value, OtherModel>(forKey: KeyPath<Model, Value>, to newValue: Value) where Value: RelationshipCollection, OtherModel == Value.PersistentElement {
        record.setToMany(property(forKey), newValue)
    }
    func setValue<Value, OtherModel>(forKey: KeyPath<Model, Value>, to newValue: Value) where Value: Encodable, Value: RelationshipCollection, OtherModel == Value.PersistentElement {
        record.setToMany(property(forKey), newValue)
    }
    func setTransformableValue<Value>(forKey: KeyPath<Model, Value>, to newValue: Value) { record.setTransformable(property(forKey), newValue) }
}

extension PersistentModel {
    public static func createBackingData<P>() -> some BackingData<P> where P: PersistentModel { DefaultBackingData<P>(for: P.self) }

    @_disfavoredOverload public func getValue<Value>(forKey: KeyPath<Self, Value>) -> Value where Value: Decodable { persistentBackingData.getValue(forKey: forKey) }
    public func getValue<Value>(forKey: KeyPath<Self, Value>) -> Value where Value: PersistentModel { persistentBackingData.getValue(forKey: forKey) }
    public func getValue<Value>(forKey: KeyPath<Self, Value?>) -> Value? where Value: PersistentModel { persistentBackingData.getValue(forKey: forKey) }
    public func getValue<Value, OtherModel>(forKey: KeyPath<Self, Value>) -> Value where Value: RelationshipCollection, OtherModel == Value.PersistentElement {
        persistentBackingData.getValue(forKey: forKey)
    }
    public func getValue<Value, OtherModel>(forKey: KeyPath<Self, Value>) -> Value where Value: Decodable, Value: RelationshipCollection, OtherModel == Value.PersistentElement {
        persistentBackingData.getValue(forKey: forKey)
    }
    public func getTransformableValue<Value>(forKey: KeyPath<Self, Value>) -> Value { persistentBackingData.getTransformableValue(forKey: forKey) }
    @_disfavoredOverload public func setValue<Value>(forKey: KeyPath<Self, Value>, to newValue: Value) where Value: Encodable {
        ownRecord?.model = self
        persistentBackingData.setValue(forKey: forKey, to: newValue)
    }
    public func setValue<Value>(forKey: KeyPath<Self, Value>, to newValue: Value) where Value: PersistentModel {
        ownRecord?.model = self
        persistentBackingData.setValue(forKey: forKey, to: newValue)
    }
    public func setValue<Value>(forKey: KeyPath<Self, Value?>, to newValue: Value?) where Value: PersistentModel {
        ownRecord?.model = self
        persistentBackingData.setValue(forKey: forKey, to: newValue)
    }
    public func setValue<Value, OtherModel>(forKey: KeyPath<Self, Value>, to newValue: Value) where Value: RelationshipCollection, OtherModel == Value.PersistentElement {
        ownRecord?.model = self
        persistentBackingData.setValue(forKey: forKey, to: newValue)
    }
    public func setValue<Value, OtherModel>(forKey: KeyPath<Self, Value>, to newValue: Value) where Value: Encodable, Value: RelationshipCollection, OtherModel == Value.PersistentElement {
        ownRecord?.model = self
        persistentBackingData.setValue(forKey: forKey, to: newValue)
    }
    public func setTransformableValue<Value>(forKey: KeyPath<Self, Value>, to newValue: Value) {
        ownRecord?.model = self
        persistentBackingData.setTransformableValue(forKey: forKey, to: newValue)
    }

    var ownRecord: Record? { (persistentBackingData as? AnyBacking)?.record }

    public var modelContext: ModelContext? { ownRecord?.context }
    public var persistentModelID: PersistentIdentifier {
        persistentBackingData.persistentModelID ?? PersistentIdentifier(Identity(entity: Schema.entityName(for: Self.self)))
    }
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs === rhs || lhs.persistentModelID == rhs.persistentModelID }
    public func hash(into hasher: inout Hasher) { hasher.combine(persistentModelID) }
    public var id: PersistentIdentifier { persistentModelID }
    public var hasChanges: Bool { ownRecord?.object.map { $0.isInserted || $0.hasPersistentChangedValues } ?? false }
    public var isDeleted: Bool { ownRecord.map { $0.deleted || $0.object?.isDeleted == true } ?? false }
}

func record(of model: any PersistentModel) -> Record? {
    func open<M: PersistentModel>(_ model: M) -> Record? {
        let record = model.ownRecord
        record?.model = model
        return record
    }
    return open(model)
}

/// The class of every row. It knows the model object the app has for it, if it has one.
@objc(EncoreModelObject) final class ModelObject: NSManagedObject {
    weak var record: Record?
}

/// The values of one model object: in a dictionary until it is inserted into a context, in a Core Data object from then on.
final class Record {
    let info: EntityInfo
    var identity: Identity
    var values: [String: Any] = [:]
    var object: ModelObject?
    weak var context: ModelContext?
    weak var model: (any PersistentModel)?
    var deleted = false
    private var decoded: [String: (source: AnyObject, value: Any)] = [:]
    private var lists: [String: (generation: Int, value: Any)] = [:]
    private var registrar: ObservationRegistrar?

    init(_ info: EntityInfo) {
        self.info = info
        identity = Identity(entity: info.name)
        identity.record = self
    }
    init(_ object: ModelObject, _ info: EntityInfo, _ context: ModelContext) {
        self.info = info
        self.object = object
        self.context = context
        identity = Identity.of(object.objectID)
        if object.objectID.isTemporaryID { identity.record = self }
        object.record = self
    }

    var identifier: PersistentIdentifier { PersistentIdentifier(identity) }

    // MARK: Attributes

    func attribute<Value>(_ property: Property) -> Value {
        guard let object else {
            if let value = values[property.name] as? Value { return value }
            return property.missing()
        }
        guard !deleted || object.managedObjectContext != nil, let raw = object.value(forKey: property.stored) else { return values[property.name] as? Value ?? property.missing() }
        if case .coded = property.kind, let data = raw as? NSData {
            if let known = decoded[property.name], known.source === data, let value = known.value as? Value { return value }
            guard let value: Value = property.decode(data as Data) else { return property.missing() }
            decoded[property.name] = (data, value)
            return value
        }
        return raw as? Value ?? property.missing()
    }

    func setAttribute<Value>(_ property: Property, _ value: Value) {
        guard let object else { values[property.name] = value; return }
        let raw = property.raw(value)
        let old = object.value(forKey: property.stored) as? NSObject
        if old == nil && raw == nil || raw != nil && old?.isEqual(raw) == true { return }
        object.setValue(raw, forKey: property.stored)
        if case .coded = property.kind, let now = object.value(forKey: property.stored) as? NSData { decoded[property.name] = (now, value) }
        context?.changed(info.name, property.name)
    }

    func transformable<Value>(_ property: Property) -> Value {
        guard let object else { return values[property.name] as? Value ?? property.missing() }
        return object.value(forKey: property.stored) as? Value ?? property.missing()
    }
    func setTransformable<Value>(_ property: Property, _ value: Value) {
        guard let object else { values[property.name] = value; return }
        object.setValue(flattened(value), forKey: property.stored)
        context?.changed(info.name, property.name)
    }

    // MARK: Relationships

    func toOne(_ property: Property) -> (any PersistentModel)? {
        guard let object, let context else { return flattened(values[property.name] as Any) as? any PersistentModel }
        return (object.value(forKey: property.stored) as? ModelObject).flatMap { context.model($0) }
    }

    func toMany<Value, Element: PersistentModel>(_ property: Property, _: Element.Type) -> Value {
        guard let object, let context else { return values[property.name] as? Value ?? property.missing() }
        if let known = lists[property.name], known.generation == context.generation, let value = known.value as? Value { return value }
        let rows = (object.value(forKey: property.stored) as? NSOrderedSet)?.array as? [ModelObject] ?? []
        let models = rows.compactMap { $0.isDeleted ? nil : context.model($0) as? Element }
        guard let value = models as? Value ?? Set(models) as? Value else { return property.missing() }
        lists[property.name] = (context.generation, value)
        return value
    }

    func setToOne(_ property: Property, _ value: (any PersistentModel)?) {
        guard let object, let context else {
            values[property.name] = value.map { $0 as Any }
            adopt(value.map { [$0] } ?? [])
            return
        }
        let old = object.value(forKey: property.stored) as? ModelObject
        let new = value.flatMap { context.row(for: $0) }
        if old === new { return }
        context.announcing([old, new].compactMap { $0 }, property.inverse) {
            object.setValue(new, forKey: property.stored)
        }
        context.changed(info.name, property.name)
    }

    func setToMany(_ property: Property, _ value: Any) {
        let models = (flattened(value) as? any Sequence).map { $0.compactMap { $0 as? any PersistentModel } } ?? []
        guard let object, let context else {
            values[property.name] = value
            adopt(models)
            return
        }
        let old = (object.value(forKey: property.stored) as? NSOrderedSet)?.array as? [ModelObject] ?? []
        let new = models.compactMap { context.row(for: $0) }
        if old == new { return }
        let before = Set(old), after = Set(new)
        let moved = Array(before.symmetricDifference(after))
        // A child that leaves another parent changes that parent's list too.
        var parents: [ModelObject] = []
        if let inverse = property.inverse, inverse.kind.isToOne {
            for row in after.subtracting(before) { if let parent = row.value(forKey: inverse.stored) as? ModelObject, parent !== object { parents.append(parent) } }
        }
        context.announcing(moved, property.inverse, others: parents, property) {
            object.setValue(NSOrderedSet(array: new), forKey: property.stored)
        }
        context.changed(info.name, property.name)
    }

    /// A model that is not in a context yet joins the context of a model it is linked to, as SwiftData does.
    private func adopt(_ models: [any PersistentModel]) {
        guard object == nil, let model, let context = models.lazy.compactMap({ record(of: $0)?.context }).first else { return }
        context.insertAny(model)
    }

    // MARK: Moving between the two places

    /// Takes the row's values along, for a model the app still holds after its row is gone.
    func detach(keepValues: Bool = true) {
        guard let object else { return }
        if keepValues { snapshot() }
        object.record = nil
        self.object = nil
        decoded = [:]
        lists = [:]
    }
    func snapshot() {
        guard let object else { return }
        var copied: [String: Any] = [:]
        for property in info.properties {
            switch property.kind {
            case .toOne, .toMany: continue
            case .transformable: copied[property.name] = object.value(forKey: property.stored)
            default:
                guard object.value(forKey: property.stored) != nil else { continue }
                func read<Value>(_: Value.Type) -> Any { attribute(property) as Value }
                copied[property.name] = _openExistential(property.valueType, do: read)
            }
        }
        values = copied
    }

    // MARK: Observation

    /// The model's own registrar, which the macro keeps private.
    private func observers(_ model: any PersistentModel) -> ObservationRegistrar? {
        if let registrar { return registrar }
        for child in Mirror(reflecting: model).children where child.label == "_$observationRegistrar" { registrar = child.value as? ObservationRegistrar }
        return registrar
    }
    /// Tells views that read `property` that it changes, when that happens elsewhere than in the property's own setter.
    func announce(_ property: Property, will: Bool) {
        guard let model, let registrar = observers(model) else { return }
        func open<M: PersistentModel>(_ model: M) {
            func typed<V>(_: V.Type) {
                guard let path = property.keyPath as? KeyPath<M, V> else { return }
                if will { registrar.willSet(model, keyPath: path) } else { registrar.didSet(model, keyPath: path) }
            }
            _openExistential(property.valueType, do: typed)
        }
        open(model)
    }
    func announceAll() {
        decoded = [:]
        lists = [:]
        for property in info.properties { announce(property, will: true); announce(property, will: false) }
    }
}

// MARK: Values of unknown type

protocol AnyOptional { var flat: Any? { get }; static var missingValue: Any { get }; static var wrapped: Any.Type { get } }
extension Optional: AnyOptional {
    var flat: Any? { map { flattened($0) ?? nil } ?? nil }
    static var missingValue: Any { Optional<Wrapped>.none as Any }
    static var wrapped: Any.Type { Wrapped.self }
}
func flattened(_ value: Any) -> Any? { if let optional = value as? any AnyOptional { return optional.flat }; return value }
