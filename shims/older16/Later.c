// What the Swift files beside this one need from C.
#include <dlfcn.h>
#include <stdint.h>

// The value of a SwiftUI attribute (LimitedAvailability.swift).
__attribute__((visibility("hidden"))) const void *encore_graph_value(uint32_t attribute, const void *type) {
    typedef struct { const void *value; _Bool changed; } Value;
    static Value (*get)(uint32_t, uint32_t, const void *);
    if (!get) get = (Value (*)(uint32_t, uint32_t, const void *))dlsym(RTLD_DEFAULT, "AGGraphGetValue");
    return get(attribute, 0, type).value;
}

// Activity.request(attributes:content:pushType:): the system's, or before iOS 16.2 the one in Activities.swift, which this library
// exports under the same name (ActivityKitRequest.s).
extern const char ours __asm__("_$s11ActivityKit0A0C7request10attributes7content8pushTypeACyxGx_AA0A7ContentVy0H5StateQzGAA04PushG0VSgtKFZ");
__attribute__((visibility("hidden"))) const void *encore_activity_request(void) {
    static const void *found;
    if (found) return found;
    void *kit = dlopen("/System/Library/Frameworks/ActivityKit.framework/ActivityKit", RTLD_LAZY | RTLD_NOLOAD);
    const void *system = kit ? dlsym(kit, "$s11ActivityKit0A0C7request10attributes7content8pushTypeACyxGx_AA0A7ContentVy0H5StateQzGAA04PushG0VSgtKFZ") : 0;
    return found = system ? system : &ours;
}

// PKEraserTool.EraserType.fixedWidthBitmap (iOS 16.4) is the plain bitmap eraser on earlier systems. The constant is the number of the
// case, which is in PencilKit.
__attribute__((visibility("default"))) uint32_t encore_fixed_width_eraser __asm__("_$s9PencilKit12PKEraserToolV10EraserTypeO16fixedWidthBitmapyA2EmFWC") = 0;
__attribute__((constructor)) static void findEraser(void) {
    const uint32_t *bitmap = dlsym(RTLD_DEFAULT, "$s9PencilKit12PKEraserToolV10EraserTypeO6bitmapyA2EmFWC");
    if (bitmap) encore_fixed_width_eraser = *bitmap;
}
