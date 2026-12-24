// Finding protocol conformances through an index.
//
// iOS 16's runtime answers "does this type conform to that protocol?" for a pair it has not met by walking every conformance
// record of every image outside the shared cache. Big apps have over 200,000 records and ask thousands of such questions
// while they launch (SwiftUI does for each value it stores), which can take most of the launch. Here the records are hashed
// once, so that the common answer, no, needs no walk, and neither does the common yes.
//
// Whatever the index cannot settle goes to the runtime: imported C types (each image has a descriptor of its own),
// conformances of Objective-C classes, conditional ones, and pairs that more than one record speaks of.
#include "../../../../shims/common/ElleKit.h"
#include <atomic>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/getsect.h>
#include <mach-o/loader.h>
#include <os/lock.h>

namespace {

struct Conformance { int32_t protocol, type, table; uint32_t flags; };

template <typename T> const T *direct(const int32_t *field) { return *field ? (const T *)((const char *)field + *field) : nullptr; }
template <typename T> const T *indirectable(const int32_t *field) {
  if (!*field) return nullptr;
  auto target = (const char *)field + (*field & ~1);
  return *field & 1 ? *(const T *const *)target : (const T *)target;
}
uint32_t typeKind(const Conformance *c) { return (c->flags >> 3) & 7; }       // 0 a descriptor, 1 a pointer to one, 2 and 3 Objective-C classes
bool isConditional(const Conformance *c) { return (c->flags >> 8) & 0xff; }
bool isUnique(const uint32_t *descriptor) { return *descriptor & 0x40; }

uint64_t mix(const void *a, const void *b) {
  uint64_t h = (((uint64_t)(uintptr_t)a >> 2) * 0x9E3779B97F4A7C15ull) ^ (((uint64_t)(uintptr_t)b >> 2) * 0xC2B2AE3D27D4EB4Full);
  h ^= h >> 32;
  h *= 0xD6E8FEB86659FD93ull;
  return h ^ h >> 29;
}

struct Records { const int32_t *start; uint32_t count; };

const uint32_t *descriptorOf(const Conformance *record) {
  if (typeKind(record) == 0) return direct<uint32_t>(&record->type);
  auto place = typeKind(record) == 1 ? direct<const uint32_t *>(&record->type) : nullptr;
  return place ? *place : nullptr;
}

/// The records of some images, eight bytes for each. Never changes once it is in the list.
struct Segment {
  static constexpr uint32_t several = 1u << 31;
  struct Entry { uint32_t tag, record; };       // record: 1 + its number, with `several` if there is another for the same pair; 0 is free
  struct Special { const void *protocol; uint8_t what; };                      // 1: Objective-C classes, 2: imported C types
  Entry *entries = nullptr;
  Special *specials = nullptr;
  Records *images = nullptr;
  uint32_t mask = 0, specialMask = 0, imageCount = 0;
  Segment *next = nullptr;

  const Conformance *record(uint32_t number) const {
    for (uint32_t i = 0; i < imageCount; number -= images[i].count, i++)
      if (number < images[i].count) return indirectable<Conformance>(images[i].start + number);
    return nullptr;
  }
  bool matches(const Conformance *record, const void *protocol, const void *type) const {
    return record && indirectable<void>(&record->protocol) == protocol && descriptorOf(record) == type;
  }
  /// 0: none, 1: `found` is the only one, 2: several.
  int find(const void *protocol, const void *type, const Conformance *&found) const {
    uint64_t hash = mix(protocol, type);
    for (uint32_t i = (uint32_t)hash & mask; entries[i].record; i = (i + 1) & mask) {
      if (entries[i].tag != (uint32_t)(hash >> 32)) continue;
      auto candidate = record((entries[i].record & ~several) - 1);
      if (!matches(candidate, protocol, type)) continue;
      found = candidate;
      return entries[i].record & several ? 2 : 1;
    }
    return 0;
  }
  uint8_t special(const void *protocol) const {
    for (uint32_t i = (uint32_t)mix(protocol, nullptr) & specialMask; specials[i].protocol; i = (i + 1) & specialMask)
      if (specials[i].protocol == protocol) return specials[i].what;
    return 0;
  }
};

std::atomic<Segment *> segments{nullptr};
std::atomic<uint32_t> waiting{0};
Records pending[1024];
os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;

uint32_t capacity(size_t count) { uint32_t size = 16; while (size < count * 5 / 4 + 8) size *= 2; return size; }

Segment *build(const Records *images, uint32_t count) {
  size_t total = 0, odd = 0;
  for (uint32_t i = 0; i < count; i++) total += images[i].count;
  auto segment = new Segment;
  segment->images = (Records *)malloc(count * sizeof *images);
  memcpy(segment->images, images, count * sizeof *images);
  segment->imageCount = count;
  uint32_t size = capacity(total);
  segment->entries = (Segment::Entry *)calloc(size, sizeof(Segment::Entry));
  segment->mask = size - 1;
  auto each = [&](auto body) {
    uint32_t number = 0;
    for (uint32_t i = 0; i < count; i++)
      for (uint32_t k = 0; k < images[i].count; k++, number++) {
        auto record = indirectable<Conformance>(images[i].start + k);
        auto protocol = record ? indirectable<void>(&record->protocol) : nullptr;
        if (protocol) body(record, protocol, number);      // null: a protocol this system lacks
      }
  };
  each([&](const Conformance *record, const void *protocol, uint32_t number) {
    auto type = descriptorOf(record);
    if (!type) { odd += typeKind(record) > 1; return; }
    if (!isUnique(type)) { odd++; return; }
    uint64_t hash = mix(protocol, type);
    uint32_t i = (uint32_t)hash & segment->mask;
    for (; segment->entries[i].record; i = (i + 1) & segment->mask)
      if (segment->entries[i].tag == (uint32_t)(hash >> 32) && segment->matches(segment->record((segment->entries[i].record & ~Segment::several) - 1), protocol, type)) {
        segment->entries[i].record |= Segment::several;
        return;
      }
    segment->entries[i] = {(uint32_t)(hash >> 32), number + 1};
  });
  size = capacity(odd);
  segment->specials = (Segment::Special *)calloc(size, sizeof(Segment::Special));
  segment->specialMask = size - 1;
  each([&](const Conformance *record, const void *protocol, uint32_t) {
    auto type = descriptorOf(record);
    uint8_t what = !type ? (typeKind(record) > 1 ? 1 : 0) : isUnique(type) ? 0 : 2;
    if (!what) return;
    uint32_t i = (uint32_t)mix(protocol, nullptr) & segment->specialMask;
    while (segment->specials[i].protocol && segment->specials[i].protocol != protocol) i = (i + 1) & segment->specialMask;
    segment->specials[i].protocol = protocol;
    segment->specials[i].what |= what;
  });
  return segment;
}

bool full = false;
void add(const int32_t *start, size_t count) {
  if (!start || !count) return;
  os_unfair_lock_lock(&lock);
  uint32_t n = waiting.load(std::memory_order_relaxed);
  if (n < sizeof pending / sizeof *pending) {
    pending[n] = {start, (uint32_t)count};
    waiting.store(n + 1, std::memory_order_release);
  } else full = true;
  os_unfair_lock_unlock(&lock);
}
void imageAdded(const struct mach_header *header, intptr_t) {
  if (header->flags & 0x80000000) return;       // MH_DYLIB_IN_CACHE: dyld has these in tables of its own
  unsigned long size = 0;
  auto start = (const int32_t *)getsectiondata((const struct mach_header_64 *)header, "__TEXT", "__swift5_proto", &size);
  add(start, size / 4);
}
// A program can also hand the runtime records from anywhere. Claude does so for most of its own.
void (*originalRegister)(const int32_t *, const int32_t *);
void registerConformances(const int32_t *begin, const int32_t *end) {
  if (end > begin) add(begin, (size_t)(end - begin));
  originalRegister(begin, end);
}

const Segment *index() {
  if (waiting.load(std::memory_order_acquire)) {
    os_unfair_lock_lock(&lock);
    if (uint32_t n = waiting.load(std::memory_order_relaxed)) {
      auto made = build(pending, n);
      made->next = segments.load(std::memory_order_relaxed);
      segments.store(made, std::memory_order_release);
      waiting.store(0, std::memory_order_release);
    }
    os_unfair_lock_unlock(&lock);
  }
  return segments.load(std::memory_order_acquire);
}

struct DyldResult { uintptr_t kind; const void *value; };       // 0 a descriptor, 1 a witness table, 2 not found, 3 surely not
DyldResult (*findWithDyld)(const void *protocol, const void *objcClass, const void *descriptor);
const void *(*getWitnessTable)(const void *conformance, const void *type, const void *const *arguments);

} // namespace

/// Whether the index settles it; the witness table, or null for no, then goes to `answer`.
extern "C" __attribute__((visibility("hidden"))) bool encore_fast_conformance(const void *type, const void *protocol, const void **answer) {
  if (!findWithDyld || !type || !protocol || full) return false;
  auto words = (const uintptr_t *)type;
  uintptr_t kind = words[0];
  struct Step { const void *objcClass; const uint32_t *descriptor; } steps[24];
  int count = 0;
  bool isClass = false;
  if (kind == 0x200 || kind == 0x201 || kind == 0x202) {         // struct, enum, Optional
    auto descriptor = (const uint32_t *)words[1];
    if (!isUnique(descriptor)) return false;
    steps[count++] = {nullptr, descriptor};
  } else if (kind > 0x7ff || kind == 0 || kind == 0x305) {       // a class, or the wrapper of an Objective-C one
    isClass = true;
    auto cls = kind == 0x305 ? (const uintptr_t *)words[1] : words;
    while (cls) {
      if (count == sizeof steps / sizeof *steps) return false;
      const uint32_t *descriptor = cls[4] & 2 ? (const uint32_t *)cls[8] : nullptr;      // a Swift class; null too for one made at run time
      if (descriptor && !isUnique(descriptor)) return false;
      if (descriptor && !cls[1] && ((const int32_t *)descriptor)[5]) return false;     // its superclass is not known yet
      steps[count++] = {cls, descriptor};
      cls = (const uintptr_t *)cls[1];
    }
  } else if (kind == 0x301 || kind == 0x302 || kind == 0x304 || kind == 0x306) {
    *answer = nullptr;                                           // tuples, functions, metatypes: no record speaks of them
    return true;
  } else {
    return false;                                                // imported and built-in types, and `any Error`, which is an Error itself
  }

  auto first = index();
  if (isClass) for (auto s = first; s; s = s->next) if (s->special(protocol) & 1) return false;
  for (int i = 0; i < count; i++) {
    auto found = findWithDyld(protocol, steps[i].objcClass, steps[i].descriptor);
    switch ((uint32_t)found.kind) {
    case 1: *answer = found.value; return true;
    case 2: break;
    case 3: *answer = nullptr; return true;
    default: return false;
    }
  }
  for (int i = 0; i < count; i++) {
    if (!steps[i].descriptor) continue;
    const Conformance *hit = nullptr;
    for (auto s = first; s; s = s->next) {
      const Conformance *found = nullptr;
      int many = s->find(protocol, steps[i].descriptor, found);
      if (many > 1 || (many && hit)) return false;
      if (many) hit = found;
    }
    if (!hit) continue;
    // A superclass's conformance goes with the superclass's metadata; leave that to the runtime.
    if (i || isConditional(hit)) return false;
    *answer = getWitnessTable(hit, type, nullptr);
    return true;
  }
  *answer = nullptr;
  return true;
}

__attribute__((constructor)) static void encore_index_conformances() {
  auto core = dlopen("/usr/lib/swift/libswiftCore.dylib", RTLD_LAZY | RTLD_NOLOAD);
  getWitnessTable = core ? (decltype(getWitnessTable))dlsym(core, "swift_getWitnessTable") : nullptr;
  auto find = (decltype(findWithDyld))dlsym(RTLD_DEFAULT, "_dyld_find_protocol_conformance");
  auto hook = encoreHookFunction();
  auto target = core ? dlsym(core, "swift_registerProtocolConformances") : nullptr;
  if (!getWitnessTable || !find || !hook || !target) return;
  hook(target, (void *)registerConformances, (void **)&originalRegister);
  if (!originalRegister) return;
  _dyld_register_func_for_add_image(imageAdded);
  findWithDyld = find;
}
