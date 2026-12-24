// The witnesses of a conformance whose requirement iOS 16's protocol does not have. Their descriptors are NULL here, so the
// runtime leaves them out of the witness table, but they are still in the conformance the table was made from, in the order
// the protocol declares its requirements. The lowest bit of a witness says it is the name of a type and not a function.
#pragma once
#include <stdint.h>

__attribute__((unused)) static unsigned encoreSkippedWitnesses(const void *const *table, uintptr_t *out, unsigned room) {
    const int32_t *conformance = table[0];
    if (!conformance) return 0;
    const uint32_t flags = (uint32_t)conformance[3];
    if (!(flags & 1u << 16)) return 0;                                  // has witnesses to look for
    const int32_t *at = conformance + 4;
    if (flags & 1u << 6) at += 1;                                       // the module that declares it
    at += (flags >> 8 & 0xff) * 3 + (flags >> 24) * 2;                  // conditions
    const uint32_t count = (uint32_t)*at++;
    unsigned found = 0;
    for (uint32_t i = 0; i < count && i < 64 && found < room; i++, at += 2) {
        if (!(at[0] & 1) || *(const void *const *)((const char *)at + (at[0] & ~1))) continue;
        out[found++] = (uintptr_t)(at + 1) + (uintptr_t)(intptr_t)at[1];
    }
    return found;
}
