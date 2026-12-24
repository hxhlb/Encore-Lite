// Task.startOnMainActor(priority:_:), which iOS 16's libswift_Concurrency (5.8) lacks, for both kinds of Failure.
//
// Port of Task+immediate.swift.gyb (swift-6.4.2): create the task without enqueueing it, then run it on the spot up to
// its first suspension (StartOnMainActor.c). Answering this call with zero, as MissingFunctions.c does for functions
// nobody implements, loses the work: Claude's sign-in never submitted the code that was typed.
import _Concurrency
import Builtin

@_silgen_name("encore_task_start_on_main_actor")
private func _start(_ task: Builtin.NativeObject)

// taskCreateFlags(priority:isChildTask: false, copyTaskLocals: true, inheritContext: true, enqueueJob: false, ...)
private func _flags(_ priority: TaskPriority?) -> Int {
  Int(priority?.rawValue ?? 0) | 1 << 10 | 1 << 11
}

extension Task where Failure == Never {
  @_silgen_name("$sScTss5NeverORs_rlE16startOnMainActor8priority_ScTyxABGScPSg_xyYaYbScMYccntFZ")
  @MainActor @discardableResult
  public static func _encoreStartOnMainActor(
    priority: TaskPriority?, _ operation: __owned @Sendable @escaping @MainActor () async -> Success
  ) -> Task<Success, Never> {
    let (task, _) = Builtin.createAsyncTask(_flags(priority), operation)
    _start(task)
    return unsafeBitCast(task, to: Task<Success, Never>.self)
  }
}

extension Task where Failure == any Error {
  @_silgen_name("$sScTss5Error_pRs_rlE16startOnMainActor8priority_ScTyxsAA_pGScPSg_xyYaYbKScMYccntFZ")
  @MainActor @discardableResult
  public static func _encoreStartOnMainActor(
    priority: TaskPriority?, _ operation: __owned @Sendable @escaping @MainActor () async throws -> Success
  ) -> Task<Success, any Error> {
    let (task, _) = Builtin.createAsyncTask(_flags(priority), operation)
    _start(task)
    return unsafeBitCast(task, to: Task<Success, any Error>.self)
  }
}
