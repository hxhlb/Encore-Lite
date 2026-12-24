// The name an app gives its first window, `WindowGroup(id: "Main")`, in the scene session's userInfo.
//
// Newer SwiftUI has it there when the app's scene delegate hears of the scene. iOS 16's comes later or not at all: Element X took its
// main window for another one, never set its windows up, and stopped. Only a missing entry is filled in, and only for the session that
// is asked about first: further windows on an iPad are not that one.
#import <UIKit/UIKit.h>
#include <objc/runtime.h>

static NSString *const kSceneID = @"com.apple.SwiftUI.sceneID";
static NSString *first, *session;
static NSDictionary *(*systemUserInfo)(UISceneSession *, SEL);

static NSDictionary *userInfo(UISceneSession *self, SEL s) {
    NSDictionary *info = systemUserInfo(self, s);
    if (info[kSceneID] || ![self.role isEqual:UIWindowSceneSessionRoleApplication]) return info;
    @synchronized (kSceneID) {
        NSString *own = self.persistentIdentifier;
        if (session && ![session isEqual:own])          // the first one may have been closed for good
            for (UISceneSession *open in UIApplication.sharedApplication.openSessions) if ([open.persistentIdentifier isEqual:session]) return info;
        session = own;
    }
    NSMutableDictionary *more = [NSMutableDictionary dictionaryWithDictionary:info ?: @{}];
    more[kSceneID] = first;
    return more;
}

// Called for each WindowGroup with a name, in the order of the app's scenes (subviews/Window.swift): the first is the one that opens.
__attribute__((visibility("hidden"))) void encore_window_group(NSString *identifier) {
    static BOOL any;
    @synchronized (kSceneID) {
        if (!any && identifier.length) {
            first = [identifier copy];
            Method m = class_getInstanceMethod(UISceneSession.class, @selector(userInfo));
            if (m) systemUserInfo = (void *)method_setImplementation(m, (IMP)userInfo);
        }
        any = YES;
    }
}
