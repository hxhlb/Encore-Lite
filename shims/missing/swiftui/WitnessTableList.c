// Witness tables that apps name directly, for the conformances listed by build_missing.py. The conformances are resilient on
// our side (the protocols belong to iOS), so the compiler emits no table symbol: reserve one and fill it from the runtime's.
#include <stdint.h>
#include <string.h>

typedef struct { const void *metadata; uintptr_t state; } Response;
extern const void *const *swift_getWitnessTable(const void *conformance, const void *type, const void *const *arguments)
    __attribute__((swiftcall));

#define WORDS 40
#define DECLARE(id, table, conformance) \
    void *id[WORDS] __asm__(table); extern const int32_t id##_c[] __asm__(conformance);
ENCORE_TABLES(DECLARE)

static const void *relative(const int32_t *field) { return *field ? (const char *)field + *field : 0; }
static const void *indirectable(const int32_t *field) {
    if (!*field) return 0;
    const char *target = (const char *)field + (*field & ~1);
    return *field & 1 ? *(const void *const *)target : target;
}

static void fill(void **table, const int32_t *conformance) {
    const uint32_t *protocol = indirectable(conformance);
    uint32_t kind = ((uint32_t)conformance[3] >> 3) & 7;        // 0: a type descriptor, 1: a pointer to one
    const void *reference = relative(conformance + 1);
    if (!protocol || !reference || kind > 1) return;
    const int32_t *type = kind ? *(const int32_t *const *)reference : reference;
    if (!type || ((uint32_t)type[0] & 0x80)) return;            // absent, or generic: it has no table of its own
    Response (*accessor)(uintptr_t) __attribute__((swiftcall)) = (void *)relative(type + 3);
    if (!accessor) return;
    const void *const *found = swift_getWitnessTable(conformance, accessor(0).metadata, 0);
    uint32_t count = protocol[4] + 1;                           // NumRequirements, after the table's own descriptor
    if (found && count <= WORDS) memcpy(table, found, count * sizeof(void *));
}

__attribute__((constructor)) static void encore_fill_listed_tables(void) {
#define FILL(id, table, conformance) fill(id, id##_c);
    ENCORE_TABLES(FILL)
}
