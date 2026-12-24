// EncoreStore: show GET* in the App Store and redirect downloads to decrypt.day.
//
// Active when /private/var/tmp/encore-decryptday.on exists and the version spoof is off. Buttons that would download an app
// read GET* and open the Encore Lite app; apps that are on the phone read OPEN, also where the App Store offers a redownload.
//
// OfferButton is a plain UIView whose taps the App Store handles elsewhere, so a tap recognizer on the button takes them first.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <os/log.h>
#include <unistd.h>

static NSString *const kDecryptDayOn = @"/private/var/tmp/encore-decryptday.on";
static NSString *const kSpoofOff    = @"/private/var/tmp/encore-installer.off";

static BOOL active(void) {
    return access(kDecryptDayOn.fileSystemRepresentation, F_OK) == 0
        && access(kSpoofOff.fileSystemRepresentation, F_OK) == 0;
}

// ---- installed apps ----

// App Store name -> bundle identifier. The store name ("Claude by Anthropic") often differs from the one on the Home Screen
// ("Claude"); iTunesMetadata.plist next to the app has it. Apps installed without that file go by their own name.
static NSDictionary<NSString *, NSString *> *installedApps;

static void readInstalledApps(void) {
    NSMutableDictionary *found = [NSMutableDictionary dictionary];
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *base = @"/private/var/containers/Bundle/Application";
    NSUInteger fromStore = 0;
    for (NSString *uuid in [fm contentsOfDirectoryAtPath:base error:nil]) {
        NSString *folder = [base stringByAppendingPathComponent:uuid];
        for (NSString *app in [fm contentsOfDirectoryAtPath:folder error:nil]) {
            if (![app hasSuffix:@".app"]) continue;
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[[folder stringByAppendingPathComponent:app] stringByAppendingPathComponent:@"Info.plist"]];
            NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:[folder stringByAppendingPathComponent:@"iTunesMetadata.plist"]];
            NSString *identifier = info[@"CFBundleIdentifier"], *name = meta[@"itemName"];
            if (name) fromStore++;
            else name = info[@"CFBundleDisplayName"] ?: info[@"CFBundleName"];
            if ([identifier isKindOfClass:NSString.class] && [name isKindOfClass:NSString.class]) found[name] = identifier;
        }
    }
    installedApps = found;
    os_log(OS_LOG_DEFAULT, "EncoreStore: %lu installed apps, %lu with a store name", (unsigned long)found.count, (unsigned long)fromStore);
}

// ---- adam ID extraction ----

static NSMutableDictionary *nameToAdamID(void) {
    static NSMutableDictionary *d;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ d = [NSMutableDictionary dictionary]; });
    return d;
}

static NSString *appNameNearButton(UIView *button) {
    SEL title = sel_registerName("accessibilityTitleLabel");
    for (UIView *v = button.superview; v && ![v isKindOfClass:UICollectionView.class]; v = v.superview) {
        if (![v respondsToSelector:title]) continue;
        id label = ((id (*)(id, SEL))objc_msgSend)(v, title);
        NSString *text = [label isKindOfClass:UILabel.class] ? ((UILabel *)label).text : nil;
        if (text.length) return text;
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

// ---- the button ----

static NSString *const kGet = @"GET*", *const kOpen = @"OPEN";

@interface EncoreStoreButton : NSObject        // what was added to one OfferButton
@property (nonatomic, weak) UIView *button;
@property (nonatomic, strong) UITapGestureRecognizer *tap;
@property (nonatomic, strong) UILabel *overlay;
@property (nonatomic, strong) UIImageView *cloud;
@property (nonatomic, copy) NSString *openIdentifier;
@end

@implementation EncoreStoreButton
- (void)handleTap:(UITapGestureRecognizer *)recognizer {
    if (self.openIdentifier) {
        id workspace = ((id (*)(id, SEL))objc_msgSend)(objc_getClass("LSApplicationWorkspace"), sel_registerName("defaultWorkspace"));
        BOOL opened = ((BOOL (*)(id, SEL, id))objc_msgSend)(workspace, sel_registerName("openApplicationWithBundleID:"), self.openIdentifier);
        os_log(OS_LOG_DEFAULT, "EncoreStore: open %{public}@: %d", self.openIdentifier, opened);
        return;
    }
    NSString *name = appNameNearButton(self.button);
    os_log(OS_LOG_DEFAULT, "EncoreStore: tap app='%{public}@'", name ?: @"(nil)");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *adamID = adamIDForAppName(name);
        if (!adamID) { os_log(OS_LOG_DEFAULT, "EncoreStore: no adam ID for '%{public}@'", name ?: @"?"); return; }
        dispatch_async(dispatch_get_main_queue(), ^{
            os_log(OS_LOG_DEFAULT, "EncoreStore: decrypt.day id%{public}@", adamID);
            NSURL *url = [NSURL URLWithString:[@"encorelite://decrypt?id=id" stringByAppendingString:adamID]];
            [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
        });
    });
}
@end

static EncoreStoreButton *stateOf(UIView *button, BOOL create) {
    static const char key;
    EncoreStoreButton *state = objc_getAssociatedObject(button, &key);
    if (!state && create) {
        state = [EncoreStoreButton new];
        state.button = button;
        objc_setAssociatedObject(button, &key, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return state;
}

// Buttons are reused for other apps, so each layout starts from what the App Store itself shows.
static void restore(EncoreStoreButton *state) {
    state.overlay.hidden = YES;
    state.cloud.hidden = NO;
    state.cloud = nil;
    state.tap.enabled = NO;
    state.openIdentifier = nil;
}

static UILabel *titleOf(UIView *button) {
    UILabel *overlay = stateOf(button, NO).overlay;
    for (UIView *sub in button.subviews)
        if (sub != overlay && !sub.hidden && [sub isKindOfClass:UILabel.class] && ((UILabel *)sub).text.length) return (UILabel *)sub;
    return nil;
}

static UIImageView *cloudOf(UIView *button) {
    for (UIView *sub in button.subviews)
        if ([sub isKindOfClass:UIImageView.class] && !sub.hidden && sub.frame.size.width > 0) return (UIImageView *)sub;
    return nil;
}

static void show(EncoreStoreButton *state, NSString *text, UILabel *title, UIImageView *cloud) {
    UIView *button = state.button;
    if (title) {
        if (![title.text isEqualToString:text]) title.text = text;
    } else {
        if (!state.overlay) {
            UILabel *overlay = [UILabel new];
            overlay.font = [UIFont systemFontOfSize:15 weight:UIFontWeightBold];
            overlay.textColor = UIColor.systemBlueColor;
            overlay.translatesAutoresizingMaskIntoConstraints = NO;
            state.overlay = overlay;
            [button addSubview:overlay];
            [NSLayoutConstraint activateConstraints:@[
                [overlay.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],
                [overlay.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
            ]];
        }
        state.overlay.text = text;
        state.overlay.hidden = NO;
        state.cloud = cloud;
        cloud.hidden = YES;
    }
    if (!state.tap) {
        state.tap = [[UITapGestureRecognizer alloc] initWithTarget:state action:@selector(handleTap:)];
        for (UIView *v = button; v; v = v.superview) {
            for (UIGestureRecognizer *other in v.gestureRecognizers) [other requireGestureRecognizerToFail:state.tap];
            if ([v isKindOfClass:UICollectionViewCell.class]) break;
        }
        [button addGestureRecognizer:state.tap];
        button.userInteractionEnabled = YES;
    }
    state.tap.enabled = YES;
}

static IMP origLayout;
static void hookedLayout(UIView *self, SEL _cmd) {
    restore(stateOf(self, NO));
    ((void (*)(id, SEL))origLayout)(self, _cmd);
    if (!active()) return;

    UILabel *title = titleOf(self);
    UIImageView *cloud = title ? nil : cloudOf(self);
    NSString *text = title.text;
    BOOL download = cloud || [text isEqualToString:@"GET"] || [text isEqualToString:kGet];
    if (!download && ![text isEqualToString:@"UPDATE"]) return;

    NSString *name = appNameNearButton(self), *identifier = name ? installedApps[name] : nil;
    static NSMutableSet *logged;
    if (!logged) logged = [NSMutableSet set];
    NSString *line = [NSString stringWithFormat:@"'%@' store=%@ installed=%@", name, cloud ? @"cloud" : text, identifier];
    if (![logged containsObject:line]) { [logged addObject:line]; os_log(OS_LOG_DEFAULT, "EncoreStore: %{public}@", line); }

    if (identifier && download) {
        EncoreStoreButton *state = stateOf(self, YES);
        show(state, kOpen, title, cloud);
        state.openIdentifier = identifier;
    } else if (download || [text isEqualToString:@"UPDATE"]) {
        if (identifier) return;                 // a real update of an installed app
        show(stateOf(self, YES), kGet, title, cloud);
    }
}

__attribute__((constructor)) static void start(void) {
    @autoreleasepool {
        if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion != 16) return;
        Class offer = objc_getClass("_TtC8AppStore11OfferButton");
        if (!offer) { os_log(OS_LOG_DEFAULT, "EncoreStore: OfferButton class not found"); return; }
        readInstalledApps();
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillEnterForegroundNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(NSNotification *note) { readInstalledApps(); }];
        Method lay = class_getInstanceMethod(offer, @selector(layoutSubviews));
        if (lay) origLayout = method_setImplementation(lay, (IMP)hookedLayout);
        os_log(OS_LOG_DEFAULT, "EncoreStore: loaded (decrypt.day=%d, spoofOff=%d)", active(), (int)(access(kSpoofOff.fileSystemRepresentation, F_OK) == 0));
    }
}
