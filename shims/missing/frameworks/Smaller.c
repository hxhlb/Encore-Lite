// The C++ runtime of iOS 18 lets std::make_exception_ptr build an exception without throwing it, and newer compilers call that.
// The header is libc++abi's own, which has not changed since iOS 16 (cxa_exception.h).
#include <stdint.h>
#include <stdlib.h>
#include <unwind.h>

typedef struct {
    void *reserve;
    size_t referenceCount;
    void *exceptionType;
    void (*exceptionDestructor)(void *);
    void (*unexpectedHandler)(void);
    void (*terminateHandler)(void);
    void *nextException;
    int handlerCount, handlerSwitchValue;
    const unsigned char *actionRecord, *languageSpecificData;
    void *catchTemp, *adjustedPtr;
    struct _Unwind_Exception unwindHeader;
} Header;

extern void __cxa_free_exception(void *object);
extern void __cxa_decrement_exception_refcount(void *object);
extern void __cxa_increment_exception_refcount(void *object);
extern void (*get_terminate(void))(void) __asm__("__ZSt13get_terminatev");
extern void (*get_unexpected(void))(void) __asm__("__ZSt14get_unexpectedv");

static void cleanup(_Unwind_Reason_Code reason, struct _Unwind_Exception *exception) {
    Header *header = (Header *)(exception + 1) - 1;
    if (reason == _URC_FOREIGN_EXCEPTION_CAUGHT || reason == _URC_NO_REASON) __cxa_decrement_exception_refcount(header + 1);
    else abort();
}
__attribute__((visibility("default"))) void *__cxa_init_primary_exception(void *object, void *type, void (*destructor)(void *)) {
    Header *header = (Header *)object - 1;
    header->referenceCount = 0;
    header->unexpectedHandler = get_unexpected();
    header->terminateHandler = get_terminate();
    header->exceptionType = type;
    header->exceptionDestructor = destructor;
    header->unwindHeader.exception_class = 0x434C4E47432B2B00;     // "CLNGC++\0"
    header->unwindHeader.exception_cleanup = cleanup;
    return header;
}
// std::exception_ptr std::exception_ptr::__from_native_exception_pointer(void *): the result is one pointer, returned in memory.
__asm__(".text\n.globl __ZNSt13exception_ptr31__from_native_exception_pointerEPv\n.p2align 2\n"
        "__ZNSt13exception_ptr31__from_native_exception_pointerEPv:\n str x0, [x8]\n b ___cxa_increment_exception_refcount\n");
