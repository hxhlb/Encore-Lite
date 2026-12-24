// The tools of a tool picker as objects (iOS 18). iOS 16's picker has a fixed set, so an app's choice is kept but not shown.
#import <PencilKit/PencilKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#define CLASS(name) ((Class)objc_getClass(#name))      // only an app that has PencilKit gets here: the rest need not load it
#pragma clang diagnostic ignored "-Wincomplete-implementation"
#pragma clang diagnostic ignored "-Wobjc-designated-initializers"
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
#pragma clang diagnostic ignored "-Wobjc-protocol-property-synthesis"

@interface PKToolPickerItem (Encore)
- (instancetype)encoreInit:(NSString *)name __attribute__((objc_method_family(init)));
@end
@implementation PKToolPickerItem { @public NSString *_name; }
- (instancetype)encoreInit:(NSString *)name { if ((self = [super init])) _name = name; return self; }
- (NSString *)identifier { return _name; }
- (id)copyWithZone:(NSZone *)zone { return self; }
@end

@implementation PKToolPickerInkingItem { PKInkingTool *_tool; }
@synthesize allowsColorSelection = _allows;
- (instancetype)initWithInkType:(PKInkType)type color:(UIColor *)color width:(CGFloat)width identifier:(NSString *)identifier {
    if ((self = [self encoreInit:identifier ?: type])) {
        _tool = [[CLASS(PKInkingTool) alloc] initWithInkType:type color:color ?: UIColor.blackColor width:width > 0 ? width : [CLASS(PKInkingTool) defaultWidthForInkType:type]];
        _allows = YES;
    }
    return self;
}
- (instancetype)initWithInkType:(PKInkType)type { return [self initWithInkType:type color:nil width:0 identifier:nil]; }
- (instancetype)initWithInkType:(PKInkType)type color:(UIColor *)color { return [self initWithInkType:type color:color width:0 identifier:nil]; }
- (instancetype)initWithInkType:(PKInkType)type width:(CGFloat)width { return [self initWithInkType:type color:nil width:width identifier:nil]; }
- (instancetype)initWithInkType:(PKInkType)type color:(UIColor *)color width:(CGFloat)width { return [self initWithInkType:type color:color width:width identifier:nil]; }
- (PKInkingTool *)inkingTool { return _tool; }
@end

@implementation PKToolPickerEraserItem { PKEraserTool *_tool; }
- (instancetype)initWithEraserType:(PKEraserType)type width:(CGFloat)width {
    if ((self = [self encoreInit:type == PKEraserTypeVector ? @"com.apple.ink.eraser.vector" : @"com.apple.ink.eraser"])) _tool = [[CLASS(PKEraserTool) alloc] initWithEraserType:type];
    return self;
}
- (instancetype)initWithEraserType:(PKEraserType)type { return [self initWithEraserType:type width:0]; }
- (PKEraserTool *)eraserTool { return _tool; }
@end
@implementation PKToolPickerLassoItem
- (instancetype)init { return [self encoreInit:@"com.apple.ink.lasso"]; }
- (PKLassoTool *)lassoTool { return [CLASS(PKLassoTool) new]; }
@end
@implementation PKToolPickerRulerItem
- (instancetype)init { return [self encoreInit:@"com.apple.ink.ruler"]; }
@end
@implementation PKToolPickerScribbleItem
- (instancetype)init { return [self encoreInit:@"com.apple.ink.scribble"]; }
@end

static char itemsKey;
// An initializer takes over the object it is sent to and hands the caller one to own.
__attribute__((ns_returns_retained)) static id initWithItems(__attribute__((ns_consumed)) id self, SEL _cmd, NSArray *items) {
    typedef id (*Init)(__attribute__((ns_consumed)) id, SEL) __attribute__((ns_returns_retained));
    id made = ((Init)objc_msgSend)(self, @selector(init));
    objc_setAssociatedObject(made, &itemsKey, items, OBJC_ASSOCIATION_COPY_NONATOMIC);
    return made;
}
__attribute__((constructor)) static void install(void) {
    Class picker = objc_getClass("PKToolPicker");
    if (!picker) return;    // an app without PencilKit
    class_addMethod(picker, @selector(initWithToolItems:), (IMP)initWithItems, "@@:@");
    class_addMethod(picker, @selector(toolItems), imp_implementationWithBlock(^NSArray *(id self) { return objc_getAssociatedObject(self, &itemsKey) ?: @[]; }), "@@:");
}
