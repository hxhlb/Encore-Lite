// swift_task_startOnMainActorImpl (Task.cpp, swift-6.4.2) on iOS 16's libswift_Concurrency.
//
// swift_job_run leaves the thread without a current task, so a caller that is itself inside a task needs its own put
// back. iOS 16 does not export _swift_task_clearCurrent / _swift_task_setCurrent. The current task is in Swift's
// reserved thread slot 103; that is only relied on when the slot holds what swift_task_getCurrent() returns.
// Otherwise the task is enqueued: it then starts on the main queue's next turn instead of right away.
#include <stdbool.h>
#include <stdint.h>

typedef struct { void *identity; uintptr_t implementation; } ExecutorRef;

extern __attribute__((swiftcall)) void swift_job_run(void *job, ExecutorRef executor);
extern __attribute__((swiftcall)) void swift_task_enqueue(void *job, ExecutorRef executor);
extern __attribute__((swiftcall)) ExecutorRef swift_task_getMainExecutor(void);
extern __attribute__((swiftcall)) bool swift_task_isCurrentExecutor(ExecutorRef executor);
extern __attribute__((swiftcall)) void *swift_task_getCurrent(void);
extern void *swift_retain(void *object);

enum { kCurrentTaskSlot = 103 };

static void *volatile *threadSlots(void) {
    uintptr_t base;
    __asm__("mrs %0, TPIDRRO_EL0" : "=r"(base));
    return (void *volatile *)(base & ~(uintptr_t)7);
}

__attribute__((swiftcall, visibility("hidden")))
void encore_task_start_on_main_actor(void *task) {
    ExecutorRef executor = swift_task_getMainExecutor();
    void *caller = swift_task_getCurrent();
    void *volatile *slot = threadSlots() + kCurrentTaskSlot;
    swift_retain(task);     // for the run, as when a task is enqueued
    if (!swift_task_isCurrentExecutor(executor) || (caller && *slot != caller)) {
        swift_task_enqueue(task, executor);
        return;
    }
    if (caller) *slot = 0;
    swift_job_run(task, executor);
    if (caller) *slot = caller;
}

// There are no task executors on iOS 16: run the job as the global executor would (as proto/runtime.c does).
__attribute__((swiftcall, weak, visibility("default")))
void swift_job_run_on_task_executor(void *job, ExecutorRef executor) {
    (void)executor;
    swift_job_run(job, (ExecutorRef){0, 0});
}
