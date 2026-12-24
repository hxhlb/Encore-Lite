// Dispatch thunk for AsyncIteratorProtocol.next(isolation:), a requirement
// iOS 16's witness tables never contain. Forward every call to the default
// implementation in AsyncIteratorNext.swift, which calls the iterator's own
// next() witness.
//
// Witness convention: x0 result, x1-x2 isolation, x3 typed-error buffer,
//                     x4 Self, x5 witness table, x20 self, x22 async context.
// Generic convention: x0 result, x1-x2 isolation, x3 Self, x4 witness table,
//                     x5 typed-error buffer.
// The tail call reuses the caller-allocated context, so the async function
// pointer's context size is copied from the default implementation at load
// (AsyncIteratorThunkSize.c).
.text
.p2align 2
.globl _$sScI4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKFTj
_$sScI4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKFTj:
    mov x16, x3
    mov x3, x4
    mov x4, x5
    mov x5, x16
    b _$sScIsE4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKF

.data
.p2align 2
.globl _$sScI4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKFTjTu
_$sScI4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKFTjTu:
    .long _$sScI4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKFTj - .
    .long 256  // generous fallback; replaced by the exact size at load

// ---- Generic async stub for missing iOS 17/18 async APIs ----------------------
// A missing async symbol that the rewriter leaves NULL is always fatal: the caller
// reads the async function pointer's context size (offset 4) and branches to the
// function before any feature guard runs. rewrite_app.py redirects every missing
// async function pointer (...Tu) to _encore_async_fp_stub and the async function it
// names to _encore_async_stub, so the call returns nil/zero instead of crashing.
//
// On entry x22 is the context the caller allocated for us (its size comes from the
// FP below). The caller's continuation deallocs that context and restores x22 (see
// the resume path), so we only set a zero result and tail-call ResumeParent.
.text
.p2align 2
.globl _encore_async_stub
_encore_async_stub:
    // x22 = our context (its size is the FP's below). Zero every slot past the frame header
    // ([0]=Parent, [8]=ResumeParent) so the continuation reads a nil result and, for a throwing
    // async, no error (the error sits at a function-specific offset inside this context).
    add x9, x22, #16
    mov x10, #(1024 - 16)
0:  str xzr, [x9], #8
    subs x10, x10, #8
    b.ne 0b
    mov x0, #0             // nil / zero result for callees that return it in registers
    mov x1, #0
    mov x20, #0            // some async callees deliver the direct result in x20 (callee-saved); nil it too
    ldr x16, [x22, #8]    // context->ResumeParent
    br x16                 // tail-call it with x22 unchanged

.data
.p2align 2
.globl _encore_async_fp_stub
_encore_async_fp_stub:
    .long _encore_async_stub - .
    .long 1024            // context size: large enough to cover a callee's result/error slots
