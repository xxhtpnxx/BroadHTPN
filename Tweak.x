// BroadHTPN - Ban phim "noi mem toi" (dark neumorphism)
// iOS 15-16, rootless (Dopamine). Build bang Theos.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <substrate.h>

#pragma mark - Tuy chinh (sua o day)

#define NEU_BG        0x2B2E35   // mau nen ban phim + mat phim
#define NEU_PRESSED   0x25282E   // mat phim khi nhan
#define NEU_DARK      0x1B1D21   // bong toi (goc duoi phai)
#define NEU_LIGHT     0x3B3F49   // bong sang (goc tren trai)

static const CGFloat kRadius  = 8.0;  // bo goc phim
static const CGFloat kOffset  = 4.0;  // do lech bong
static const CGFloat kBlur    = 7.0;  // do nhoe bong
static const CGFloat kInsetX  = 3.0;  // thu mat phim vao trong (ngang)
static const CGFloat kInsetY  = 5.0;  // thu mat phim vao trong (doc)

// Gia tri state cua UIKBKeyView khi phim dang duoc nhan.
// Thuong la 4 tren iOS 15-16; neu hieu ung nhan khong chay, kiem tra lai bang FLEX.
#define KB_STATE_ACTIVE 4

#pragma mark - Private headers

@interface UIKBKeyView : UIView
@property (nonatomic) int state;
@end

@interface UIKBRenderConfig : NSObject
- (BOOL)lightKeyboard;
@end

#pragma mark - Helpers

static UIColor *HEX(uint32_t h) {
    return [UIColor colorWithRed:((h >> 16) & 0xFF) / 255.0
                           green:((h >> 8) & 0xFF) / 255.0
                            blue:(h & 0xFF) / 255.0
                           alpha:1.0];
}

static const void *kFaceKey  = &kFaceKey;
static const void *kLightKey = &kLightKey;

static void NeuStyleKey(UIKBKeyView *v, BOOL pressed, BOOL animated) {
    if (CGRectIsEmpty(v.bounds)) return;

    CALayer *face  = objc_getAssociatedObject(v, kFaceKey);
    CALayer *light = objc_getAssociatedObject(v, kLightKey);

    if (!face) {
        light = [CALayer layer];
        face  = [CALayer layer];
        // Dat duoi cung de chu/ky hieu cua phim van nam tren
        [v.layer insertSublayer:light atIndex:0];
        [v.layer insertSublayer:face above:light];
        objc_setAssociatedObject(v, kFaceKey,  face,  OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kLightKey, light, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        v.layer.masksToBounds = NO;
        v.clipsToBounds = NO;
    }

    CGRect r = CGRectInset(v.bounds, kInsetX, kInsetY);
    CGFloat off  = pressed ? 1.0 : kOffset;
    CGFloat blur = pressed ? 2.0 : kBlur;

    [CATransaction begin];
    [CATransaction setDisableActions:!animated];
    [CATransaction setAnimationDuration:0.08];

    for (CALayer *l in @[light, face]) {
        l.frame = r;
        l.cornerRadius = kRadius;
        l.shadowOpacity = 1.0;
        l.shadowRadius = blur / 2.0;
        l.shadowPath = [UIBezierPath bezierPathWithRoundedRect:l.bounds cornerRadius:kRadius].CGPath;
    }

    light.backgroundColor = HEX(NEU_BG).CGColor;
    light.shadowColor     = HEX(NEU_LIGHT).CGColor;
    light.shadowOffset    = CGSizeMake(-off, -off);

    face.backgroundColor  = HEX(pressed ? NEU_PRESSED : NEU_BG).CGColor;
    face.shadowColor      = HEX(NEU_DARK).CGColor;
    face.shadowOffset     = CGSizeMake(off, off);

    [CATransaction commit];
}

#pragma mark - Phim

%hook UIKBKeyView

- (void)layoutSubviews {
    %orig;
    NeuStyleKey(self, self.state == KB_STATE_ACTIVE, NO);
}

- (void)setState:(int)state {
    %orig;
    NeuStyleKey(self, state == KB_STATE_ACTIVE, YES);
}

%end

#pragma mark - Ep ban phim render kieu toi (chu mau sang)

%hook UIKBRenderConfig
- (BOOL)lightKeyboard { return NO; }
%end

#pragma mark - Nen ban phim

static void NeuStyleBackdrop(UIView *v) {
    v.backgroundColor = HEX(NEU_BG);
    for (UIView *sub in v.subviews) sub.hidden = YES; // an lop blur mac dinh
}

%group Backdrop
%hook UIKBInputBackdropView
- (void)layoutSubviews { %orig; NeuStyleBackdrop((UIView *)self); }
%end
%end

%group Dock
%hook UIKeyboardDockView
- (void)layoutSubviews { %orig; NeuStyleBackdrop((UIView *)self); }
%end
%end

#pragma mark - Bo mat phim goc (de mat phim noi cua minh hien ra)

static id (*orig_bgGradient)(id, SEL);
static id (*orig_layeredBgGradient)(id, SEL);
static id neu_nilGradient(id self, SEL _cmd) { return nil; }

static void HookIfExists(Class c, SEL s, IMP imp, IMP *orig) {
    if (c && class_getInstanceMethod(c, s)) MSHookMessageEx(c, s, imp, orig);
}

%ctor {
    %init;
    if (objc_getClass("UIKBInputBackdropView")) %init(Backdrop);
    if (objc_getClass("UIKeyboardDockView"))    %init(Dock);

    Class traits = objc_getClass("UIKBRenderTraits");
    HookIfExists(traits, @selector(backgroundGradient),
                 (IMP)neu_nilGradient, (IMP *)&orig_bgGradient);
    HookIfExists(traits, @selector(layeredBackgroundGradient),
                 (IMP)neu_nilGradient, (IMP *)&orig_layeredBgGradient);
}
