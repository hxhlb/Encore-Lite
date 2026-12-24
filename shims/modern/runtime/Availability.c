// `#available` for versions up to the app's own minimum. Code built for that minimum has the check compiled away
// and uses the newer API regardless, while a dependency built for an older target asks at run time and, told the
// truth, takes the old path: the two halves then disagree (swift-perception in Proton VPN force-casts its own
// registrar to Observation's and traps). Versions above the minimum are answered truthfully, so nothing newer is
// switched on. Only apps on the ported SwiftUI and widgets use encore_availability_check: rewrite_app.py renames their import of
// __availability_version_check to the function below.
#include <CoreFoundation/CoreFoundation.h>
#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <mach-o/loader.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

typedef struct { uint32_t platform, version; } encore_build_version;   // version is 0xMMMMmmpp
extern bool _availability_version_check(uint32_t count, encore_build_version versions[]);

static uint32_t minimum;

static void read_minimum(void *unused) {
    CFTypeRef text = CFBundleGetMainBundle() ? CFBundleGetValueForInfoDictionaryKey(CFBundleGetMainBundle(), CFSTR("MinimumOSVersion")) : NULL;
    if (!text || CFGetTypeID(text) != CFStringGetTypeID()) return;
    CFArrayRef parts = CFStringCreateArrayBySeparatingStrings(NULL, (CFStringRef)text, CFSTR("."));
    if (!parts) return;
    uint32_t major = CFArrayGetCount(parts) > 0 ? (uint32_t)CFStringGetIntValue(CFArrayGetValueAtIndex(parts, 0)) : 0;
    uint32_t minor = CFArrayGetCount(parts) > 1 ? (uint32_t)CFStringGetIntValue(CFArrayGetValueAtIndex(parts, 1)) : 0;
    minimum = major << 16 | (minor & 0xff) << 8;
    CFRelease(parts);
}

// The same for iOS 17 only, for swift-perception's own framework in apps on iOS 16's SwiftUI. What it does for iOS 17 is use
// Observation, which the compat library provides; for later versions it would call Swift runtime functions iOS 16 lacks.
__attribute__((visibility("default"), used))
bool encore_observation_check(uint32_t count, encore_build_version versions[]) {
    static dispatch_once_t once;
    dispatch_once_f(&once, NULL, read_minimum);
    for (uint32_t i = 0; i < count; i++)
        if (versions[i].platform == PLATFORM_IOS && versions[i].version >> 16 == 17 && versions[i].version <= minimum) return true;
    return _availability_version_check(count, versions);
}

__attribute__((visibility("default"), used))
bool encore_availability_check(uint32_t count, encore_build_version versions[]) {
    static dispatch_once_t once;
    dispatch_once_f(&once, NULL, read_minimum);
    for (uint32_t i = 0; i < count; i++)
        if (versions[i].platform == PLATFORM_IOS && versions[i].version <= minimum) return true;
    return _availability_version_check(count, versions);
}

// The same once more for swift-perception inside another program, whose check serves everything else in there as well. The answer is
// yes for iOS 17 when the question comes from one of swift-perception's own functions: it points at the type of the registrar it
// falls back to, or calls withObservationTracking. rewrite_app.py renames the import only in programs that contain the library.
typedef struct { const uint8_t *base, *text, *textEnd; struct { uintptr_t from, to; } data[8]; int segments; uintptr_t code, codeEnd; } image_ranges;

static bool ranges_of(uintptr_t address, image_ranges *out) {
    Dl_info info;
    if (!dladdr((const void *)address, &info) || !info.dli_fbase) return false;
    const struct mach_header_64 *h = info.dli_fbase;
    if (h->magic != MH_MAGIC_64) return false;
    const uint8_t *at = (const uint8_t *)(h + 1); intptr_t slide = 0;
    *out = (image_ranges){.base = info.dli_fbase};
    for (uint32_t i = 0; i < h->ncmds; i++, at += ((const struct load_command *)at)->cmdsize) {
        const struct segment_command_64 *g = (const void *)at;
        if (g->cmd != LC_SEGMENT_64) continue;
        if (!strncmp(g->segname, "__TEXT", 16)) {
            slide = (intptr_t)h - (intptr_t)g->vmaddr;
            out->text = out->base; out->textEnd = out->base + g->vmsize;
            const struct section_64 *s = (const void *)(g + 1);
            for (uint32_t k = 0; k < g->nsects; k++)
                if (!strncmp(s[k].sectname, "__text", 16)) { out->code = (uintptr_t)(s[k].addr + slide); out->codeEnd = out->code + s[k].size; }
        } else if (!strncmp(g->segname, "__DATA", 6) && out->segments < 8) {
            out->data[out->segments].from = (uintptr_t)(g->vmaddr + slide);
            out->data[out->segments++].to = (uintptr_t)(g->vmaddr + slide + g->vmsize);
        }
    }
    return out->text && address >= out->code && address < out->codeEnd;
}
static bool in_data(const image_ranges *r, uintptr_t a, size_t size) {
    for (int i = 0; i < r->segments; i++) if (a >= r->data[i].from && a + size <= r->data[i].to) return true;
    return false;
}
static bool in_text(const image_ranges *r, uintptr_t a) { return a >= (uintptr_t)r->text && a + 16 <= (uintptr_t)r->textEnd; }

// Whether `a` is the metadata of the struct Perception(Core)._PerceptionRegistrar.
static bool is_registrar(const image_ranges *r, uintptr_t a) {
    if ((a & 7) || !in_data(r, a, 16) || ((const uint64_t *)a)[0] != 0x200) return false;
    const uintptr_t type = ((const uintptr_t *)a)[1];
    if ((type & 3) || !in_text(r, type)) return false;
    const int32_t *d = (const int32_t *)type;
    const uintptr_t name = (uintptr_t)(d + 2) + d[2], parent = (uintptr_t)(d + 1) + d[1];
    if (!in_text(r, name) || strcmp((const char *)name, "_PerceptionRegistrar") || (parent & 3) || !in_text(r, parent)) return false;
    const uintptr_t module = parent + 8 + ((const int32_t *)parent)[2];
    return (((const uint32_t *)parent)[0] & 31) == 0 && in_text(r, module) && !strncmp((const char *)module, "Perception", 10);
}

static uintptr_t page_of(uint32_t i, uintptr_t pc) {
    int64_t n = (int64_t)((i >> 29 & 3) | (i >> 5 & 0x7FFFF) << 2);
    return (pc & ~(uintptr_t)0xFFF) + (uintptr_t)((n << 43 >> 43) * 4096);
}
static bool leaves(uint32_t i) { return i == 0xD65F03C0 || (i & 0xFC000000) == 0x14000000 || (i & 0xFFE0001F) == 0xD4200000 || (i & 0xFFFFFC1F) == 0xD61F0000; }
static bool begins(uint32_t i) { return (i & 0xFFC003FF) == 0xD10003FF || (i & 0xFFC003E0) == 0xA98003E0 || (i & 0xFFC003E0) == 0x6D8003E0; }

static bool in_perception(uintptr_t address) {
    enum { FAR = 8192 };
    image_ranges r;
    if (!ranges_of(address, &r)) return false;
    static const void *tracking; static dispatch_once_t once;
    dispatch_once(&once, ^{ tracking = dlsym(RTLD_DEFAULT, "$s11Observation04withA8Tracking_8onChangexxyXE_yyYbcyXKtlF"); });
    const uint32_t *first = (const uint32_t *)r.code, *last = (const uint32_t *)r.codeEnd, *at = (const uint32_t *)address, *from = at, *to = at;
    while (from > first && at - from < FAR && !(begins(*from) && leaves(from[-1]))) from--;
    while (to < last && to - at < FAR && !(to > at && begins(*to) && leaves(to[-1]))) to++;
    uintptr_t pages[32] = {0};
    for (const uint32_t *p = from; p < to; p++) {
        const uint32_t i = *p;
        if ((i & 0x9F000000) == 0x90000000) pages[i & 31] = page_of(i, (uintptr_t)p);
        else if ((i & 0xFFC00000) == 0x91000000 && pages[i >> 5 & 31]) { if (is_registrar(&r, pages[i >> 5 & 31] + (i >> 10 & 0xFFF))) return true; }
        else if ((i & 0xFC000000) == 0x94000000 && tracking) {      // through a stub: adrp x16, ldr x16, br x16
            const uint32_t *stub = p + ((int32_t)(i << 6) >> 6);
            if (!in_text(&r, (uintptr_t)stub) || (stub[0] & 0x9F00001F) != 0x90000010 || (stub[1] & 0xFFC003FF) != 0xF9400210) continue;
            const uintptr_t slot = page_of(stub[0], (uintptr_t)stub) + ((stub[1] >> 10 & 0xFFF) << 3);
            if (in_data(&r, slot, 8) && *(const void *const *)slot == tracking) return true;
        }
    }
    return false;
}
// Where the function that called us at `ra` returns to. It does not always keep a frame pointer, so its prologue tells where it
// saved the address; `sp` is its stack pointer.
static uintptr_t caller_of(uintptr_t ra, uintptr_t sp) {
    const uint32_t *at = (const uint32_t *)ra; size_t moved = 0;
    for (int back = 1; back < 128; back++) {
        const uint32_t i = at[-back];
        if ((i & 0xFFC003FF) == 0xD10003FF) moved += i >> 10 & 0xFFF;                                   // sub sp, sp, #n
        const int64_t offset = (int64_t)((int32_t)(i << 10) >> 25) * 8;
        if ((i & 0xFFC07FFF) == 0xA9007BFD) return *(const uintptr_t *)(sp + moved + (size_t)offset + 8);     // stp x29, x30, [sp, #n]
        if ((i & 0xFFC07FFF) == 0xA9807BFD) return *(const uintptr_t *)(sp + moved + 8);                      // stp x29, x30, [sp, #-n]!
        if ((i & 0xFFC003E0) == 0xA98003E0) moved += (size_t)-offset;                                   // stp x, y, [sp, #-n]!
    }
    return 0;
}

__attribute__((used)) static bool perception_check(uint32_t count, encore_build_version versions[], uintptr_t sp, uintptr_t ra) {
    if (_availability_version_check(count, versions)) return true;
    static dispatch_once_t once;
    dispatch_once_f(&once, NULL, read_minimum);
    if (count != 1 || versions[0].platform != PLATFORM_IOS || versions[0].version >> 16 != 17 || versions[0].version > minimum) return false;
    const uintptr_t caller = caller_of(ra, sp);
    static _Atomic uintptr_t known[256];                                // return address, and the answer in its lowest bit
    _Atomic uintptr_t *entry = &known[((caller ^ ra) >> 2) % 256];
    const uintptr_t key = caller ? caller : ra, seen = atomic_load_explicit(entry, memory_order_relaxed);
    if ((seen & ~(uintptr_t)1) == key) return seen & 1;
    const bool yes = in_perception(ra) || (caller && in_perception(caller));
    atomic_store_explicit(entry, key | yes, memory_order_relaxed);
    return yes;
}
__attribute__((naked, visibility("default"), used))
bool encore_perception_check(uint32_t count, encore_build_version versions[]) {
    __asm__("mov x2, sp\n\tmov x3, x30\n\tb _perception_check");
}
