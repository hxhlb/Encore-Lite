// SwiftUI wraps each UIViewRepresentable in a PlatformViewHost. If the represented view turns a touch down (its own
// hitTest: returns nil), iOS 16's wrapper takes the touch itself and whatever is below never sees it; newer versions let
// it through. Claude lays such a view over its send button, for the menu on a long press, so the button did nothing.
//
// Only that case changes. A represented view that does not take part in touches at all (not interactive, hidden, or not
// under the finger) keeps iOS 16's behavior, which SwiftUI gestures attached to it rely on.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <string.h>

static UIView *EncoreHostHitTest(UIView *self, SEL command, CGPoint point, UIEvent *event) {
    struct objc_super parent = {self, class_getSuperclass(objc_getClass("_UIConstraintBasedLayoutHostingView"))};
    UIView *hit = ((UIView *(*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&parent, command, point, event);
    if (hit != self || !strstr(object_getClassName(self), "PlatformViewHost")) return hit;
    BOOL declined = NO;
    for (UIView *view in self.subviews) {
        if (view.hidden || view.alpha < 0.01 || !view.userInteractionEnabled) continue;
        if ([view pointInside:[self convertPoint:point toView:view] withEvent:event]) declined = YES;
    }
    if (!declined) return hit;        // the view was asked just now and returned nil, or `hit` would not be self
    // SwiftUI then looks for the touched view in its own tree, where the wrapper counts as long as it is interactive.
    // It does so while this event is delivered.
    self.userInteractionEnabled = NO;
    dispatch_async(dispatch_get_main_queue(), ^{ self.userInteractionEnabled = YES; });
    return nil;
}

__attribute__((constructor)) static void EncoreInstallHostHitTest(void) {
    Class host = objc_getClass("_UIConstraintBasedLayoutHostingView");
    SEL command = @selector(hitTest:withEvent:);
    Method inherited = host ? class_getInstanceMethod(host, command) : NULL;
    if (inherited) class_addMethod(host, command, (IMP)EncoreHostHitTest, method_getTypeEncoding(inherited));   // not if it has its own
}
