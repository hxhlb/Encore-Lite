import Combine
import Foundation
@_exported import Observation
import SwiftUI
@_exported @testable import SwiftData

// The SwiftUI half of SwiftData (the _SwiftData_SwiftUI module): @Query, the container modifiers and \.modelContext.

@MainActor public struct Query<Element, Result>: DynamicProperty where Element: PersistentModel {
    @Environment(\.modelContext) private var context
    @StateObject private var box = QueryBox<Element>()
    private let request: Request

    /// One per `init`, so that a view that asks for something else is told from one that is merely drawn again.
    final class Request {
        let descriptor: FetchDescriptor<Element>
        let transaction: Transaction?
        init(_ descriptor: FetchDescriptor<Element>, _ transaction: Transaction?) { self.descriptor = descriptor; self.transaction = transaction }
    }

    public var modelContext: ModelContext { context }
    public var fetchError: (any Error)? { box.error }
    public var wrappedValue: Result {
        if !box.isRunning { box.run(request, context) }     // read outside of a view's body
        return box.results as! Result
    }
    nonisolated public func update() { MainActor.assumeIsolated { box.run(request, context) } }

    public init<Value>(filter: Predicate<Element>? = nil, sort keyPath: KeyPath<Element, Value>, order: SortOrder = .forward, animation: Animation) where Result == [Element], Value: Comparable {
        self.init(FetchDescriptor(predicate: filter, sortBy: [SortDescriptor(keyPath, order: order)]), animation: animation)
    }
    public init<Value>(filter: Predicate<Element>? = nil, sort keyPath: KeyPath<Element, Value?>, order: SortOrder = .forward, animation: Animation) where Result == [Element], Value: Comparable {
        self.init(FetchDescriptor(predicate: filter, sortBy: [SortDescriptor(keyPath, order: order)]), animation: animation)
    }
    public init<Value>(filter: Predicate<Element>? = nil, sort keyPath: KeyPath<Element, Value>, order: SortOrder = .forward, transaction: Transaction? = nil) where Result == [Element], Value: Comparable {
        self.init(FetchDescriptor(predicate: filter, sortBy: [SortDescriptor(keyPath, order: order)]), transaction: transaction)
    }
    public init<Value>(filter: Predicate<Element>? = nil, sort keyPath: KeyPath<Element, Value?>, order: SortOrder = .forward, transaction: Transaction? = nil) where Result == [Element], Value: Comparable {
        self.init(FetchDescriptor(predicate: filter, sortBy: [SortDescriptor(keyPath, order: order)]), transaction: transaction)
    }
    public init(filter: Predicate<Element>? = nil, sort descriptors: [SortDescriptor<Element>] = [], animation: Animation) where Result == [Element] {
        self.init(FetchDescriptor(predicate: filter, sortBy: descriptors), animation: animation)
    }
    public init(filter: Predicate<Element>? = nil, sort descriptors: [SortDescriptor<Element>] = [], transaction: Transaction? = nil) where Result == [Element] {
        self.init(FetchDescriptor(predicate: filter, sortBy: descriptors), transaction: transaction)
    }
    public init(_ descriptor: FetchDescriptor<Element>, transaction: Transaction? = nil) where Result == [Element] { request = Request(descriptor, transaction) }
    public init(_ descriptor: FetchDescriptor<Element>, animation: Animation) where Result == [Element] { request = Request(descriptor, Transaction(animation: animation)) }
}
extension Query: Sendable {}

@MainActor final class QueryBox<Element: PersistentModel>: ObservableObject {
    private(set) var results: [Element] = []
    private(set) var error: (any Error)?
    private(set) var isRunning = false
    private var request: Query<Element, [Element]>.Request?
    private var given: AnyObject?
    private var context: ModelContext?
    private var watch: ModelContext.Watch?
    private var stale = true
    private var descriptor = FetchDescriptor<Element>()
    private var transaction: Transaction?
    /// The properties that decide what is shown; nil when that cannot be told.
    private var depends: Set<String>? = []

    func run<R>(_ request: Query<Element, R>.Request, _ context: ModelContext) {
        if self.context !== context {
            if let watch { self.context?.unwatch(watch) }
            self.context = context
            watch = context.watch { [weak self] entity, property in
                if Thread.isMainThread { MainActor.assumeIsolated { self?.changed(entity, property) } } else {
                    DispatchQueue.main.async { self?.changed(nil, nil) }
                }
            }
            stale = true
        }
        if given !== request {
            given = request
            descriptor = request.descriptor
            transaction = request.transaction
            let names = descriptor.sortBy.map { $0.keyPath.flatMap { EntityInfo.of(Element.self).find($0) }?.name }
            depends = descriptor.predicate != nil || names.contains { $0 == nil } ? nil : Set(names.compactMap { $0 })
            stale = true
        }
        guard stale else { return }
        stale = false
        isRunning = true
        do {
            results = try context.fetch(descriptor)
            error = nil
        } catch {
            NSLog("SwiftData: @Query for %@ failed: %@", "\(Element.self)", "\(error)")
            self.error = error
            results = []
        }
    }

    private func changed(_ entity: String?, _ property: String?) {
        guard !stale else { return }
        if let entity {
            let own = entity == Schema.entityName(for: Element.self)
            if !own, depends != nil { return }
            if let property, let depends, !depends.contains(property) { return }
        }
        // Sent from within the change, so that it takes part in the withAnimation around it.
        stale = true
        if let transaction { withTransaction(transaction) { objectWillChange.send() } } else { objectWillChange.send() }
    }
}

// MARK: The environment

private struct ContextKey: EnvironmentKey {
    /// For views outside of any container: empty, as with SwiftData.
    static let defaultValue: ModelContext = {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return ModelContext(try! ModelContainer(for: Schema(), configurations: configuration))
    }()
}
extension EnvironmentValues {
    public var modelContext: ModelContext { get { self[ContextKey.self] } set { self[ContextKey.self] = newValue } }
}

/// The containers that modifiers have made: a body that runs again, and another window, use the same one.
@MainActor private enum Containers {
    static var made: [String: Result<ModelContainer, any Error>] = [:]
    static func get(_ types: [any PersistentModel.Type], _ memory: Bool, _ autosave: Bool, _ undo: Bool, _ setup: (Result<ModelContainer, any Error>) -> Void) -> ModelContext? {
        let key = types.map { "\(ObjectIdentifier($0))" }.joined(separator: ",") + "\(memory)"
        let known = made[key]
        let result = known ?? Result { try ModelContainer(for: Schema(types), configurations: [ModelConfiguration(isStoredInMemoryOnly: memory)]) }
        made[key] = result
        guard case .success(let container) = result else {
            if known == nil { setup(result) }
            return nil
        }
        if known == nil {
            container.mainContext.autosaveEnabled = autosave
            if undo { container.mainContext.undoManager = UndoManager() }
            setup(result)
        }
        return container.mainContext
    }
}
private struct MakeContainer: ViewModifier {
    let types: [any PersistentModel.Type], memory: Bool, autosave: Bool, undo: Bool
    let setup: (Result<ModelContainer, any Error>) -> Void
    @Environment(\.undoManager) private var undoManager
    func body(content: Content) -> some View {
        let context = Containers.get(types, memory, autosave, undo, setup)
        if undo, let undoManager { context?.undoManager = undoManager }
        return content.transformEnvironment(\.modelContext) { if let context { $0 = context } }
    }
}

extension View {
    @MainActor public func modelContext(_ modelContext: ModelContext) -> some View { environment(\.modelContext, modelContext) }
    @MainActor public func modelContainer(_ container: ModelContainer) -> some View { environment(\.modelContext, container.mainContext) }
    @MainActor public func modelContainer(for modelType: any PersistentModel.Type, inMemory: Bool = false, isAutosaveEnabled: Bool = true, isUndoEnabled: Bool = false,
                                          onSetup: @escaping (Result<ModelContainer, any Error>) -> Void = { _ in }) -> some View {
        modifier(MakeContainer(types: [modelType], memory: inMemory, autosave: isAutosaveEnabled, undo: isUndoEnabled, setup: onSetup))
    }
    @MainActor public func modelContainer(for modelTypes: [any PersistentModel.Type], inMemory: Bool = false, isAutosaveEnabled: Bool = true, isUndoEnabled: Bool = false,
                                          onSetup: @escaping (Result<ModelContainer, any Error>) -> Void = { _ in }) -> some View {
        modifier(MakeContainer(types: modelTypes, memory: inMemory, autosave: isAutosaveEnabled, undo: isUndoEnabled, setup: onSetup))
    }
}
extension Scene {
    // `Scene.environment(_:_:)` is newer than iOS 16; what it makes is not.
    private func giving(_ context: ModelContext?) -> some Scene {
        ModifiedContent(content: self, modifier: _EnvironmentKeyWritingModifier(keyPath: \.modelContext, value: context ?? ContextKey.defaultValue))
    }
    @MainActor public func modelContext(_ modelContext: ModelContext) -> some Scene { giving(modelContext) }
    @MainActor public func modelContainer(_ container: ModelContainer) -> some Scene { giving(container.mainContext) }
    @MainActor public func modelContainer(for modelType: any PersistentModel.Type, inMemory: Bool = false, isAutosaveEnabled: Bool = true, isUndoEnabled: Bool = false,
                                          onSetup: @escaping (Result<ModelContainer, any Error>) -> Void = { _ in }) -> some Scene {
        giving(Containers.get([modelType], inMemory, isAutosaveEnabled, isUndoEnabled, onSetup))
    }
    @MainActor public func modelContainer(for modelTypes: [any PersistentModel.Type], inMemory: Bool = false, isAutosaveEnabled: Bool = true, isUndoEnabled: Bool = false,
                                          onSetup: @escaping (Result<ModelContainer, any Error>) -> Void = { _ in }) -> some Scene {
        giving(Containers.get(modelTypes, inMemory, isAutosaveEnabled, isUndoEnabled, onSetup))
    }
}

extension ModelContext { public var debugDescription: String { "ModelContext(\(container.configurations))" } }

// MARK: Remembered identifiers

/// AppStorage and SceneStorage keep strings.
extension PersistentIdentifier: RawRepresentable {
    public init?(rawValue: String) {
        guard let id = try? JSONDecoder().decode(PersistentIdentifier.self, from: Data(rawValue.utf8)) else { return nil }
        self = id
    }
    public var rawValue: String { (try? JSONEncoder().encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? "" }
}
private func appStorage<V: RawRepresentable>(_ value: V, _ key: String, _ store: UserDefaults?) -> AppStorage<V> where V.RawValue == String { AppStorage(wrappedValue: value, key, store: store) }
private func appStorage<V: RawRepresentable>(_ key: String, _ store: UserDefaults?) -> AppStorage<V?> where V.RawValue == String { AppStorage(key, store: store) }
private func sceneStorage<V: RawRepresentable>(_ value: V, _ key: String) -> SceneStorage<V> where V.RawValue == String { SceneStorage(wrappedValue: value, key) }
private func sceneStorage<V: RawRepresentable>(_ key: String) -> SceneStorage<V?> where V.RawValue == String { SceneStorage(key) }
extension AppStorage {
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == PersistentIdentifier { self = appStorage(wrappedValue, key, store) }
    public init(_ key: String, store: UserDefaults? = nil) where Value == PersistentIdentifier? { self = appStorage(key, store) }
}
extension SceneStorage {
    public init(wrappedValue: Value, _ key: String) where Value == PersistentIdentifier { self = sceneStorage(wrappedValue, key) }
    public init(_ key: String) where Value == PersistentIdentifier? { self = sceneStorage(key) }
}
