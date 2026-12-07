// BroadHTPN 0.2 - Ban phim kieu may danh chu co (typewriter)
// iOS 15-16, rootless (Dopamine). Build bang Theos.
//
// Cach lam: ve mot lop "phim may danh chu" PHU LEN tren moi phim goc
// (khong sua phan ve cua iOS de tranh do/treo nhu ban 0.1.0).

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <substrate.h>

#pragma mark - Tuy chinh

#define TW_BG          0x141416   // nen ban phim
#define TW_BASE_TOP    0x2A2A2E   // than phim (chieu sau)
#define TW_BASE_BOT    0x050506
#define TW_RING_TOP    0xD9D9DC   // vien kim loai (tren)
#define TW_RING_BOT    0x3C3C40   // vien kim loai (duoi)
#define TW_FACE_TOP    0x34343A   // mat phim (tren)
#define TW_FACE_BOT    0x121214   // mat phim (duoi)
#define TW_DEL_TOP     0x8A1B2E   // phim xoa (tren)
#define TW_DEL_BOT     0x4C0A16   // phim xoa (duoi)
#define TW_TEXT        0xECE6D6   // mau chu (trang nga)

static NSString *const kFontName = @"Georgia";   // font co chan (serif)
static const CGFloat kInset      = 2.0;          // khoang cach giua cac phim
static const CGFloat kRing       = 2.5;          // do day vien kim loai
static const CGFloat kDepth      = 5.0;          // do day than phim
static const CGFloat kPressDown  = 4.0;          // do lun khi nhan (<= kDepth)

// state cua UIKBKeyView khi dang nhan (iOS 15-16 thuong la 4)
#define KB_STATE_ACTIVE 4

#pragma mark - Helpers

static UIColor *HEX(uint32_t h) {
    return [UIColor colorWithRed:((h >> 16) & 0xFF) / 255.0
                           green:((h >> 8) & 0xFF) / 255.0
                            blue:(h & 0xFF) / 255.0
                           alpha:1.0];
}

static id SafeObj(id obj, SEL sel) {
    if (!obj || ![obj respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, sel);
}

static NSString *SafeStr(id obj, SEL sel) {
    id r = SafeObj(obj, sel);
    return [r isKindOfClass:[NSString class]] ? r : nil;
}

typedef NS_ENUM(NSInteger, TWKind) {
    TWKindSkip = 0,
    TWKindLetter,
    TWKindShift,
    TWKindDelete,
    TWKindReturn,
    TWKindSpace,
    TWKindMore,     // 123 / ABC
    TWKindEmoji,
    TWKindOther,    // phim chuc nang khac, giu chu goc
};

static TWKind KindForKey(UIView *v, NSString **outLabel) {
    id tree = SafeObj(v, @selector(key));
    NSString *name = [SafeStr(tree, @selector(name)) lowercaseString] ?: @"";
    NSString *disp = SafeStr(tree, @selector(displayString)) ?: @"";
    *outLabel = disp;

    if ([name containsString:@"delete"])  return TWKindDelete;
    if ([name containsString:@"shift"])   return TWKindShift;
    if ([name containsString:@"return"])  return TWKindReturn;
    if ([name containsString:@"space"])   return TWKindSpace;
    if ([name containsString:@"emoji"])   return TWKindEmoji;
    if ([name containsString:@"more"] || [name containsString:@"numeric"]
        || [name containsString:@"alphabetic"]) return TWKindMore;
    if ([name containsString:@"international"] || [name containsString:@"dictation"])
        return TWKindSkip;

    if (disp.length > 0 && disp.length <= 2) return TWKindLetter;
    if (disp.length > 0) return TWKindOther;
    return TWKindSkip;
}

static UIImage *SymbolImage(NSString *symbol, CGFloat pt, UIColor *color) {
    UIImageSymbolConfiguration *cfg =
        [UIImageSymbolConfiguration configurationWithPointSize:pt weight:UIImageSymbolWeightMedium];
    UIImage *img = [[UIImage systemImageNamed:symbol withConfiguration:cfg]
                    imageWithTintColor:color renderingMode:UIImageRenderingModeAlwaysOriginal];
    if (!img) return nil;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:img.size];
    UIImage *out = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [img drawAtPoint:CGPointZero];
    }];
    return out;
}

#pragma mark - Lop phim may danh chu

@interface TWKeyLayer : CALayer
@property (nonatomic, strong) CALayer *shadowL;
@property (nonatomic, strong) CAGradientLayer *base;
@property (nonatomic, strong) CAGradientLayer *gloss;
@property (nonatomic, strong) CAGradientLayer *ring;
@property (nonatomic, strong) CAGradientLayer *face;
@property (nonatomic, strong) CATextLayer *text;
@property (nonatomic, strong) CALayer *icon;
@property (nonatomic, assign) TWKind kind;
@property (nonatomic, copy) NSString *label;
@property (nonatomic, assign) CGRect lastBounds;
@property (nonatomic, assign) BOOL pressed;
@end

@implementation TWKeyLayer
- (instancetype)init {
    if ((self = [super init])) {
        CGFloat scale = UIScreen.mainScreen.scale;
        self.contentsScale = scale;

        _shadowL = [CALayer layer];
        _shadowL.shadowColor = UIColor.blackColor.CGColor;
        _shadowL.shadowOpacity = 0.85;

        _base = [CAGradientLayer layer];
        _base.masksToBounds = YES;
        _base.colors = @[(id)HEX(TW_BASE_TOP).CGColor, (id)HEX(TW_BASE_BOT).CGColor];

        _ring = [CAGradientLayer layer];
        _ring.masksToBounds = YES;

        _face = [CAGradientLayer layer];
        _face.masksToBounds = YES;
        _face.borderWidth = 0.75;
        _face.borderColor = [UIColor colorWithWhite:0 alpha:0.7].CGColor;

        // vet sang hinh elip o nua tren mat phim
        _gloss = [CAGradientLayer layer];
        _gloss.colors = @[(id)[UIColor colorWithWhite:1 alpha:0.22].CGColor,
                          (id)[UIColor colorWithWhite:1 alpha:0.0].CGColor];

        _text = [CATextLayer layer];
        _text.contentsScale = scale;
        _text.alignmentMode = kCAAlignmentCenter;
        _text.foregroundColor = HEX(TW_TEXT).CGColor;
        _text.font = (__bridge CFTypeRef)kFontName;

        _icon = [CALayer layer];
        _icon.contentsScale = scale;
        _icon.contentsGravity = kCAGravityCenter;

        [self addSublayer:_shadowL];
        [self addSublayer:_base];
        [self addSublayer:_ring];
        [self addSublayer:_face];
        [self addSublayer:_gloss];
        [self addSublayer:_text];
        [self addSublayer:_icon];
    }
    return self;
}

- (void)applyKind:(TWKind)kind label:(NSString *)label bounds:(CGRect)b pressed:(BOOL)pressed {
    BOOL sameShape = (kind == _kind && CGRectEqualToRect(b, _lastBounds));
    BOOL sameLabel = (label == _label || [label isEqualToString:_label]);
    if (sameShape && sameLabel && pressed == _pressed) return;

    _kind = kind; _label = [label copy]; _lastBounds = b; _pressed = pressed;
    self.frame = b;

    // Hinh dang: tron cho phim chu, vien thuoc cho phim rong
    CGRect area = CGRectInset(CGRectMake(0, 0, b.size.width, b.size.height), kInset, kInset);
    area.size.height -= kDepth;   // chua cho cho than phim ben duoi
    CGRect shape = area;
    BOOL round = (area.size.width <= area.size.height * 1.25);
    if (round) {
        CGFloat d = MIN(area.size.width, area.size.height);
        shape = CGRectMake(CGRectGetMidX(area) - d / 2, CGRectGetMidY(area) - d / 2, d, d);
    }
    CGFloat radius = MIN(shape.size.width, shape.size.height) / 2.0;
    CGFloat down = pressed ? kPressDown : 0;
    CGRect moved = CGRectOffset(shape, 0, down);

    CGRect baseR = CGRectOffset(shape, 0, kDepth);
    _shadowL.frame = baseR;
    _shadowL.shadowPath = [UIBezierPath bezierPathWithRoundedRect:_shadowL.bounds cornerRadius:radius].CGPath;
    _shadowL.shadowOffset = CGSizeMake(0, pressed ? 1.5 : 5.0);
    _shadowL.shadowRadius = pressed ? 2.0 : 5.0;
    _shadowL.shadowOpacity = pressed ? 0.7 : 0.95;

    _base.frame = baseR;
    _base.cornerRadius = radius;

    _ring.frame = moved;
    _ring.cornerRadius = radius;
    _ring.colors = @[(id)HEX(TW_RING_TOP).CGColor, (id)HEX(TW_RING_BOT).CGColor];

    CGRect faceR = CGRectInset(moved, kRing, kRing);
    _face.frame = faceR;
    _face.cornerRadius = radius - kRing;
    BOOL del = (kind == TWKindDelete);
    _face.colors = @[(id)HEX(del ? TW_DEL_TOP : TW_FACE_TOP).CGColor,
                     (id)HEX(del ? TW_DEL_BOT : TW_FACE_BOT).CGColor];
    _face.opacity = pressed ? 0.9 : 1.0;

    CGRect gl = CGRectMake(faceR.origin.x + faceR.size.width * 0.18, faceR.origin.y + 1.5,
                           faceR.size.width * 0.64, faceR.size.height * 0.42);
    _gloss.frame = gl;
    _gloss.cornerRadius = MIN(gl.size.width, gl.size.height) / 2.0;
    _gloss.opacity = pressed ? 0.5 : 1.0;

    // Noi dung
    NSString *sym = nil;
    NSString *txt = nil;
    CGFloat h = faceR.size.height;
    switch (kind) {
        case TWKindShift:  sym = @"shift"; break;
        case TWKindDelete: sym = @"delete.left"; break;
        case TWKindReturn: sym = @"return"; break;
        case TWKindEmoji:  sym = @"face.smiling"; break;
        case TWKindSpace:  break;
        case TWKindMore:   txt = label.length ? label : @"123"; break;
        case TWKindLetter: txt = [label uppercaseString]; break;
        default:           txt = label; break;
    }

    if (sym) {
        _icon.hidden = NO;
        _icon.frame = faceR;
        if (!sameShape || !_icon.contents)
        {
            UIImage *im = SymbolImage(sym, h * 0.42, HEX(TW_TEXT));
            _icon.contents = (__bridge id)im.CGImage;
        }
    } else {
        _icon.hidden = YES;
    }

    if (txt.length) {
        _text.hidden = NO;
        CGFloat fs = (kind == TWKindLetter) ? h * 0.62 : h * 0.40;
        _text.fontSize = fs;
        _text.string = txt;
        UIFont *f = [UIFont fontWithName:kFontName size:fs] ?: [UIFont systemFontOfSize:fs];
        CGFloat lh = f.lineHeight;
        _text.frame = CGRectMake(faceR.origin.x, CGRectGetMidY(faceR) - lh / 2 + 0.5,
                                 faceR.size.width, lh);
    } else {
        _text.hidden = YES;
    }
}
@end

#pragma mark - Gan vao phim

static const void *kTWKey  = &kTWKey;
static const void *kBusy   = &kBusy;

static BOOL KeyIsPressed(UIView *v) {
    if (![v respondsToSelector:@selector(state)]) return NO;
    NSInteger st = ((NSInteger (*)(id, SEL))objc_msgSend)(v, @selector(state));
    return st == KB_STATE_ACTIVE;
}

static void TWStyleKey(UIView *v, BOOL pressed, BOOL animated) {
    if (!v.window || CGRectIsEmpty(v.bounds)) return;
    if (objc_getAssociatedObject(v, kBusy)) return;
    objc_setAssociatedObject(v, kBusy, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    NSString *label = nil;
    TWKind kind = KindForKey(v, &label);
    TWKeyLayer *tw = objc_getAssociatedObject(v, kTWKey);

    [CATransaction begin];
    [CATransaction setDisableActions:!animated];
    [CATransaction setAnimationDuration:0.06];

    if (kind == TWKindSkip) {
        tw.hidden = YES;
    } else {
        if (!tw) {
            tw = [TWKeyLayer layer];
            tw.zPosition = 1000;   // phu len tren phim goc
            [v.layer addSublayer:tw];
            objc_setAssociatedObject(v, kTWKey, tw, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        tw.hidden = NO;
        [tw applyKind:kind label:label bounds:v.bounds pressed:pressed];
    }

    [CATransaction commit];
    objc_setAssociatedObject(v, kBusy, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%hook UIKBKeyView

- (void)didMoveToWindow {
    %orig;
    TWStyleKey((UIView *)self, NO, NO);
}

- (void)layoutSubviews {
    %orig;
    TWStyleKey((UIView *)self, KeyIsPressed((UIView *)self), NO);
}

%end

static void (*orig_setState)(id, SEL, NSInteger);
static void tw_setState(id self, SEL _cmd, NSInteger st) {
    orig_setState(self, _cmd, st);
    TWStyleKey((UIView *)self, st == KB_STATE_ACTIVE, YES);
}

#pragma mark - Nen

static const void *kBgKey = &kBgKey;

static CALayer *MakeBackground(CGRect b) {
    CALayer *root = [CALayer layer];
    root.frame = b;
    root.backgroundColor = HEX(TW_BG).CGColor;
    return root;
}

%group Backdrop
%hook UIKBInputBackdropView
- (void)layoutSubviews {
    %orig;
    UIView *v = (UIView *)self;
    CALayer *bg = objc_getAssociatedObject(v, kBgKey);
    if (bg && CGRectEqualToRect(bg.frame, v.bounds)) return;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [bg removeFromSuperlayer];
    if (!CGRectIsEmpty(v.bounds)) {
        bg = MakeBackground(v.bounds);
        bg.zPosition = 100;   // phu len lop blur, van nam sau cac phim
        [v.layer addSublayer:bg];
        objc_setAssociatedObject(v, kBgKey, bg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [CATransaction commit];
}
%end
%end

%ctor {
    %init;
    Class kv = objc_getClass("UIKBKeyView");
    if (kv && class_getInstanceMethod(kv, @selector(setState:)))
        MSHookMessageEx(kv, @selector(setState:), (IMP)tw_setState, (IMP *)&orig_setState);
    if (objc_getClass("UIKBInputBackdropView")) %init(Backdrop);
}
