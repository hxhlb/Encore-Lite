// TaskExecutor (Swift 6.0). iOS 16 always runs a task's own work on the global concurrent executor, so a preference is
// accepted and has no effect; types that conform to the protocol work as values. The compiler writes this protocol's
// name differently outside a module called _Concurrency: build_missing.py aliases it to $sSch....
import Builtin
import _Concurrency

public protocol TaskExecutor: Executor {
  @_nonoverride func enqueue(_ job: UnownedJob)
  @_nonoverride func enqueue(_ job: consuming Job)
  @_nonoverride func enqueue(_ job: consuming ExecutorJob)
  func asUnownedTaskExecutor() -> UnownedTaskExecutor
}

extension EncoreTaskExecutors::TaskExecutor {
  public func asUnownedTaskExecutor() -> UnownedTaskExecutor {
    let existential: any Executor = self      // class-bound: (instance, witness table)
    return unsafeBitCast(existential, to: UnownedTaskExecutor.self)
  }
}

@_silgen_name("swift_task_enqueueGlobal")
private func _enqueueGlobal(_ job: UnownedJob)

final class EncoreGlobalExecutor: EncoreTaskExecutors::TaskExecutor {
  func enqueue(_ job: UnownedJob) { _enqueueGlobal(job) }
  func enqueue(_ job: consuming Job) { _enqueueGlobal(UnownedJob(job)) }
  func enqueue(_ job: consuming ExecutorJob) { _enqueueGlobal(UnownedJob(job)) }
}
private let shared = EncoreGlobalExecutor()

@_silgen_name("$ss24globalConcurrentExecutorSch_pvg")
public func _encoreGlobalConcurrentExecutor() -> any EncoreTaskExecutors::TaskExecutor { shared }

@_unsafeInheritExecutor
@_silgen_name("$ss26withTaskExecutorPreference_9isolation9operationxSch_pSg_ScA_pSgYixyYaq_YKXEtYaq_YKs5ErrorR_r0_lF")
public func _encoreWithPreference<T, Failure: Error>(
  _ executor: (any EncoreTaskExecutors::TaskExecutor)?, isolation: isolated (any Actor)?,
  operation: () async throws(Failure) -> T
) async throws(Failure) -> T { try await operation() }
