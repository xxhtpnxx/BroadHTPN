// BroadHTPN 0.3 - Ban phim kieu may danh chu co (typewriter) + trang cai dat
// iOS 15-16, rootless (Dopamine). Build bang Theos.
//
// Cach lam: ve mot lop "phim may danh chu" PHU LEN tren moi phim goc
// (khong sua phan ve cua iOS de tranh do/treo nhu ban 0.1.0).
// Cai dat doc tu com.htpn.broadhtpn (Cai dat > BroadHTPN).

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <substrate.h>

#define PREFS_ID      @"com.htpn.broadhtpn"
#define PREFS_CHANGED "com.htpn.broadhtpn/changed"

// state cua UIKBKeyView khi dang nhan (iOS 15-16 thuong la 4)
#define KB_STATE_ACTIVE 4

#pragma mark - Cai dat

static BOOL      gEnabled   = YES;
static BOOL      gUppercase = YES;
static BOOL      gGloss     = YES;
static BOOL      gConcave   = YES;   // mat phim lom
static CGFloat   gConcaveAmt = 0.7;  // do lom 0..1
static CGFloat   gKeyScale  = 1.0;   // kich thuoc phim 0.6..1
static CGFloat   gRoundD    = 0;     // duong kinh chung cho phim tron (tinh theo keyplane)
static UIColor  *gBG, *gFaceTop, *gFaceBot, *gRingTop, *gRingBot, *gBase, *gDelTop, *gDelBot, *gText;
static NSString *gFont      = @"Georgia";
static CGFloat   gTextScale = 0.62;  // co chu so voi mat phim
static CGFloat   gInset     = 2.0;   // khoang cach giua cac phim
static CGFloat   gRing      = 2.5;   // do day vien kim loai
static CGFloat   gDepth     = 3.0;   // do day than phim
static CGFloat   gPress     = 4.0;   // do lun khi nhan
static CGFloat   gShadow    = 0.95;  // do dam bong do
static NSUInteger gGen      = 1;     // tang moi lan doi cai dat -> ve lai

static UIColor *ColorFromHex(NSString *s, NSString *fallback) {
    if (![s isKindOfClass:[NSString class]]) s = fallback;
    NSString *h = [[s stringByReplacingOccurrencesOfString:@"#" withString:@""]
                   stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (h.length != 6) h = [fallback stringByReplacingOccurrencesOfString:@"#" withString:@""];
    unsigned int v = 0;
    [[NSScanner scannerWithString:h] scanHexInt:&v];
    return [UIColor colorWithRed:((v >> 16) & 0xFF) / 255.0
                           green:((v >> 8) & 0xFF) / 255.0
                            blue:(v & 0xFF) / 255.0
                           alpha:1.0];
}

static UIColor *Darker(UIColor *c, CGFloat f) {
    CGFloat r, g, b, a;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) return c;
    return [UIColor colorWithRed:r * f green:g * f blue:b * f alpha:a];
}

static CGFloat NumPref(NSDictionary *d, NSString *k, CGFloat def, CGFloat lo, CGFloat hi) {
    id v = [d objectForKey:k];
    CGFloat x = [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : def;
    return MAX(lo, MIN(hi, x));
}

static BOOL BoolPref(NSDictionary *d, NSString *k, BOOL def) {
    id v = [d objectForKey:k];
    return [v respondsToSelector:@selector(boolValue)] ? [v boolValue] : def;
}

// Ban sao cai dat nam trong thu muc jailbreak: app trong sandbox van doc duoc
#define PREFS_MIRROR @"/var/jb/Library/BroadHTPN/prefs.plist"

static void LoadPrefs(void) {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:PREFS_MIRROR];
    if (![d isKindOfClass:[NSDictionary class]])
        d = [[[NSUserDefaults alloc] initWithSuiteName:PREFS_ID] dictionaryRepresentation];
    gEnabled   = BoolPref(d, @"enabled", YES);
    gUppercase = BoolPref(d, @"uppercase", YES);
    gGloss     = BoolPref(d, @"gloss", YES);
    gConcave   = BoolPref(d, @"concave", YES);
    gConcaveAmt = NumPref(d, @"concaveAmt", 70, 0, 100) / 100.0;
    gKeyScale  = NumPref(d, @"keyScale", 100, 60, 100) / 100.0;

    gBG      = ColorFromHex([d objectForKey:@"bgColor"],   @"#141416");
    gFaceTop = ColorFromHex([d objectForKey:@"faceTop"],   @"#3A3A3F");
    gFaceBot = ColorFromHex([d objectForKey:@"faceBot"],   @"#1E1E21");
    gRingTop = ColorFromHex([d objectForKey:@"ringTop"],   @"#9A9AA0");
    gRingBot = ColorFromHex([d objectForKey:@"ringBot"],   @"#2A2A2D");
    gBase    = ColorFromHex([d objectForKey:@"baseColor"], @"#2A2A2E");
    gDelTop  = ColorFromHex([d objectForKey:@"delTop"],    @"#8E1F33");
    gDelBot  = ColorFromHex([d objectForKey:@"delBot"],    @"#5A0E1D");
    gText    = ColorFromHex([d objectForKey:@"textColor"], @"#ECE6D6");

    NSString *f = [d objectForKey:@"font"];
    gFont = ([f isKindOfClass:[NSString class]] && f.length) ? f : @"Georgia";

    gTextScale = NumPref(d, @"textScale", 56, 30, 90) / 100.0;
    gInset     = NumPref(d, @"inset",     1.2, 0, 8);
    gRing      = NumPref(d, @"ring",      2.0, 0, 6);
    gDepth     = NumPref(d, @"depth",     3.0, 0, 12);
    gPress     = MIN(NumPref(d, @"press", 4.0, 0, 12), gDepth);
    gShadow    = NumPref(d, @"shadow",    0.95, 0, 1);

    gGen++;
}

static void PrefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef i) {
    dispatch_async(dispatch_get_main_queue(), ^{ LoadPrefs(); });
}

#pragma mark - Helpers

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

static TWKind KindForTree(id tree, NSString **outLabel) {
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

static TWKind KindForKey(UIView *v, NSString **outLabel) {
    return KindForTree(SafeObj(v, @selector(key)), outLabel);
}

static UIImage *SymbolImage(NSString *symbol, CGFloat pt, UIColor *color) {
    UIImageSymbolConfiguration *cfg =
        [UIImageSymbolConfiguration configurationWithPointSize:pt weight:UIImageSymbolWeightMedium];
    UIImage *img = [[UIImage systemImageNamed:symbol withConfiguration:cfg]
                    imageWithTintColor:color renderingMode:UIImageRenderingModeAlwaysOriginal];
    if (!img) return nil;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:img.size];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [img drawAtPoint:CGPointZero];
    }];
}

#pragma mark - Lop phim may danh chu

@interface TWKeyLayer : CALayer
@property (nonatomic, strong) CALayer *eraser;
@property (nonatomic, strong) CALayer *shadowL;
@property (nonatomic, strong) CAGradientLayer *base;
@property (nonatomic, strong) CAGradientLayer *ring;
@property (nonatomic, strong) CAGradientLayer *face;
@property (nonatomic, strong) CAGradientLayer *gloss;
@property (nonatomic, strong) CAShapeLayer *inner;
@property (nonatomic, strong) CATextLayer *text;
@property (nonatomic, strong) CALayer *icon;
@property (nonatomic, assign) TWKind kind;
@property (nonatomic, copy) NSString *label;
@property (nonatomic, assign) CGRect lastBounds;
@property (nonatomic, assign) BOOL pressed;
@property (nonatomic, assign) NSUInteger gen;
@property (nonatomic, assign) CGFloat fixedD;
@end

@implementation TWKeyLayer
- (instancetype)init {
    if ((self = [super init])) {
        CGFloat scale = UIScreen.mainScreen.scale;
        self.contentsScale = scale;

        // Lop nen phu kin o phim de che mat phim goc cua iOS
        _eraser = [CALayer layer];

        _shadowL = [CALayer layer];
        _shadowL.shadowColor = UIColor.blackColor.CGColor;

        _base = [CAGradientLayer layer];
        _base.masksToBounds = YES;

        _ring = [CAGradientLayer layer];
        _ring.masksToBounds = YES;

        _face = [CAGradientLayer layer];
        _face.masksToBounds = YES;
        _face.borderWidth = 0.75;
        _face.borderColor = [UIColor colorWithWhite:0 alpha:0.7].CGColor;

        _gloss = [CAGradientLayer layer];
        _gloss.colors = @[(id)[UIColor colorWithWhite:1 alpha:0.22].CGColor,
                          (id)[UIColor colorWithWhite:1 alpha:0.0].CGColor];

        // Bong hat vao trong o mep tren -> cam giac mat phim lom
        _inner = [CAShapeLayer layer];
        _inner.masksToBounds = YES;
        _inner.fillRule = kCAFillRuleEvenOdd;
        _inner.fillColor = UIColor.blackColor.CGColor;
        _inner.shadowColor = UIColor.blackColor.CGColor;

        _text = [CATextLayer layer];
        _text.contentsScale = scale;
        _text.alignmentMode = kCAAlignmentCenter;

        _icon = [CALayer layer];
        _icon.contentsScale = scale;
        _icon.contentsGravity = kCAGravityCenter;

        [self addSublayer:_eraser];
        [self addSublayer:_shadowL];
        [self addSublayer:_base];
        [self addSublayer:_ring];
        [self addSublayer:_face];
        [self addSublayer:_gloss];
        [self addSublayer:_inner];
        [self addSublayer:_text];
        [self addSublayer:_icon];
    }
    return self;
}

- (void)applyKind:(TWKind)kind label:(NSString *)label bounds:(CGRect)b pressed:(BOOL)pressed {
    BOOL sameGen   = (_gen == gGen);
    BOOL sameShape = (sameGen && kind == _kind && CGRectEqualToRect(b, _lastBounds));
    BOOL sameLabel = (label == _label || [label isEqualToString:_label]);
    if (sameShape && sameLabel && pressed == _pressed) return;

    _kind = kind; _label = [label copy]; _lastBounds = b; _pressed = pressed; _gen = gGen;
    self.frame = b;
    _eraser.frame = CGRectMake(0, 0, b.size.width, b.size.height);
    _eraser.backgroundColor = gBG.CGColor;

    // Hinh dang: tron cho phim chu, vien thuoc cho phim rong
    CGRect area = CGRectInset(CGRectMake(0, 0, b.size.width, b.size.height), gInset, gInset);
    area.size.height -= gDepth;   // chua cho cho than phim ben duoi
    if (area.size.height < 4 || area.size.width < 4) { self.hidden = YES; return; }
    self.hidden = NO;

    // Tam cua ca khoi (mat phim + than phim) trung voi tam o phim
    CGFloat cx = b.size.width / 2.0;
    CGFloat cy = (b.size.height - gDepth) / 2.0;

    BOOL isFunc = (kind == TWKindShift || kind == TWKindDelete || kind == TWKindReturn
                   || kind == TWKindSpace || kind == TWKindMore);
    BOOL round = !isFunc && (area.size.width <= area.size.height * 1.35);
    CGRect shape;
    if (round) {
        CGFloat d = MIN(area.size.width, area.size.height);
        if (gRoundD > 0) _fixedD = gRoundD;           // cung co voi cac phim tron khac
        if (_fixedD > 0) d = MIN(d, _fixedD);
        d *= gKeyScale;
        shape = CGRectMake(cx - d / 2, cy - d / 2, d, d);
    } else {
        CGFloat h = area.size.height * gKeyScale;
        CGFloat w = area.size.width - (area.size.height - h);
        shape = CGRectMake(cx - w / 2, cy - h / 2, w, h);
    }
    shape = CGRectIntegral(shape);
    CGFloat radius = MIN(shape.size.width, shape.size.height) / 2.0;
    CGFloat down = pressed ? gPress : 0;
    CGRect moved = CGRectOffset(shape, 0, down);

    CGRect baseR = CGRectOffset(shape, 0, gDepth);
    _shadowL.frame = baseR;
    _shadowL.shadowPath = [UIBezierPath bezierPathWithRoundedRect:_shadowL.bounds cornerRadius:radius].CGPath;
    _shadowL.shadowOffset = CGSizeMake(0, pressed ? 1.5 : 5.0);
    _shadowL.shadowRadius = pressed ? 2.0 : 5.0;
    _shadowL.shadowOpacity = gShadow * (pressed ? 0.75 : 1.0);

    _base.frame = baseR;
    _base.cornerRadius = radius;
    _base.colors = @[(id)gBase.CGColor, (id)Darker(gBase, 0.12).CGColor];
    _base.hidden = (gDepth <= 0);

    _ring.frame = moved;
    _ring.cornerRadius = radius;
    _ring.colors = @[(id)gRingTop.CGColor, (id)gRingBot.CGColor];
    _ring.borderWidth = 0.6;
    _ring.borderColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor;

    CGRect faceR = CGRectInset(moved, gRing, gRing);
    _face.frame = faceR;
    _face.cornerRadius = MAX(0, radius - gRing);
    BOOL del = (kind == TWKindDelete);
    UIColor *fTop = del ? gDelTop : gFaceTop;   // mau sang
    UIColor *fBot = del ? gDelBot : gFaceBot;   // mau toi
    // Lom: toi o tren, sang dan xuong duoi. Loi: nguoc lai.
    CGFloat a = gConcaveAmt;
    _face.colors = gConcave ? @[(id)Darker(fBot, 1.0 - 0.5 * a).CGColor,
                                (id)fBot.CGColor, (id)fTop.CGColor]
                            : @[(id)fTop.CGColor, (id)fBot.CGColor];
    _face.locations = gConcave ? @[@0.0, @0.45, @1.0] : nil;
    _face.borderWidth = 1.0;
    _face.borderColor = [UIColor colorWithWhite:0 alpha:0.75].CGColor;
    _face.opacity = pressed ? 0.9 : 1.0;

    CGFloat fr = MAX(0, radius - gRing);
    if (gConcave) {
        // Vet sang mong o mep duoi ben trong (anh sang hat len long chao)
        CGRect gl = CGRectMake(faceR.origin.x + faceR.size.width * 0.15,
                               CGRectGetMaxY(faceR) - faceR.size.height * 0.38,
                               faceR.size.width * 0.70, faceR.size.height * 0.34);
        _gloss.frame = gl;
        _gloss.colors = @[(id)[UIColor colorWithWhite:1 alpha:0.0].CGColor,
                          (id)[UIColor colorWithWhite:1 alpha:0.04 + 0.14 * a].CGColor];

        _inner.hidden = (a <= 0.01);
        _inner.frame = faceR;
        _inner.cornerRadius = fr;
        UIBezierPath *ip = [UIBezierPath bezierPathWithRect:CGRectInset(_inner.bounds, -20, -20)];
        [ip appendPath:[UIBezierPath bezierPathWithRoundedRect:_inner.bounds cornerRadius:fr]];
        _inner.path = ip.CGPath;
        _inner.shadowPath = ip.CGPath;
        CGFloat k = pressed ? 0.6 : 1.0;
        _inner.shadowOffset = CGSizeMake(0, (1.0 + 3.5 * a) * k);
        _inner.shadowRadius = (1.5 + 3.5 * a) * k;
        _inner.shadowOpacity = 0.3 + 0.65 * a;
    } else {
        CGRect gl = CGRectMake(faceR.origin.x + faceR.size.width * 0.18, faceR.origin.y + 1.5,
                               faceR.size.width * 0.64, faceR.size.height * 0.42);
        _gloss.frame = gl;
        _gloss.colors = @[(id)[UIColor colorWithWhite:1 alpha:0.22].CGColor,
                          (id)[UIColor colorWithWhite:1 alpha:0.0].CGColor];
        _inner.hidden = YES;
    }
    _gloss.cornerRadius = MIN(_gloss.bounds.size.width, _gloss.bounds.size.height) / 2.0;
    _gloss.hidden = !gGloss;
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
        case TWKindLetter: txt = gUppercase ? [label uppercaseString] : label; break;
        default:           txt = label; break;
    }

    if (sym) {
        _icon.hidden = NO;
        _icon.frame = faceR;
        UIImage *im = SymbolImage(sym, h * 0.42, gText);
        _icon.contents = (__bridge id)im.CGImage;
    } else {
        _icon.hidden = YES;
    }

    if (txt.length) {
        _text.hidden = NO;
        CGFloat fs = (kind == TWKindLetter) ? h * gTextScale : h * 0.40;
        UIFont *f = [UIFont fontWithName:gFont size:fs] ?: [UIFont systemFontOfSize:fs];
        _text.font = (__bridge CFTypeRef)f.fontName;
        _text.fontSize = fs;
        _text.foregroundColor = gText.CGColor;
        _text.string = txt;
        CGFloat lh = f.lineHeight;
        // Can giua theo chieu cao chu (in hoa: capHeight, thuong: xHeight)
        BOOL caps = [txt isEqualToString:[txt uppercaseString]];
        CGFloat glyphH = caps ? f.capHeight : f.xHeight;
        CGFloat top = CGRectGetMidY(faceR) - (f.ascender - glyphH / 2.0);
        _text.frame = CGRectMake(faceR.origin.x, top,
                                 faceR.size.width, lh);
    } else {
        _text.hidden = YES;
    }
}
@end

#pragma mark - Gan vao phim

static const CGFloat kPopupMinHeight = 75.0;

// Bo qua: popup, vung luoi emoji, thanh chon nhom emoji (khong phai phim that)
static BOOL ShouldSkipFrame(TWKind kind, CGSize sz) {
    if (sz.height > kPopupMinHeight) return YES;
    if (kind == TWKindEmoji && sz.width > sz.height * 1.6) return YES;
    return NO;
}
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
    TWKind kind = gEnabled ? KindForKey(v, &label) : TWKindSkip;
    // Bong bong phong to khi nhan / popup giu nguyen kieu goc
    if (ShouldSkipFrame(kind, v.bounds.size)) kind = TWKindSkip;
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

#pragma mark - Toan bo hang phim
// iOS ve phan lon phim chu thanh MOT anh tren UIKBKeyplaneView (khong co UIKBKeyView rieng),
// nen ta ve lai tat ca phim tu cay keyplane, dat duoi cac subview (popup, phim dac biet).

static const void *kKPContainer = &kKPContainer;
static const void *kKPLayers    = &kKPLayers;
static const void *kKPSig       = &kKPSig;
static const void *kKPBusy      = &kKPBusy;

static CGRect TreeFrame(id key) {
    if (!key || ![key respondsToSelector:@selector(frame)]) return CGRectNull;
    return ((CGRect (*)(id, SEL))objc_msgSend)(key, @selector(frame));
}

static BOOL TreeVisible(id key) {
    if (![key respondsToSelector:@selector(visible)]) return YES;
    return ((BOOL (*)(id, SEL))objc_msgSend)(key, @selector(visible));
}

static void TWStyleKeyplane(UIView *v) {
    if (!v.window || CGRectIsEmpty(v.bounds)) return;
    if (objc_getAssociatedObject(v, kKPBusy)) return;
    objc_setAssociatedObject(v, kKPBusy, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    id plane = SafeObj(v, @selector(keyplane));
    NSArray *keys = SafeObj(plane, @selector(keys));
    CALayer *box = objc_getAssociatedObject(v, kKPContainer);

    NSString *sig = [NSString stringWithFormat:@"%p|%@|%lu|%d", plane,
                     NSStringFromCGRect(v.bounds), (unsigned long)gGen, gEnabled];
    if (box && [sig isEqualToString:objc_getAssociatedObject(v, kKPSig)]) {
        objc_setAssociatedObject(v, kKPBusy, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    objc_setAssociatedObject(v, kKPSig, sig, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    if (!box) {
        box = [CALayer layer];
        objc_setAssociatedObject(v, kKPContainer, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    // Dat ngay tren lop anh phim goc, nhung duoi cac UIKBKeyView (phim dac biet, popup)
    Class keyViewCls = objc_getClass("UIKBKeyView");
    NSArray *subs = [v.layer.sublayers copy];
    NSInteger idx = 0;
    for (NSInteger i = 0; i < (NSInteger)subs.count; i++) {
        CALayer *l = subs[i];
        if (l == box) continue;
        id del = l.delegate;
        if (!(keyViewCls && [del isKindOfClass:keyViewCls])) idx = i + 1;
    }
    [box removeFromSuperlayer];
    [v.layer insertSublayer:box atIndex:(unsigned)MIN(idx, (NSInteger)v.layer.sublayers.count)];
    box.sublayers = nil;
    NSMutableDictionary *map = [NSMutableDictionary dictionary];

    // Ban phim emoji: giu nguyen kieu goc
    NSString *planeName = [SafeStr(plane, @selector(name)) lowercaseString] ?: @"";
    BOOL isEmoji = [planeName containsString:@"emoji"];
    BOOL ok = gEnabled && !isEmoji && [keys isKindOfClass:[NSArray class]] && keys.count > 0;
    box.hidden = !ok;
    if (ok) {
        box.frame = v.bounds;
        box.backgroundColor = gBG.CGColor;

        // Duong kinh chung = phim tron nho nhat -> cac phim tron deu nhau
        CGFloat minD = 0;
        for (id key in keys) {
            if (!TreeVisible(key)) continue;
            CGRect f = TreeFrame(key);
            if (CGRectIsNull(f) || CGRectIsEmpty(f)) continue;
            NSString *lb = nil;
            TWKind k = KindForTree(key, &lb);
            if (k != TWKindLetter && k != TWKindOther) continue;
            if (ShouldSkipFrame(k, f.size)) continue;
            CGFloat w = f.size.width - 2 * gInset, h = f.size.height - 2 * gInset - gDepth;
            if (w <= 4 || h <= 4 || w > h * 1.35) continue;
            CGFloat d = MIN(w, h);
            if (minD == 0 || d < minD) minD = d;
        }
        if (minD > 0) gRoundD = minD;

        for (id key in keys) {
            if (!TreeVisible(key)) continue;
            CGRect f = TreeFrame(key);
            if (CGRectIsNull(f) || CGRectIsEmpty(f)) continue;
            NSString *label = nil;
            TWKind kind = KindForTree(key, &label);
            if (kind == TWKindSkip || ShouldSkipFrame(kind, f.size)) continue;
            TWKeyLayer *tw = [TWKeyLayer layer];
            [box addSublayer:tw];
            [tw applyKind:kind label:label bounds:f pressed:NO];
            map[[NSValue valueWithNonretainedObject:key]] = tw;
        }
    }
    objc_setAssociatedObject(v, kKPLayers, map, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    [CATransaction commit];
    objc_setAssociatedObject(v, kKPBusy, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%group Keyplane
%hook UIKBKeyplaneView
- (void)didMoveToWindow {
    %orig;
    TWStyleKeyplane((UIView *)self);
}
- (void)layoutSubviews {
    %orig;
    TWStyleKeyplane((UIView *)self);
}
%end
%end

// Hieu ung lun cho phim chu khi nhan
static void (*orig_kpSetState)(id, SEL, NSInteger, id);
static void tw_kpSetState(id self, SEL _cmd, NSInteger st, id key) {
    orig_kpSetState(self, _cmd, st, key);
    NSDictionary *map = objc_getAssociatedObject(self, kKPLayers);
    TWKeyLayer *tw = key ? map[[NSValue valueWithNonretainedObject:key]] : nil;
    if (!tw) return;
    [CATransaction begin];
    [CATransaction setAnimationDuration:0.06];
    [tw applyKind:tw.kind label:tw.label bounds:tw.lastBounds pressed:(st == KB_STATE_ACTIVE)];
    [CATransaction commit];
}

#pragma mark - Nen

static const void *kBgKey    = &kBgKey;
static const void *kBgGenKey = &kBgGenKey;

%group Backdrop
%hook UIKBInputBackdropView
- (void)layoutSubviews {
    %orig;
    UIView *v = (UIView *)self;
    CALayer *bg = objc_getAssociatedObject(v, kBgKey);
    NSUInteger g = [objc_getAssociatedObject(v, kBgGenKey) unsignedIntegerValue];
    if (bg && g == gGen && CGRectEqualToRect(bg.frame, v.bounds)) return;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!bg) {
        bg = [CALayer layer];
        bg.zPosition = 100;   // phu len lop blur, van nam sau cac phim
        [v.layer addSublayer:bg];
        objc_setAssociatedObject(v, kBgKey, bg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    bg.frame = v.bounds;
    bg.backgroundColor = gBG.CGColor;
    bg.hidden = !gEnabled;
    objc_setAssociatedObject(v, kBgGenKey, @(gGen), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [CATransaction commit];
}
%end
%end

%ctor {
    LoadPrefs();
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL,
                                    PrefsChanged, CFSTR(PREFS_CHANGED), NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
    %init;
    Class kv = objc_getClass("UIKBKeyView");
    if (kv && class_getInstanceMethod(kv, @selector(setState:)))
        MSHookMessageEx(kv, @selector(setState:), (IMP)tw_setState, (IMP *)&orig_setState);
    if (objc_getClass("UIKBInputBackdropView")) %init(Backdrop);

    Class kp = objc_getClass("UIKBKeyplaneView");
    if (kp) {
        %init(Keyplane);
        if (class_getInstanceMethod(kp, @selector(setState:forKey:)))
            MSHookMessageEx(kp, @selector(setState:forKey:), (IMP)tw_kpSetState, (IMP *)&orig_kpSetState);
    }
}
