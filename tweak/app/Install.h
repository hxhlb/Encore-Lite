// Installs a downloaded IPA and waits until encore-patch has made the app ready to open.
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
// `itemID` and `name` are the app's on the App Store, which recognizes installed apps by them. `state` is encore-patch's folder.
// The blocks are called on the main thread; `error` is nil when the app can be opened. The IPA is deleted either way.
void EncoreInstallIPA(NSString *ipa, NSString *itemID, NSString *_Nullable name, NSString *state,
                      void (^progress)(NSString *message), void (^completion)(NSString *_Nullable error));
NS_ASSUME_NONNULL_END
