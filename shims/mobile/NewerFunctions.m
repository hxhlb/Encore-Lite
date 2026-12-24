// C functions that iOS 16.1 to 18 added. The ones here have an answer on iOS 16; where the feature itself is missing they say
// so the way their documentation has it, instead of being a null address that an app jumps to.
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <JavaScriptCore/JavaScriptCore.h>
#import <Security/Security.h>
#import <Security/SecProtocolMetadata.h>
#import <VideoToolbox/VideoToolbox.h>
#import <dlfcn.h>
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

#define EXPORT(result, name, ...) extern result e_##name(__VA_ARGS__) __asm__("_" #name); __attribute__((visibility("default"))) result e_##name(__VA_ARGS__)

// MARK: C library

EXPORT(char *, strchrnul, const char *text, int wanted) {
    while (*text && *text != (char)wanted) text++;
    return (char *)text;
}
EXPORT(int, at_quick_exit, void (*handler)(void)) { return atexit(handler); }
EXPORT(void, quick_exit, int status) { exit(status); }

// MARK: Half precision (Float16)

#define HALF1(name) EXPORT(_Float16, __##name##f16, _Float16 x) { return (_Float16)__builtin_##name##f((float)x); }
#define HALF2(name) EXPORT(_Float16, __##name##f16, _Float16 x, _Float16 y) { return (_Float16)__builtin_##name##f((float)x, (float)y); }
HALF1(fabs) HALF1(sqrt) HALF1(ceil) HALF1(floor) HALF1(rint) HALF1(round) HALF1(trunc)
HALF2(hypot) HALF2(copysign) HALF2(fmax) HALF2(fmin)
EXPORT(_Float16, __fmaf16, _Float16 x, _Float16 y, _Float16 z) { return (_Float16)__builtin_fmaf((float)x, (float)y, (float)z); }
EXPORT(_Float16, __nextafterf16, _Float16 x, _Float16 y) {
    if (x != x || y != y) return x + y;
    if (x == y) return y;
    union { _Float16 value; unsigned short bits; } u = {x};
    if (x == 0) { u.bits = 1; return y > 0 ? u.value : -u.value; }
    u.bits += (y > x) == (x > 0) ? 1 : -1;
    return u.value;
}

// MARK: Core Foundation and Security

EXPORT(void *, CFAllocatorAllocateTyped, CFAllocatorRef allocator, CFIndex size, unsigned long long type, CFOptionFlags hint) { return CFAllocatorAllocate(allocator, size, hint); }
EXPORT(void *, CFAllocatorReallocateTyped, CFAllocatorRef allocator, void *memory, CFIndex size, unsigned long long type, CFOptionFlags hint) { return CFAllocatorReallocate(allocator, memory, size, hint); }
EXPORT(void *, CFAllocatorAllocateBytes, CFAllocatorRef allocator, CFIndex size, CFOptionFlags hint) { return CFAllocatorAllocate(allocator, size, hint); }
EXPORT(void *, CFAllocatorReallocateBytes, CFAllocatorRef allocator, void *memory, CFIndex size, CFOptionFlags hint) { return CFAllocatorReallocate(allocator, memory, size, hint); }
EXPORT(CFStringRef, CFBundleCopyLocalizedStringForLocalizations, CFBundleRef bundle, CFStringRef key, CFStringRef value, CFStringRef table, CFArrayRef localizations) {
    return CFBundleCopyLocalizedString(bundle, key, value, table);
}
static CFDateRef certificateDate(SecCertificateRef certificate, const char *function) {
    CFAbsoluteTime (*read)(SecCertificateRef) = dlsym(RTLD_DEFAULT, function);
    return read && certificate ? CFDateCreate(NULL, read(certificate)) : NULL;
}
EXPORT(CFDateRef, SecCertificateCopyNotValidBeforeDate, SecCertificateRef certificate) { return certificateDate(certificate, "SecCertificateNotValidBefore"); }
EXPORT(CFDateRef, SecCertificateCopyNotValidAfterDate, SecCertificateRef certificate) { return certificateDate(certificate, "SecCertificateNotValidAfter"); }
EXPORT(const char *, sec_protocol_metadata_copy_negotiated_protocol, sec_protocol_metadata_t metadata) {
    const char *name = sec_protocol_metadata_get_negotiated_protocol(metadata);
    return name ? strdup(name) : NULL;
}
EXPORT(const char *, sec_protocol_metadata_copy_server_name, sec_protocol_metadata_t metadata) {
    const char *name = sec_protocol_metadata_get_server_name(metadata);
    return name ? strdup(name) : NULL;
}

// MARK: Accessibility

EXPORT(BOOL, AXPrefersHorizontalTextLayout, void) { return NO; }
EXPORT(BOOL, AXAnimatedImagesEnabled, void) { return YES; }
EXPORT(BOOL, AXPrefersNonBlinkingTextInsertionIndicator, void) { return NO; }
EXPORT(void, AXOpenSettingsFeature, NSInteger feature, void (^done)(NSError *)) {
    if (done) done([NSError errorWithDomain:NSCocoaErrorDomain code:NSFeatureUnsupportedError userInfo:nil]);
}

// MARK: Pictures with more brightness than white: iOS 16 shows them in standard range

EXPORT(bool, CGImageContainsImageSpecificToneMappingMetadata, CGImageRef image) { return false; }
EXPORT(bool, CGImageShouldToneMap, CGImageRef image) { return false; }
EXPORT(float, CGImageGetContentHeadroom, CGImageRef image) { return 1; }
EXPORT(CGImageRef, CGImageCreateCopyWithContentHeadroom, float headroom, CGImageRef image) { return CGImageCreateCopy(image); }
EXPORT(CGImageRef, CGImageCreateWithContentHeadroom, float headroom, size_t width, size_t height, size_t depth, size_t pixel, size_t row, CGColorSpaceRef space, CGBitmapInfo info,
       CGDataProviderRef provider, const CGFloat *decode, bool interpolate, CGColorRenderingIntent intent) {
    return CGImageCreate(width, height, depth, pixel, row, space, info, provider, decode, interpolate, intent);
}
EXPORT(bool, CGContextSetEDRTargetHeadroom, CGContextRef context, float headroom) { return false; }
EXPORT(float, CGContextGetEDRTargetHeadroom, CGContextRef context) { return 1; }
EXPORT(bool, CGContextDrawImageApplyingToneMapping, CGContextRef context, CGRect rect, CGImageRef image, int method, CFDictionaryRef options) {
    CGContextDrawImage(context, rect, image);
    return true;
}
EXPORT(CGColorSpaceRef, CGColorSpaceCopyBaseColorSpace, CGColorSpaceRef space) {
    CGColorSpaceRef base = space ? CGColorSpaceGetBaseColorSpace(space) : NULL;
    return CGColorSpaceRetain(base ?: space);
}
EXPORT(Boolean, VTIsStereoMVHEVCDecodeSupported, void) { return false; }
EXPORT(Boolean, VTIsStereoMVHEVCEncodeSupported, void) { return false; }
EXPORT(OSStatus, VTCompressionSessionEncodeMultiImageFrame, VTCompressionSessionRef session) { return kVTPropertyNotSupportedErr; }
EXPORT(OSStatus, VTCompressionSessionEncodeMultiImageFrameWithOutputHandler, VTCompressionSessionRef session) { return kVTPropertyNotSupportedErr; }
EXPORT(OSStatus, VTDecompressionSessionSetMultiImageCallback, VTDecompressionSessionRef session) { return kVTPropertyNotSupportedErr; }
EXPORT(OSStatus, VTDecompressionSessionDecodeFrameWithMultiImageCapableOutputHandler, VTDecompressionSessionRef session) { return kVTPropertyNotSupportedErr; }
EXPORT(OSStatus, VTHDRPerFrameMetadataGenerationSessionCreate, CFAllocatorRef allocator) { return kVTPropertyNotSupportedErr; }
EXPORT(OSStatus, VTHDRPerFrameMetadataGenerationSessionAttachMetadata, const void *session) { return kVTPropertyNotSupportedErr; }

// MARK: Core Media tags: a category, the kind of value, and the value

typedef struct { uint32_t category, type; uint64_t value; } Tag;
enum { TagSInt64 = 2, TagFloat64 = 3, TagOSType = 5, TagFlags = 7 };
EXPORT(uint32_t, CMTagGetValueDataType, Tag tag) { return tag.type; }
EXPORT(uint32_t, CMTagGetCategory, Tag tag) { return tag.category; }
EXPORT(uint64_t, CMTagGetValue, Tag tag) { return tag.value; }
EXPORT(Boolean, CMTagEqualToTag, Tag a, Tag b) { return a.category == b.category && a.type == b.type && a.value == b.value; }
EXPORT(CFHashCode, CMTagHash, Tag tag) { return tag.category ^ tag.value * 31; }
EXPORT(Boolean, CMTagIsValid, Tag tag) { return tag.type != 0; }
EXPORT(Boolean, CMTagHasCategory, Tag tag, uint32_t category) { return tag.type && tag.category == category; }
EXPORT(Boolean, CMTagHasSInt64Value, Tag tag) { return tag.type == TagSInt64; }
EXPORT(int64_t, CMTagGetSInt64Value, Tag tag) { return tag.type == TagSInt64 ? (int64_t)tag.value : 0; }
EXPORT(Boolean, CMTagHasFloat64Value, Tag tag) { return tag.type == TagFloat64; }
EXPORT(double, CMTagGetFloat64Value, Tag tag) { union { uint64_t bits; double value; } u = {tag.value}; return tag.type == TagFloat64 ? u.value : 0; }
EXPORT(Boolean, CMTagHasOSTypeValue, Tag tag) { return tag.type == TagOSType; }
EXPORT(uint32_t, CMTagGetOSTypeValue, Tag tag) { return tag.type == TagOSType ? (uint32_t)tag.value : 0; }
EXPORT(Boolean, CMTagHasFlagsValue, Tag tag) { return tag.type == TagFlags; }
EXPORT(uint64_t, CMTagGetFlagsValue, Tag tag) { return tag.type == TagFlags ? tag.value : 0; }
EXPORT(Tag, CMTagMakeWithSInt64Value, uint32_t category, int64_t value) { return (Tag){category, TagSInt64, (uint64_t)value}; }
EXPORT(Tag, CMTagMakeWithFloat64Value, uint32_t category, double value) { union { double value; uint64_t bits; } u = {value}; return (Tag){category, TagFloat64, u.bits}; }
EXPORT(Tag, CMTagMakeWithOSTypeValue, uint32_t category, uint32_t value) { return (Tag){category, TagOSType, value}; }
EXPORT(Tag, CMTagMakeWithFlagsValue, uint32_t category, uint64_t value) { return (Tag){category, TagFlags, value}; }
EXPORT(OSStatus, CMVideoFormatDescriptionCopyTagCollectionArray, const void *format, CFArrayRef *collections) { if (collections) *collections = NULL; return -12718; }

// MARK: Health

// The published bounds of the two questionnaires.
static const NSInteger kGAD7[] = {0, 5, 10, 15, 22}, kPHQ9[] = {0, 5, 10, 15, 20, 28};
EXPORT(NSInteger, HKMinimumScoreForGAD7AssessmentRisk, NSInteger risk) { return risk >= 1 && risk <= 4 ? kGAD7[risk - 1] : 0; }
EXPORT(NSInteger, HKMaximumScoreForGAD7AssessmentRisk, NSInteger risk) { return risk >= 1 && risk <= 4 ? kGAD7[risk] - 1 : 21; }
EXPORT(NSInteger, HKMinimumScoreForPHQ9AssessmentRisk, NSInteger risk) { return risk >= 1 && risk <= 5 ? kPHQ9[risk - 1] : 0; }
EXPORT(NSInteger, HKMaximumScoreForPHQ9AssessmentRisk, NSInteger risk) { return risk >= 1 && risk <= 5 ? kPHQ9[risk] - 1 : 27; }
EXPORT(NSNumber *, HKStateOfMindValenceClassificationForValence, double valence) {
    if (valence < -1 || valence > 1) return nil;
    return @(MIN(6, (NSInteger)floor((valence + 1) * 3.5)) + 1);
}
EXPORT(NSNumber *, HKAppleSleepingBreathingDisturbancesClassificationForQuantity, id quantity) { return nil; }

// MARK: Game controllers

EXPORT(NSString *, GCInputBackLeftButton, NSInteger position) { return position ? [NSString stringWithFormat:@"Back Left Button %ld", (long)position] : @"Back Left Button 0"; }
EXPORT(NSString *, GCInputBackRightButton, NSInteger position) { return position ? [NSString stringWithFormat:@"Back Right Button %ld", (long)position] : @"Back Right Button 0"; }
EXPORT(NSString *, GCInputArcadeButtonName, NSInteger row, NSInteger column) { return [NSString stringWithFormat:@"Arcade Button %ld, %ld", (long)row, (long)column]; }
EXPORT(NSString *, NSStringFromGCPoint2, float x, float y) { return [NSString stringWithFormat:@"{%g, %g}", x, y]; }

// MARK: JavaScript's whole numbers of any size

// Only apps that have JavaScriptCore call these; the rest need not load it.
#define LAZY(name) extern __typeof__(name) name __attribute__((weak_import));
LAZY(JSContextGetGlobalObject) LAZY(JSEvaluateScript) LAZY(JSObjectCallAsFunction) LAZY(JSObjectGetProperty) LAZY(JSStringCreateWithUTF8CString) LAZY(JSStringGetUTF8CString) LAZY(JSStringRelease) LAZY(JSValueIsNumber) LAZY(JSValueMakeNumber) LAZY(JSValueMakeString) LAZY(JSValueToBoolean) LAZY(JSValueToNumber) LAZY(JSValueToObject) LAZY(JSValueToStringCopy)

static JSValueRef bigInt(JSContextRef context, JSValueRef argument, JSValueRef *exception) {
    JSStringRef name = JSStringCreateWithUTF8CString("BigInt");
    JSValueRef function = JSObjectGetProperty(context, JSContextGetGlobalObject(context), name, exception);
    JSStringRelease(name);
    return JSObjectCallAsFunction(context, JSValueToObject(context, function, exception), NULL, 1, &argument, exception);
}
static JSValueRef bigIntOf(JSContextRef context, const char *text, JSValueRef *exception) {
    JSStringRef string = JSStringCreateWithUTF8CString(text);
    JSValueRef made = bigInt(context, JSValueMakeString(context, string), exception);
    JSStringRelease(string);
    return made;
}
EXPORT(JSValueRef, JSBigIntCreateWithInt64, JSContextRef context, int64_t value, JSValueRef *exception) {
    char text[32];
    snprintf(text, sizeof text, "%lld", value);
    return bigIntOf(context, text, exception);
}
EXPORT(JSValueRef, JSBigIntCreateWithUInt64, JSContextRef context, uint64_t value, JSValueRef *exception) {
    char text[32];
    snprintf(text, sizeof text, "%llu", value);
    return bigIntOf(context, text, exception);
}
EXPORT(JSValueRef, JSBigIntCreateWithDouble, JSContextRef context, double value, JSValueRef *exception) { return bigInt(context, JSValueMakeNumber(context, value), exception); }
EXPORT(JSValueRef, JSBigIntCreateWithString, JSContextRef context, JSStringRef string, JSValueRef *exception) { return bigInt(context, JSValueMakeString(context, string), exception); }
static bool wholeText(JSContextRef context, JSValueRef value, char *text, size_t size, JSValueRef *exception) {
    JSStringRef string = JSValueToStringCopy(context, value, exception);
    if (!string) return false;
    JSStringGetUTF8CString(string, text, size);
    JSStringRelease(string);
    return true;
}
EXPORT(int64_t, JSValueToInt64, JSContextRef context, JSValueRef value, JSValueRef *exception) {
    char text[128];
    if (JSValueIsNumber(context, value)) { double number = JSValueToNumber(context, value, exception); return isfinite(number) ? (int64_t)number : 0; }
    return wholeText(context, value, text, sizeof text, exception) ? strtoll(text, NULL, 10) : 0;
}
EXPORT(uint64_t, JSValueToUInt64, JSContextRef context, JSValueRef value, JSValueRef *exception) {
    char text[128];
    if (JSValueIsNumber(context, value)) { double number = JSValueToNumber(context, value, exception); return isfinite(number) ? (uint64_t)number : 0; }
    return wholeText(context, value, text, sizeof text, exception) ? strtoull(text, NULL, 10) : 0;
}
EXPORT(int32_t, JSValueToInt32, JSContextRef context, JSValueRef value, JSValueRef *exception) { return (int32_t)e_JSValueToInt64(context, value, exception); }
EXPORT(uint32_t, JSValueToUInt32, JSContextRef context, JSValueRef value, JSValueRef *exception) { return (uint32_t)e_JSValueToInt64(context, value, exception); }
EXPORT(bool, JSValueIsBigInt, JSContextRef context, JSValueRef value) {
    // The type function of iOS 16 calls it undefined or an object; `typeof` knows.
    JSStringRef script = JSStringCreateWithUTF8CString("(v) => typeof v === 'bigint'");
    JSObjectRef test = JSValueToObject(context, JSEvaluateScript(context, script, NULL, NULL, 0, NULL), NULL);
    JSStringRelease(script);
    return test && JSValueToBoolean(context, JSObjectCallAsFunction(context, test, NULL, 1, &value, NULL));
}
// kJSRelationConditionUndefined, Equal, GreaterThan, LessThan
static uint32_t compared(double left, double right) { return left != left || right != right ? 0 : left == right ? 1 : left > right ? 2 : 3; }
EXPORT(uint32_t, JSValueCompareInt64, JSContextRef context, JSValueRef left, int64_t right, JSValueRef *exception) {
    if (JSValueIsNumber(context, left)) return compared(JSValueToNumber(context, left, exception), (double)right);
    int64_t value = e_JSValueToInt64(context, left, exception);
    return value == right ? 1 : value > right ? 2 : 3;
}
EXPORT(uint32_t, JSValueCompareUInt64, JSContextRef context, JSValueRef left, uint64_t right, JSValueRef *exception) {
    if (JSValueIsNumber(context, left)) return compared(JSValueToNumber(context, left, exception), (double)right);
    uint64_t value = e_JSValueToUInt64(context, left, exception);
    return value == right ? 1 : value > right ? 2 : 3;
}
EXPORT(uint32_t, JSValueCompareDouble, JSContextRef context, JSValueRef left, double right, JSValueRef *exception) { return compared(JSValueToNumber(context, left, exception), right); }
