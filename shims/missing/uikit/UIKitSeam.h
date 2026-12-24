// Hand-written declarations for UIKitSwift.swift and stub/TraitStub.swift. Module UIKit is what those declare, so
// the SDK's UIKit cannot be imported (same approach as shims/trait-storage/Traits.h).
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, UIUserInterfaceStyle) {
    UIUserInterfaceStyleUnspecified = 0, UIUserInterfaceStyleLight = 1, UIUserInterfaceStyleDark = 2
};
typedef NS_ENUM(NSInteger, UIUserInterfaceSizeClass) {
    UIUserInterfaceSizeClassUnspecified = 0, UIUserInterfaceSizeClassCompact = 1, UIUserInterfaceSizeClassRegular = 2
};

@interface UITraitCollection : NSObject
+ (instancetype)traitCollectionWithUserInterfaceStyle:(UIUserInterfaceStyle)style;
+ (instancetype)traitCollectionWithHorizontalSizeClass:(UIUserInterfaceSizeClass)size;
+ (instancetype)traitCollectionWithVerticalSizeClass:(UIUserInterfaceSizeClass)size;
+ (instancetype)traitCollectionWithTraitsFromCollections:(NSArray<UITraitCollection *> *)collections;
@end
@protocol UITraitEnvironment <NSObject>
@property (nonatomic, readonly) UITraitCollection *traitCollection;
@end
@protocol UITraitChangeRegistration <NSObject>
@end

@interface UIImage : NSObject
@end
// The registrations on these four are installed by shims/mobile/TraitObserver.m.
#define ENCORE_OBSERVES \
    - (id)registerForTraitChanges:(NSArray *)traits withHandler:(void (^)(id, UITraitCollection *))handler NS_SWIFT_NAME(encoreRegister(_:handler:)); \
    - (id)registerForTraitChanges:(NSArray *)traits withTarget:(id)target action:(SEL)action NS_SWIFT_NAME(encoreRegister(_:target:action:)); \
    - (void)unregisterForTraitChanges:(id)registration NS_SWIFT_NAME(encoreUnregister(_:));
@interface UIView : NSObject <UITraitEnvironment>
ENCORE_OBSERVES
@end
@interface UIWindowScene : NSObject <UITraitEnvironment>
ENCORE_OBSERVES
@end
@interface NSTextAttachment : NSObject
@end

@interface UIViewController : NSObject <UITraitEnvironment>
ENCORE_OBSERVES
@end
@interface UIPresentationController : NSObject <UITraitEnvironment>
ENCORE_OBSERVES
@property (nonatomic, copy, nullable) UITraitCollection *overrideTraitCollection;
@end

typedef NSString *UIActionIdentifier NS_EXTENSIBLE_STRING_ENUM;
typedef NS_OPTIONS(NSUInteger, UIMenuElementAttributes) {
    UIMenuElementAttributesDisabled = 1 << 0, UIMenuElementAttributesDestructive = 1 << 1,
    UIMenuElementAttributesHidden = 1 << 2
};
typedef NS_ENUM(NSInteger, UIMenuElementState) {
    UIMenuElementStateOff, UIMenuElementStateOn, UIMenuElementStateMixed
};
@interface UIMenuElement : NSObject
@end
@interface UIMenu : UIMenuElement
@end
@class UIAction;
typedef void (^UIActionHandler)(__kindof UIAction *action);
@interface UIAction : UIMenuElement
+ (instancetype)actionWithTitle:(NSString *)title image:(nullable UIImage *)image
                     identifier:(nullable UIActionIdentifier)identifier handler:(UIActionHandler)handler;
@property (nonatomic, copy, nullable) NSString *subtitle;
@property (nonatomic, copy, nullable) NSString *discoverabilityTitle;
@property (nonatomic) UIMenuElementAttributes attributes;
@property (nonatomic) UIMenuElementState state;
@end

// Classes this library defines itself (UIKitClasses.m).
typedef NS_ENUM(NSInteger, UICornerCurve) { UICornerCurveAutomatic, UICornerCurveCircular, UICornerCurveContinuous };
typedef NS_OPTIONS(NSUInteger, UIRectCorner) { UIRectCornerTopLeft = 1, UIRectCornerTopRight = 2, UIRectCornerBottomLeft = 4, UIRectCornerBottomRight = 8, UIRectCornerAllCorners = ~0UL };
typedef struct { CGFloat top, left, bottom, right; } UIEdgeInsets;
@interface UIBezierPath : NSObject
@end
__attribute__((objc_runtime_name("UIShape")))
@interface EncoreShape : NSObject
+ (EncoreShape *)circleShape;
+ (EncoreShape *)rectShape;
+ (EncoreShape *)capsuleShape;
+ (EncoreShape *)rectShapeWithCornerRadius:(CGFloat)radius NS_SWIFT_NAME(rounded(_:));
+ (EncoreShape *)fixedRectShapeWithRect:(CGRect)rect cornerRadius:(CGFloat)radius NS_SWIFT_NAME(fixed(_:_:));
+ (EncoreShape *)shapeWithBezierPath:(id)path NS_SWIFT_NAME(path(_:));
- (BOOL)isSameShape:(EncoreShape *)other NS_SWIFT_NAME(isSame(_:));
- (EncoreShape *)shapeByApplyingInset:(CGFloat)amount NS_SWIFT_NAME(inset(_:));
@end
@interface UIHoverStyle : NSObject
+ (instancetype)styleWithEffect:(nullable id)effect shape:(nullable id)shape NS_SWIFT_NAME(init(encoreEffect:shape:));
@property (nonatomic, nullable) id shape NS_SWIFT_NAME(encoreShape);
@end
@interface UITextItemMenuPreview : NSObject
+ (instancetype)defaultPreview NS_SWIFT_NAME(init(encoreDefault:));
- (instancetype)initWithView:(UIView *)view NS_SWIFT_NAME(init(encoreView:));
@end
@interface UITextItemMenuConfiguration : NSObject
+ (instancetype)configurationWithPreview:(nullable UITextItemMenuPreview *)preview menu:(UIMenu *)menu
    NS_SWIFT_NAME(init(encorePreview:menu:));
@end
@interface UIZoomTransitionSourceViewProviderContext : NSObject
@end
@interface UIZoomTransitionAlignmentRectContext : NSObject
@end
@interface UIZoomTransitionOptions : NSObject
@property (nonatomic, copy, nullable) CGRect (^alignmentRectProvider)(id context) NS_SWIFT_NAME(encoreAlignmentRect);
@end
@interface UIViewControllerTransition : NSObject
+ (instancetype)crossDissolveTransition NS_SWIFT_NAME(encoreCrossDissolve());
+ (instancetype)zoomWithOptions:(nullable UIZoomTransitionOptions *)options
             sourceViewProvider:(UIView *_Nullable (^)(UIZoomTransitionSourceViewProviderContext *))provider
    NS_SWIFT_NAME(encoreZoom(_:provider:));
@end

// iOS 17 UITextItem; iOS 16 never creates one.
@interface UITextItem : NSObject
@property (nonatomic, readonly) NSInteger contentType;
@property (nonatomic, readonly, nullable) NSURL *link;
@property (nonatomic, readonly, nullable) NSTextAttachment *textAttachment;
@property (nonatomic, readonly, nullable) NSString *tagIdentifier;
@end

NS_ASSUME_NONNULL_END
