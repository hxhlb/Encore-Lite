// EncoreStore: show GET* in the App Store and redirect downloads to decrypt.day.
//
// Loaded into the App Store app. When /private/var/tmp/encore-decryptday.on exists and the version
// spoof is off, every GET/redownload button reads GET* and tapping it opens the EncoreLite app
// to download from decrypt.day instead of going through the normal purchase flow.
//
// The OfferButton (_TtC8AppStore11OfferButton) is a UIView, not a UIButton. Taps go through the
// parent lockup view's gesture recognizer, not a method on the button itself. We intercept by
// adding our own high-priority tap gesture recognizer on the button in layoutSubviews.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <os/log.h>
#include <unistd.h>

static NSString *const kDecryptDayOn = @"/private/var/tmp/encore-decryptday.on";
static NSString *const kSpoofOff    = @"/private/var/tmp/encore-installer.off";
static const void *kTapInstalledKey = &kTapInstalledKey;

static BOOL active(void) {
    return access(kDecryptDayOn.fileSystemRepresentation, F_OK) == 0
        && access(kSpoofOff.fileSystemRepresentation, F_OK) == 0;
}

// ---- adam ID extraction ----

static NSMutableDictionary *nameToAdamID(void) {
    static NSMutableDictionary *d;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ d = [NSMutableDictionary dictionary]; });
    return d;
}

static NSString *appNameNearButton(UIView *button) {
    for (UIView *v = button.superview; v; v = v.superview) {
        NSString *label = v.accessibilityLabel;
        if (label.length > 1 && ![label isEqualToString:@"GET"] && ![label isEqualToString:@"GET*"]
            && ![label isEqualToString:@"OPEN"])
            return label;
        if ([v isKindOfClass:UICollectionView.class]) break;
    }
    return nil;
}

static NSString *adamIDForAppName(NSString *name) {
    if (!name.length) return nil;
    @synchronized (nameToAdamID()) {
        NSString *cached = nameToAdamID()[name];
        if (cached) return [cached isEqualToString:@""] ? nil : cached;
    }
    NSString *encoded = [name stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet];
    NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"https://itunes.apple.com/search?term=%@&entity=software&limit=1&country=us", encoded]];
    NSURLRequest *req = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReturnCacheDataElseLoad timeoutInterval:8];
    __block NSData *data = nil;
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        data = d; dispatch_semaphore_signal(sem);
    }] resume];
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC));
    NSString *adamId = @"";
    if (data.length) {
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSArray *results = [json isKindOfClass:NSDictionary.class] ? json[@"results"] : nil;
        if ([results isKindOfClass:NSArray.class] && results.count) {
            id tid = results[0][@"trackId"];
            if (tid) adamId = [NSString stringWithFormat:@"%@", tid];
        }
    }
    @synchronized (nameToAdamID()) { nameToAdamID()[name] = adamId; }
    return adamId.length ? adamId : nil;
}

// ---- Tap handler helper ----

@interface EncoreStoreTapHelper : NSObject
@property (nonatomic, weak) UIView *button;
- (void)handleTap:(UITapGestureRecognizer *)gr;
@end

@implementation EncoreStoreTapHelper
- (void)handleTap:(UITapGestureRecognizer *)gr {
    UIView *btn = self.button ?: gr.view;
    // Debug: dump the view hierarchy to find where the app name lives
    for (UIView *v = btn.superview; v; v = v.superview) {
        NSString *cls = NSStringFromClass(v.class);
        os_log(OS_LOG_DEFAULT, "EncoreStore: walk %{public}@ label='%{public}@' id='%{public}@'",
            cls, v.accessibilityLabel ?: @"-", v.accessibilityIdentifier ?: @"-");
        // Check all labels in this view
        if ([cls containsString:@"Lockup"] || [cls containsString:@"Cell"]) {
            for (UIView *sub in v.subviews) {
                if ([sub isKindOfClass:UILabel.class]) {
                    os_log(OS_LOG_DEFAULT, "EncoreStore:   child label: '%{public}@'", ((UILabel *)sub).text ?: @"-");
                }
                for (UIView *inner in sub.subviews) {
                    if ([inner isKindOfClass:UILabel.class]) {
                        os_log(OS_LOG_DEFAULT, "EncoreStore:   grandchild label: '%{public}@'", ((UILabel *)inner).text ?: @"-");
                    }
                }
            }
        }
        if ([v isKindOfClass:UICollectionView.class]) break;
    }
    NSString *name = appNameNearButton(btn);
    os_log(OS_LOG_DEFAULT, "EncoreStore: tap intercepted, app='%{public}@'", name ?: @"(nil)");

    if (!active()) return; // shouldn't happen but safety check

    // Do the lookup on a background thread to avoid blocking the main thread
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_HIGH, 0), ^{
        NSString *adamID = adamIDForAppName(name);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (adamID.length) {
                NSString *url = [NSString stringWithFormat:@"encorelite://decrypt?id=id%@", adamID];
                os_log(OS_LOG_DEFAULT, "EncoreStore: → decrypt.day id%{public}@", adamID);
                [[UIApplication sharedApplication] openURL:[NSURL URLWithString:url] options:@{} completionHandler:nil];
            } else {
                os_log(OS_LOG_DEFAULT, "EncoreStore: no adam ID for '%{public}@'", name ?: @"?");
            }
        });
    });
}
@end

// ---- Hook: modify OfferButton appearance and install tap interceptor ----

static void setLabelText(UIView *button, NSString *text) {
    for (UIView *sub in button.subviews) {
        if ([sub isKindOfClass:UILabel.class]) {
            UILabel *lbl = (UILabel *)sub;
            NSString *cur = lbl.text;
            if ([cur isEqualToString:@"GET"] || [cur isEqualToString:@"OPEN"] || [cur isEqualToString:@"UPDATE"]
                || [cur containsString:@"\u2601"]) {
                lbl.text = text;
                return;
            }
        }
        for (UIView *inner in sub.subviews) {
            if ([inner isKindOfClass:UILabel.class]) {
                UILabel *lbl = (UILabel *)inner;
                NSString *cur = lbl.text;
                if ([cur isEqualToString:@"GET"] || [cur isEqualToString:@"OPEN"] || [cur isEqualToString:@"UPDATE"]) {
                    lbl.text = text;
                    return;
                }
            }
        }
    }
}

static IMP origLayout;
static void hookedLayout(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))origLayout)(self, _cmd);
    if (!active()) {
        // If decrypt.day was turned off, remove our gesture recognizer
        EncoreStoreTapHelper *existing = objc_getAssociatedObject(self, kTapInstalledKey);
        if (existing) {
            for (UIGestureRecognizer *gr in [self.gestureRecognizers copy]) {
                if ([gr isKindOfClass:UITapGestureRecognizer.class] && gr.delegate == (id)existing) {
                    [self removeGestureRecognizer:gr];
                }
            }
            objc_setAssociatedObject(self, kTapInstalledKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }

    setLabelText(self, @"GET*");

    // Install our tap gesture recognizer if not already present
    if (!objc_getAssociatedObject(self, kTapInstalledKey)) {
        EncoreStoreTapHelper *helper = [EncoreStoreTapHelper new];
        helper.button = self;
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:helper action:@selector(handleTap:)];
        // Make our recognizer win over any existing ones on the button or its ancestors
        for (UIGestureRecognizer *existing in self.gestureRecognizers) {
            [existing requireGestureRecognizerToFail:tap];
        }
        // Also defeat recognizers on immediate parent views (the lockup)
        for (UIView *v = self.superview; v; v = v.superview) {
            for (UIGestureRecognizer *existing in v.gestureRecognizers) {
                [existing requireGestureRecognizerToFail:tap];
            }
            if ([v isKindOfClass:UICollectionViewCell.class]) break;
        }
        [self addGestureRecognizer:tap];
        self.userInteractionEnabled = YES;
        // Retain the helper via associated object
        objc_setAssociatedObject(self, kTapInstalledKey, helper, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

__attribute__((constructor)) static void start(void) {
    @autoreleasepool {
        if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion != 16) return;
        Class offer = objc_getClass("_TtC8AppStore11OfferButton");
        if (!offer) { os_log(OS_LOG_DEFAULT, "EncoreStore: OfferButton class not found"); return; }
        Method lay = class_getInstanceMethod(offer, @selector(layoutSubviews));
        if (lay) origLayout = method_setImplementation(lay, (IMP)hookedLayout);
        os_log(OS_LOG_DEFAULT, "EncoreStore: loaded (decrypt.day=%d, spoofOff=%d)", active(), (int)(access(kSpoofOff.fileSystemRepresentation, F_OK) == 0));
    }
}
