// Entry points of newer Swift runtimes with a fixed answer.
    .text
// Job(ExecutorJob): both are the same pointer.
    .globl _$ss3JobVyABs08ExecutorA0VncfC
    .p2align 2
_$ss3JobVyABs08ExecutorA0VncfC:
    ret
// SerialExecutor.isSameExclusiveExecutionContext(other:): not known to be, which is the library's own default.
    .globl _$sScfsE31isSameExclusiveExecutionContext5otherSbx_tF
    .p2align 2
_$sScfsE31isSameExclusiveExecutionContext5otherSbx_tF:
    mov w0, #0
    ret
// _diagnoseUnavailableCodeReached()
    .globl _$ss31_diagnoseUnavailableCodeReacheds5NeverOyF
    .p2align 2
_$ss31_diagnoseUnavailableCodeReacheds5NeverOyF:
    brk #1
