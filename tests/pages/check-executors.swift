import Foundation
import SwiftUI
import Dispatch
final class QueueExecutor: SerialExecutor {
    let queue = DispatchQueue(label: "zz.exec"); nonisolated(unsafe) var jobs = 0
    func enqueue(_ job: consuming ExecutorJob) { let j = UnownedJob(job); jobs += 1; let e = asUnownedSerialExecutor(); queue.async { j.runSynchronously(on: e) } }
    func asUnownedSerialExecutor() -> UnownedSerialExecutor { UnownedSerialExecutor(ordinary: self) }
    func checkIsolated() { dispatchPrecondition(condition: .onQueue(queue)) }
}
final class OldExecutor: SerialExecutor {
    let queue = DispatchQueue(label: "zz.old")
    func enqueue(_ job: UnownedJob) { let e = asUnownedSerialExecutor(); queue.async { job.runSynchronously(on: e) } }
    func asUnownedSerialExecutor() -> UnownedSerialExecutor { UnownedSerialExecutor(ordinary: self) }
}
actor Worker { let e = QueueExecutor(); nonisolated var unownedExecutor: UnownedSerialExecutor { e.asUnownedSerialExecutor() }; var n = 0; func add(_ k: Int) -> Int { n += k; dispatchPrecondition(condition: .onQueue(e.queue)); return n }
    nonisolated func sync() -> Int { assumeIsolated { $0.n } } }
actor QWorker { let q = DispatchSerialQueue(label: "zz.dsq"); nonisolated var unownedExecutor: UnownedSerialExecutor { q.asUnownedSerialExecutor() }; var n = 1; func bump() -> Int { n += 1; dispatchPrecondition(condition: .onQueue(q)); return n }; nonisolated func peek() -> Int { assumeIsolated { $0.n } } }
final class PoolExecutor: TaskExecutor { let q = DispatchQueue(label: "zz.pool"); nonisolated(unsafe) var jobs = 0; func enqueue(_ job: consuming ExecutorJob) { let j = UnownedJob(job); jobs += 1; q.async { j.runSynchronously(on: self.asUnownedTaskExecutor()) } } }
struct Count: AsyncSequence, AsyncIteratorProtocol { var n = 0; mutating func next(isolation: isolated (any Actor)?) async throws(Never) -> Int? { n += 1; return n > 4 ? nil : n }; func makeAsyncIterator() -> Count { self } }
struct Bytes: ContiguousBytes { func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R { try [1, 2, 3 as UInt8].withUnsafeBytes(body) } }
@MainActor func more() async {
    let w = Worker(); _ = await w.add(2); let r = await w.add(3); ck("custom executor", r == 5 && w.e.jobs >= 1, "\(r) \(w.e.jobs)")
    let s = w.e.queue.sync { w.sync() }; ck("assumeIsolated on its queue", s == 5, "\(s)")
    let q = QWorker(); let b = await q.bump(); ck("DispatchSerialQueue executor", b == 2); ck("assumeIsolated on DispatchSerialQueue", q.q.sync { q.peek() } == 2)
    let p = PoolExecutor(); let t = await Task(executorPreference: p) { 7 }.value; ck("task executor", t == 7 && p.jobs >= 1, "\(p.jobs)")
    let h = await withTaskExecutorPreference(p) { 8 }; ck("withTaskExecutorPreference", h == 8)
    ck("Data from ContiguousBytes", Bytes().withUnsafeBytes { Data($0) }.count == 3)
    ck("resolve of a system style", Color.red.resolve(in: EnvironmentValues()).red > 0.9)
}
