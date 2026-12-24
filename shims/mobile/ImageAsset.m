// UIImage.imageAsset registers the image under its scale, which UIKit stores as a whole number, so it raises "scale must
// be > 0" for a scale below 1. An app gets one by choosing the scale that gives a picture a set width. iOS 16's SwiftUI
// asks for the asset of every picture it draws, to find a dark or high-contrast version, and so ended Claude when its
// artifact list appeared. (UIKit on macOS 27 still raises it when asked, so newer versions of SwiftUI must not ask.)
// A picture with such a scale did not come from an asset catalog and has no other version: "no asset" is the right answer.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static UIImageAsset *(*EncoreImageAssetOriginal)(UIImage *, SEL);
static UIImageAsset *EncoreImageAsset(UIImage *self, SEL command) {
    return self.scale < 1 ? nil : EncoreImageAssetOriginal(self, command);
}

__attribute__((constructor)) static void EncoreInstallImageAsset(void) {
    Method method = class_getInstanceMethod(UIImage.class, @selector(imageAsset));
    if (method) EncoreImageAssetOriginal = (void *)method_setImplementation(method, (IMP)EncoreImageAsset);
}
