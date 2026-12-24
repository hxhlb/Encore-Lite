// Keep swift_getWitnessTable from crashing on a conformance whose protocol iOS 16 lacks.
//
// An app that conforms a type to an iOS 17/18 protocol carries a conformance record whose
// Protocol field is a relative-indirect pointer to that protocol's descriptor (…Mp). When the
// descriptor is missing, the rewriter leaves its GOT slot NULL, so swift_getWitnessTable reads
// the null protocol (crash at protocol + 0x10). Halide hits this at launch registering its iOS 18
// AppIntents.CameraCaptureIntent conformance.
//
// We hook swift_getWitnessTable: valid conformances pass straight through; a conformance whose
// protocol resolves to NULL gets a stub table of zero-returning witnesses instead of a crash, so
// the unavailable feature degrades to nil/zero rather than taking the whole app down.
#include "../common/ElleKit.h"
#include <stdint.h>
#include <stdlib.h>

static const void *(*orig_getWitnessTable)(const void *conformance, const void *type, const void *const *args);

// A witness that returns zero, whatever the caller expected (nil / 0 / false).
static long encore_witness_zero(void) { return 0; }

// Resolve a conformance descriptor's Protocol field (a RelativeIndirectablePointer at offset 0).
static const void *protocol_of(const void *conformance) {
    int32_t rel = *(const int32_t *)conformance;
    if (rel == 0) return NULL;
    const char *p = (const char *)conformance + (rel & ~1);
    return (rel & 1) ? *(const void *const *)p : (const void *)p;   // low bit: indirect through a GOT slot
}

static const void *encore_getWitnessTable(const void *conformance, const void *type, const void *const *args) {
    if (conformance && protocol_of(conformance) == NULL) {
        enum { kSlots = 64 };                          // header + generous witness count
        const void **table = calloc(kSlots, sizeof(void *));
        if (!table) return NULL;
        table[0] = conformance;                        // a witness table begins with its conformance
        for (int i = 1; i < kSlots; i++) table[i] = (const void *)encore_witness_zero;
        return table;
    }
    return orig_getWitnessTable(conformance, type, args);
}

__attribute__((constructor))
static void installWitnessTableGuard(void) {
    void *target = dlsym(RTLD_DEFAULT, "swift_getWitnessTable");
    EncoreHookFunction hook = encoreHookFunction();
    if (target && hook) hook(target, (void *)encore_getWitnessTable, (void **)&orig_getWitnessTable);
}
