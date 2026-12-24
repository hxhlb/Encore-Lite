// Swift's retain and release that take the object in another register than x0 (iOS 16.4). New compilers call them for nearly
// every object, so no app built with one starts on iOS 16.0 to 16.3 without them. Ordinary calls otherwise: see
// swift/Runtime/CustomRRABI.h. On iOS 16.4 and later the system's own are used.
.text
.macro entry function, register
.p2align 2
.globl _\function\()_x\register
_\function\()_x\register\():
    mov x0, x\register
    b _\function
.endm
.irp function, swift_retain, swift_release, swift_bridgeObjectRetain, swift_bridgeObjectRelease
.irp register, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28
    entry \function, \register
.endr
.endr
