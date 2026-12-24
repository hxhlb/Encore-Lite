// Optional decrypt.day downloader for the on-device Encore Lite app.
//
// decrypt.day's free download flow is protected by Cloudflare Turnstile and a DOM-mutation "hasher". This class drives an
// off-screen WKWebView through the normal page, injects a fake ad-status element plus attribute mutations so the site's
// anti-adblock check and hasher accept the request, then downloads the resulting short-lived signed URL with NSURLSession.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
@interface DecryptDayDownloader : NSObject
// Starts downloading the decrypt.day free file for an App Store id (for example id6756941607). The completion block is
// called on the main thread. status is a human-readable final message, path is the saved IPA path when successful, and
// error is a short failure reason when not successful.
- (void)downloadApp:(NSString *)appStoreID
              inHost:(UIWindow *)hostWindow
            progress:(void (^)(NSString *message))progress
          completion:(void (^)(NSString *status, NSString * _Nullable path, NSString * _Nullable error))completion;
// Stops everything; the completion block is not called.
- (void)cancel;
@end
NS_ASSUME_NONNULL_END
