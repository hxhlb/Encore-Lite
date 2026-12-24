// An app's own ShapeStyle with iOS 17's resolve(in:), for shims/subviews/CustomStyle.swift.
//
// iOS 16's protocol does not have that requirement, so the runtime leaves the app's function out of the witness table. It is
// still in the conformance the table was made from: among the witnesses whose requirement iOS 16 lacks (NULL here), a name of
// a type is Resolved and a function is resolve(in:).
#include <dlfcn.h>
#include <os/lock.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

typedef struct { const void *resolve, *resolved, *table; } custom_style;

extern const void *swift_getTypeByMangledNameInContext(const char *name, size_t length, const void *context, const void *const *arguments);
extern const void *const *swift_conformsToProtocol(const void *type, const void *protocol);
extern const char shapeStyle[] __asm__("_$s7SwiftUI10ShapeStyleMp");
extern const char never[] __asm__("_$ss5NeverON");

// Names hold references of 4 or 8 bytes, which may contain zeros.
static size_t length_of(const char *name) {
    const char *at = name;
    while (*at) at += *at >= 1 && *at <= 0x17 ? 5 : *at >= 0x18 && *at <= 0x1f ? 9 : 1;
    return (size_t)(at - name);
}

static custom_style find(const uintptr_t *type, const void *const *table) {
    custom_style out = {0};
    const int32_t *conformance = table[0];
    if (!conformance) return out;
    const uint32_t flags = (uint32_t)conformance[3];
    if (!(flags & 1u << 16)) return out;                               // has witnesses to look for
    const int32_t *at = conformance + 4;
    if (flags & 1u << 6) at += 1;                                       // the module that declares it
    at += (flags >> 8 & 0xff) * 3 + (flags >> 24) * 2;                  // conditions
    const uint32_t count = (uint32_t)*at++;
    const char *name = NULL;
    for (uint32_t i = 0; i < count && i < 64; i++, at += 2) {
        if (!(at[0] & 1) || *(const void *const *)((const char *)at + (at[0] & ~1))) continue;
        const uintptr_t witness = (uintptr_t)(at + 1) + (uintptr_t)(intptr_t)at[1];
        if (!(witness & 1)) out.resolve = (const void *)witness;
        else if (*(const uint8_t *)(witness & ~(uintptr_t)1) != 0xff) name = (const char *)(witness & ~(uintptr_t)1);
    }
    if (!out.resolve || !name) return (custom_style){0};
    const bool value = type[0] == 0x200 || type[0] == 0x201;            // a struct or an enum: its description and then its arguments
    const void *context = value ? (const void *)type[1] : NULL;
    const bool generic = context && *(const uint32_t *)context & 0x80;
    out.resolved = swift_getTypeByMangledNameInContext(name, length_of(name), context, generic ? (const void *const *)(type + 2) : NULL);
    if (!out.resolved || out.resolved == (const void *)never) return (custom_style){0};
    out.table = table;
    return out;
}

// Swift calls this as customStyle<S: ShapeStyle>(_: S.Type, _: UnsafeMutableRawPointer) -> Bool.
__attribute__((visibility("hidden"), used))
bool encoreCustomStyle(const void *metatype, custom_style *out, const void *type, const void *const *table) {
    (void)metatype;
    static os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
    static struct { const void *table; custom_style style; } known[512];
    const size_t slot = ((uintptr_t)table >> 4) % 512;
    os_unfair_lock_lock(&lock);
    const bool hit = known[slot].table == table;
    if (hit) *out = known[slot].style;
    os_unfair_lock_unlock(&lock);
    if (hit) return out->resolve != NULL;
    *out = find(type, table);
    os_unfair_lock_lock(&lock);
    known[slot].table = table; known[slot].style = *out;
    os_unfair_lock_unlock(&lock);
    return out->resolve != NULL;
}

// Swift's convention for the function: x8 = result, x0 = &environment, x20 = &self, x1 = Self, x2 = its witness table.
__asm__(".text\n.p2align 2\n.private_extern _encoreCallResolve\n_encoreCallResolve:\n"
        "stp x29, x30, [sp, #-32]!\nmov x29, sp\nstr x20, [sp, #16]\n"
        "mov x8, x0\nmov x0, x1\nmov x20, x2\nmov x1, x3\nmov x2, x4\nblr x5\n"
        "ldr x20, [sp, #16]\nldp x29, x30, [sp], #32\nret\n");
extern void encoreCallResolve(void *result, const void *environment, const void *style, const void *type, const void *table, const void *function);

// For code that calls resolve(in:) of a style it does not know (shims/missing/swiftui/Styles.swift).
__attribute__((visibility("hidden"), used))
bool encoreResolveCustomStyle(void *result, const void *environment, const void *style, const void *type) {
    const void *const *table = swift_conformsToProtocol(type, shapeStyle);
    custom_style custom;
    if (!table || !encoreCustomStyle(type, &custom, type, table)) return false;
    encoreCallResolve(result, environment, style, type, custom.table, custom.resolve);
    return true;
}

// Where a struct keeps the field `name`, or -1.
__attribute__((visibility("hidden"), used))
intptr_t encoreFieldOffset(const uintptr_t *type, const char *name) {
    if (type[0] != 0x200) return -1;
    const int32_t *description = (const int32_t *)type[1];
    if (!description[4]) return -1;
    const int32_t *fields = (const int32_t *)((const char *)&description[4] + description[4]);
    const uint32_t count = (uint32_t)description[5], *offsets = (const uint32_t *)(type + (uint32_t)description[6]);
    const uint16_t size = ((const uint16_t *)fields)[5];
    if ((uint32_t)fields[3] != count || !description[6]) return -1;
    for (uint32_t i = 0; i < count; i++) {
        const int32_t *record = (const int32_t *)((const char *)(fields + 4) + (size_t)i * size);
        if (record[2] && !strcmp((const char *)&record[2] + record[2], name)) return offsets[i];
    }
    return -1;
}

// SwiftUI's own default of ShapeStyle._apply(to:), which these replace.
__attribute__((visibility("hidden"))) const void *encoreSystemApplyAddress;
__asm__(".text\n.p2align 2\n.private_extern _encoreSystemApply\n_encoreSystemApply:\n"
        "adrp x16, _encoreSystemApplyAddress@PAGE\nldr x16, [x16, _encoreSystemApplyAddress@PAGEOFF]\nbr x16\n");
__attribute__((constructor)) static void prepare(void) {
    void *swiftui = dlopen("/System/Library/Frameworks/SwiftUI.framework/SwiftUI", RTLD_LAZY | RTLD_NOLOAD);
    if (swiftui) encoreSystemApplyAddress = dlsym(swiftui, "$s7SwiftUI10ShapeStylePAAE6_apply2toyAA01_cd1_C0Vz_tF");
}
