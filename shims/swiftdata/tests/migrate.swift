import Foundation
import Observation
@testable import SwiftData

// One store through four versions of an app: a property added, one renamed, one gone, and a stage of the app's own.
enum V1 {
@Model final class Item {
    var name: String
    var count: Int
    init(name: String, count: Int) { self.name = name; self.count = count }
}
}
enum V2 {
@Model final class Item {
    @Attribute(originalName: "name") var title: String
    var count: Int
    var note: String = "none"
    var extra: Double?
    init(title: String, count: Int) { self.title = title; self.count = count; self.extra = nil }
}
}
enum V3 {
@Model final class Item {
    @Attribute(.unique) var title: String
    var total: Int
    var kind: Kind
    init(title: String, total: Int) { self.title = title; self.total = total; self.kind = .plain }
}
}
enum Kind: String, Codable { case plain, big }
enum S1: VersionedSchema { static var models: [any PersistentModel.Type] { [V1.Item.self] }; static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) } }
enum S2: VersionedSchema { static var models: [any PersistentModel.Type] { [V2.Item.self] }; static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) } }
enum S3: VersionedSchema { static var models: [any PersistentModel.Type] { [V3.Item.self] }; static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) } }
nonisolated(unsafe) var remembered: [String: Int] = [:]
enum Plan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [S1.self, S2.self, S3.self] }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: S1.self, toVersion: S2.self),
         .custom(fromVersion: S2.self, toVersion: S3.self, willMigrate: { context in
             var seen: Set<String> = []
             for item in try context.fetch(FetchDescriptor<V2.Item>(sortBy: [SortDescriptor(\.count)])) {
                 if !seen.insert(item.title).inserted { context.delete(item); continue }
                 remembered[item.title] = item.count
             }
             try context.save()
         }, didMigrate: { context in
             for item in try context.fetch(FetchDescriptor<V3.Item>()) { item.total = remembered[item.title] ?? -1; item.kind = item.total > 5 ? .big : .plain }
             try context.save()
         })]
    }
}

var failures = 0
func check(_ ok: Bool, _ what: String) { if !ok { failures += 1; print("FAILED: \(what)") } }

@main struct Tests {
    static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("sm-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        for plan in [false, true] {
            let url = folder.appendingPathComponent("m\(plan).store")
            do {
                let context = ModelContext(try ModelContainer(for: V1.Item.self, configurations: ModelConfiguration(url: url)))
                for (name, count) in [("a", 1), ("b", 9), ("b", 4)] { context.insert(V1.Item(name: name, count: count)) }
                try context.save()
            }
            if !plan {
                let context = ModelContext(try ModelContainer(for: V2.Item.self, configurations: ModelConfiguration(url: url)))
                let items = try context.fetch(FetchDescriptor<V2.Item>(sortBy: [SortDescriptor(\.count)]))
                check(items.map(\.title) == ["a", "b", "b"] && items.map(\.count) == [1, 4, 9], "renamed: \(items.map(\.title))")
                check(items.allSatisfy { $0.note == "none" && $0.extra == nil }, "added with its default")
                items[0].note = "x"; try context.save()
                let again = ModelContext(try ModelContainer(for: V2.Item.self, configurations: ModelConfiguration(url: url)))
                check(try again.fetchCount(FetchDescriptor<V2.Item>()) == 3, "opens again")
                // Back to an older version of the class: the property is simply gone.
                let back = ModelContext(try ModelContainer(for: V1.Item.self, configurations: ModelConfiguration(url: url)))
                check(try back.fetchCount(FetchDescriptor<V1.Item>()) == 3, "older class")
            } else {
                let context = ModelContext(try ModelContainer(for: V3.Item.self, migrationPlan: Plan.self, configurations: ModelConfiguration(url: url)))
                let items = try context.fetch(FetchDescriptor<V3.Item>(sortBy: [SortDescriptor(\.title)]))
                check(items.map(\.title) == ["a", "b"] && items.map(\.total) == [1, 4] && items.map(\.kind) == [.plain, .plain], "the app's own stage: \(items.map(\.title)) \(items.map(\.total))")
            }
        }
        // Two stores in one container.
        let one = ModelConfiguration("one", schema: Schema([V1.Item.self]), url: folder.appendingPathComponent("one.store"))
        let memory = ModelConfiguration("two", schema: Schema([Other.self]), isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: V1.Item.self, Other.self, configurations: one, memory)
        let context = ModelContext(container)
        context.insert(V1.Item(name: "x", count: 1)); context.insert(Other(value: 5)); try context.save()
        check(try context.fetchCount(FetchDescriptor<Other>()) == 1 && context.fetchCount(FetchDescriptor<V1.Item>()) == 1, "two stores")
        let alone = ModelContext(try ModelContainer(for: V1.Item.self, configurations: ModelConfiguration(url: folder.appendingPathComponent("one.store"))))
        check(try alone.fetchCount(FetchDescriptor<V1.Item>()) == 1, "each class in its own")
        check((try? ModelContext(container).fetch(FetchDescriptor<V3.Item>()))?.isEmpty != false, "a class of another version")
        print(failures == 0 ? "migration checks passed" : "\(failures) migration checks FAILED")
        exit(failures == 0 ? 0 : 1)
    }
}
@Model final class Other {
    var value: Int
    init(value: Int) { self.value = value }
}
