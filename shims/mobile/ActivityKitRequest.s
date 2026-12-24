// Activity<A>.request(attributes:content:pushType:style:) (iOS 18) forwards to
// the iOS 16.2 request(attributes:content:pushType:). The arguments are passed
// identically (x0 attributes, x1 content, x2 push type, x20 Activity<A>
// metatype); the extra style argument in x3 is dropped.
.text
.p2align 2
.globl _$s11ActivityKit0A0C7request10attributes7content8pushType5styleACyxGx_AA0A7ContentVy0I5StateQzGAA04PushG0VSgAA0A5StyleOtKFZ
_$s11ActivityKit0A0C7request10attributes7content8pushType5styleACyxGx_AA0A7ContentVy0I5StateQzGAA04PushG0VSgAA0A5StyleOtKFZ:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x0, x1, [sp, #16]
    stp x2, x8, [sp, #32]
    bl _encore_activity_request     // older16/Later.c
    mov x16, x0
    ldp x2, x8, [sp, #32]
    ldp x0, x1, [sp, #16]
    ldp x29, x30, [sp], #48
    br x16

// static Activity<A>.pushToStartTokenUpdates (iOS 17.2): an empty
// PushTokenUpdates, returned indirectly through x8.
.p2align 2
.globl _$s11ActivityKit0A0C23pushToStartTokenUpdatesAC04PushfG0Vyx_GvgZ
_$s11ActivityKit0A0C23pushToStartTokenUpdatesAC04PushfG0Vyx_GvgZ:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x8, [sp, #16]
    bl _encore_finished_token_publisher_box
    ldr x8, [sp, #16]
    str x0, [x8]
    ldp x29, x30, [sp], #32
    ret
