// Entry points of the concurrency library that Swift 6 compilers call from an app's code, on iOS 16's library: it knows one kind
// of executor per actor, and no task executors, names or shields.
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#define SWIFT __attribute__((swiftcall, visibility("default"), used))
typedef struct { const void *identity; uintptr_t implementation; } Executor;
extern __attribute__((swiftcall)) Executor swift_task_getMainExecutor(void);
extern __attribute__((swiftcall)) void swift_job_run(void *job, Executor executor);
extern __attribute__((swiftcall)) bool swift_task_isCancelled(void *task);
extern __attribute__((swiftcall)) void swift_taskGroup_initialize(void *group, const void *resultType);
bool encore_is_current_executor(Executor executor) __asm__("_swift_task_isCurrentExecutor") __attribute__((swiftcall));

SWIFT bool swift_task_isCurrentExecutorWithFlags(Executor executor, uintptr_t flags) { return encore_is_current_executor(executor); }
SWIFT bool swift_task_isMainExecutor(Executor executor) { return executor.identity == swift_task_getMainExecutor().identity; }
SWIFT bool swift_task_isOnExecutor(void *executor, const void *type, const void *witness) { return encore_is_current_executor((Executor){executor, (uintptr_t)witness}); }
SWIFT void swift_task_checkIsolated(Executor executor) {}               // the caller goes on, as before Swift 6
SWIFT bool swift_executor_isComplexEquality(Executor executor) { return false; }
SWIFT Executor swift_task_getPreferredTaskExecutor(void) { return (Executor){NULL, 0}; }
SWIFT void *swift_task_pushTaskExecutorPreference(Executor executor) { return NULL; }
SWIFT void swift_task_popTaskExecutorPreference(void *record) {}
SWIFT void swift_job_run_on_serial_and_task_executor(void *job, Executor serial, Executor preferred) { swift_job_run(job, serial); }
SWIFT size_t swift_concurrency_jobPriority(void *job) { return *(uint32_t *)((char *)job + 32) & 0xff; }
SWIFT uint64_t swift_task_getJobTaskId(void *job) { return *(uint32_t *)((char *)job + 36); }
SWIFT void swift_taskGroup_initializeWithOptions(size_t flags, void *group, const void *resultType, void *options) { swift_taskGroup_initialize(group, resultType); }
// iOS 26
SWIFT const char *swift_task_getCurrentTaskName(void) { return NULL; }
SWIFT const char *swift_task_getTaskName(void *task) { return NULL; }
SWIFT void *swift_task_addPriorityEscalationHandler(void *handler, void *context) { return NULL; }
SWIFT void swift_task_removePriorityEscalationHandler(void *record) {}
SWIFT bool swift_task_cancellationShieldPush(void) { return false; }
SWIFT void swift_task_cancellationShieldPop(void) {}
SWIFT bool swift_task_hasActiveCancellationShield(void *task) { return false; }
SWIFT bool swift_task_isCancelledWithFlags(void *task, uint64_t flags) { return swift_task_isCancelled(task); }
