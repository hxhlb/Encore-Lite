// A tap on a UIKit control inside a SwiftUI view that has a tap gesture of its own. iOS 16's SwiftUI recognizes the tap on
// the hosting view, and that cancels the touch: the control does nothing. (In a scroll view the control had not even been
// given the touch yet.) Newer versions let the control have it. In Claude the whole transcript has a tap gesture, and the
// copy and expand buttons of a code block were dead.
//
// Here such a tap leaves the touch alone, if the control has something to do. A gesture that is recognized while the finger
// is still down, such as a drag, goes through "began" and cancels the touch as before.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

static BOOL hasAction(UIControl *control) {
    __block BOOL found = NO;
    if (control.enabled) [control enumerateEventHandlers:^(UIAction *action, id target, SEL selector, UIControlEvents events, BOOL *stop) {
        found = *stop = YES;
    }];
    return found;
}

static BOOL endsOnControl(UIGestureRecognizer *recognizer) {
    UIView *host = recognizer.view, *view = [host hitTest:[recognizer locationInView:host] withEvent:nil];
    for (; view && view != host; view = view.superview)
        if ([view isKindOfClass:UIControl.class] && hasAction((UIControl *)view)) return YES;
    return NO;
}

static void setState(UIGestureRecognizer *self, SEL command, UIGestureRecognizerState state) {
    BOOL tap = state == UIGestureRecognizerStateEnded && self.state == UIGestureRecognizerStatePossible;
    if (tap || state == UIGestureRecognizerStateBegan) self.cancelsTouchesInView = !(tap && endsOnControl(self));
    struct objc_super parent = {self, class_getSuperclass(objc_getClass("SwiftUI.UIKitGestureRecognizer"))};
    ((void (*)(struct objc_super *, SEL, UIGestureRecognizerState))objc_msgSendSuper)(&parent, command, state);
}

__attribute__((constructor)) static void EncoreInstallControlTaps(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        Class recognizer = objc_getClass("SwiftUI.UIKitGestureRecognizer");
        SEL command = @selector(setState:);
        Method inherited = recognizer ? class_getInstanceMethod(recognizer, command) : NULL;
        if (inherited) class_addMethod(recognizer, command, (IMP)setState, method_getTypeEncoding(inherited));  // not if it has its own
    });
}
