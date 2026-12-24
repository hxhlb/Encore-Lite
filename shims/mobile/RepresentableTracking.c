// The parts of shims/subviews/RepresentableTracking.swift that Swift cannot say: where the two requirements lie in a
// representable's witness table, and calls to the original functions with every register as it came.
#ifndef ENCORE_MODERN        // the ported SwiftUI does this itself
#include <dlfcn.h>
#include <stdbool.h>
#include <stdint.h>

#define VIEW "$s7SwiftUI19UIViewRepresentable"
#define CONTROLLER "$s7SwiftUI29UIViewControllerRepresentable"

__attribute__((visibility("hidden"))) const void *encoreRepresentableTarget;
__attribute__((visibility("hidden"))) const void *encoreRepresentableMake[2];
extern const char encoreTrackedViewUpdate[], encoreTrackedViewDismantle[], encoreTrackedControllerUpdate[],
    encoreTrackedControllerDismantle[];

// Set right before the call that uses it. Representables are updated and dismantled on the main thread only.
void encoreSetRepresentableTarget(const void *function) { encoreRepresentableTarget = function; }

__asm__(".text\n.p2align 2\n"
        ".globl _encoreOriginalViewUpdate, _encoreOriginalViewDismantle, _encoreOriginalControllerUpdate, _encoreOriginalControllerDismantle\n"
        "_encoreOriginalViewUpdate:\n_encoreOriginalViewDismantle:\n_encoreOriginalControllerUpdate:\n_encoreOriginalControllerDismantle:\n"
        "adrp x16, _encoreRepresentableTarget@PAGE\nldr x16, [x16, _encoreRepresentableTarget@PAGEOFF]\nbr x16\n"
        ".globl _encoreOriginalViewMake, _encoreOriginalControllerMake\n"
        "_encoreOriginalViewMake:\nadrp x16, _encoreRepresentableMake@PAGE\nldr x16, [x16, _encoreRepresentableMake@PAGEOFF]\nbr x16\n"
        "_encoreOriginalControllerMake:\nadrp x16, _encoreRepresentableMake@PAGE+8\nldr x16, [x16, _encoreRepresentableMake@PAGEOFF+8]\nbr x16\n");

static struct { const void *base, *update, *dismantle; } found[2];

__attribute__((constructor)) static void find(void) {
    void *swiftui = dlopen("/System/Library/Frameworks/SwiftUI.framework/SwiftUI", RTLD_LAZY);   // not this library's own names
    if (!swiftui) return;
    encoreRepresentableMake[0] = dlsym(swiftui, VIEW "PAAE9_makeView4view6inputsAA01_F7OutputsVAA11_GraphValueVyxG_AA01_F6InputsVtFZ");
    encoreRepresentableMake[1] = dlsym(swiftui, CONTROLLER "PAAE9_makeView4view6inputsAA01_G7OutputsVAA11_GraphValueVyxG_AA01_G6InputsVtFZ");
    found[0].base = dlsym(swiftui, VIEW "TL");
    found[0].update = dlsym(swiftui, VIEW "P06updateC0_7contexty0C4TypeQz_AA0cD7ContextVyxGtFTq");
    found[0].dismantle = dlsym(swiftui, VIEW "P09dismantleC0_11coordinatory0C4TypeQz_11CoordinatorQztFZTq");
    found[1].base = dlsym(swiftui, CONTROLLER "TL");
    found[1].update = dlsym(swiftui, CONTROLLER "P06updatecD0_7contexty0cD4TypeQz_AA0cdE7ContextVyxGtFTq");
    found[1].dismantle = dlsym(swiftui, CONTROLLER "P09dismantlecD0_11coordinatory0cD4TypeQz_11CoordinatorQztFZTq");
}

// A requirement's place in the witness table is its place among the protocol's requirement records, which take 8 bytes.
bool encoreRepresentableSlots(bool controller, intptr_t *update, intptr_t *dismantle, const void **tracked) {
    typeof(found[0]) *f = &found[controller];
    if (!f->base || !f->update || !f->dismantle) return false;
    *update = ((const char *)f->update - (const char *)f->base) / 8;
    *dismantle = ((const char *)f->dismantle - (const char *)f->base) / 8;
    tracked[0] = controller ? encoreTrackedControllerUpdate : encoreTrackedViewUpdate;
    tracked[1] = controller ? encoreTrackedControllerDismantle : encoreTrackedViewDismantle;
    return true;
}
#endif
