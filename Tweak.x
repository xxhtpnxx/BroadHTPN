// BroadHTPN - Ban phim "noi mem toi" (dark neumorphism)
// iOS 15-16, rootless (Dopamine). Build bang Theos.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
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
static const void *kBusyKey  = &kBusyKey;

static BOOL KeyIsPressed(UIView *v) {
    // Doc state an toan: neu iOS khong co selector nay thi coi nhu khong nhan
    if (![v respondsToSelector:@selector(state)]) return NO;
    NSInteger st = ((NSInteger (*)(id, SEL))objc_msgSend)(v, @selector(state));
    return st == KB_STATE_ACTIVE;
}

static void NeuStyleKey(UIView *v, BOOL pressed, BOOL animated) {
    if (!v.window || CGRectIsEmpty(v.bounds)) return;

    // Chong vong lap layout (nguyen nhan gay do/nhay)
    if (objc_getAssociatedObject(v, kBusyKey)) return;
    objc_setAssociatedObject(v, kBusyKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    CALayer *face  = objc_getAssociatedObject(v, kFaceKey);
    CALayer *light = objc_getAssociatedObject(v, kLightKey);

    [CATransaction begin];
    [CATransaction setDisableActions:!animated];
    [CATransaction setAnimationDuration:0.08];

    if (!face) {
        light = [CALayer layer];
        face  = [CALayer layer];
        light.zPosition = -2;
        face.zPosition  = -1;
        [v.layer insertSublayer:light atIndex:0];
        [v.layer insertSublayer:face above:light];
        objc_setAssociatedObject(v, kFaceKey,  face,  OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kLightKey, light, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    CGRect r = CGRectInset(v.bounds, kInsetX, kInsetY);
    CGFloat off  = pressed ? 1.0 : kOffset;
    CGFloat blur = pressed ? 2.0 : kBlur;

    if (!CGRectEqualToRect(face.frame, r)) {
        for (CALayer *l in @[light, face]) {
            l.frame = r;
            l.cornerRadius = kRadius;
            l.shadowOpacity = 1.0;
            l.shadowPath = [UIBezierPath bezierPathWithRoundedRect:l.bounds cornerRadius:kRadius].CGPath;
        }
    }

    light.backgroundColor = HEX(NEU_BG).CGColor;
    light.shadowColor     = HEX(NEU_LIGHT).CGColor;
    light.shadowOffset    = CGSizeMake(-off, -off);
    light.shadowRadius    = blur / 2.0;

    face.backgroundColor  = HEX(pressed ? NEU_PRESSED : NEU_BG).CGColor;
    face.shadowColor      = HEX(NEU_DARK).CGColor;
    face.shadowOffset     = CGSizeMake(off, off);
    face.shadowRadius     = blur / 2.0;

    [CATransaction commit];

    objc_setAssociatedObject(v, kBusyKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

#pragma mark - Phim

%hook UIKBKeyView

- (void)didMoveToWindow {
    %orig;
    NeuStyleKey(self, NO, NO);
}

- (void)layoutSubviews {
    %orig;
    NeuStyleKey(self, KeyIsPressed(self), NO);
}

%end

#pragma mark - Nen ban phim

static const void *kBgDoneKey = &kBgDoneKey;

%group Backdrop
%hook UIKBInputBackdropView
- (void)layoutSubviews {
    %orig;
    UIView *v = (UIView *)self;
    if (objc_getAssociatedObject(v, kBgDoneKey)) return;
    objc_setAssociatedObject(v, kBgDoneKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    v.backgroundColor = HEX(NEU_BG);
}
%end
%end

// Hook setState: thu cong, chi khi iOS co method nay
static void (*orig_setState)(id, SEL, NSInteger);
static void neu_setState(id self, SEL _cmd, NSInteger st) {
    orig_setState(self, _cmd, st);
    NeuStyleKey((UIView *)self, st == KB_STATE_ACTIVE, YES);
}

%ctor {
    %init;
    Class kv = objc_getClass("UIKBKeyView");
    if (kv && class_getInstanceMethod(kv, @selector(setState:)))
        MSHookMessageEx(kv, @selector(setState:), (IMP)neu_setState, (IMP *)&orig_setState);
    if (objc_getClass("UIKBInputBackdropView")) %init(Backdrop);
}
