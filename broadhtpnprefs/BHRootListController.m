#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <spawn.h>

#define PREFS_ID      @"com.htpn.broadhtpn"
#define PREFS_CHANGED "com.htpn.broadhtpn/changed"

extern UIColor *BHColorFromHex(NSString *s);

static void BHNotify(void) {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         CFSTR(PREFS_CHANGED), NULL, NULL, YES);
}

#define PREFS_DIR    @"/var/jb/Library/BroadHTPN"
#define PREFS_MIRROR @"/var/jb/Library/BroadHTPN/prefs.plist"

static NSString *BHHexFromColor(UIColor *c) {
    CGFloat r = 0, g = 0, b = 0, a = 1;
    [c getRed:&r green:&g blue:&b alpha:&a];
    int R = (int)lround(MAX(0, MIN(1, r)) * 255);
    int G = (int)lround(MAX(0, MIN(1, g)) * 255);
    int B = (int)lround(MAX(0, MIN(1, b)) * 255);
    return [NSString stringWithFormat:@"#%02X%02X%02X", R, G, B];
}

@interface BHRootListController : PSListController <UIColorPickerViewControllerDelegate>
@property (nonatomic, strong) PSSpecifier *colorSpec;
@end

@implementation BHRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (NSUserDefaults *)prefs {
    return [[NSUserDefaults alloc] initWithSuiteName:PREFS_ID];
}

- (id)readPreferenceValue:(PSSpecifier *)spec {
    NSString *key = [spec propertyForKey:@"key"];
    id v = key ? [[self prefs] objectForKey:key] : nil;
    return v ?: [spec propertyForKey:@"default"];
}

// Ghi ban sao cac gia tri vao thu muc jailbreak de ban phim (trong sandbox) doc duoc
- (void)bh_writeMirror {
    NSUserDefaults *d = [self prefs];
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (PSSpecifier *s in [self specifiers]) {
        NSString *key = [s propertyForKey:@"key"];
        id v = key ? [d objectForKey:key] : nil;
        if (key && v) out[key] = v;
    }
    [[NSFileManager defaultManager] createDirectoryAtPath:PREFS_DIR
                              withIntermediateDirectories:YES attributes:nil error:nil];
    [out writeToFile:PREFS_MIRROR atomically:YES];
    [[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions: @0644}
                                     ofItemAtPath:PREFS_MIRROR error:nil];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)spec {
    NSString *key = [spec propertyForKey:@"key"];
    if (!key) return;
    NSUserDefaults *d = [self prefs];
    [d setObject:value forKey:key];
    [d synchronize];
    [self bh_writeMirror];
    BHNotify();
}

#pragma mark - Chon mau

- (void)pickColor:(PSSpecifier *)spec {
    self.colorSpec = spec;
    UIColorPickerViewController *p = [UIColorPickerViewController new];
    p.delegate = self;
    p.supportsAlpha = NO;
    p.title = spec.name;
    p.selectedColor = BHColorFromHex([self readPreferenceValue:spec]);
    [self presentViewController:p animated:YES completion:nil];
}

- (void)bh_saveColor:(UIColor *)color {
    if (!self.colorSpec || !color) return;
    [self setPreferenceValue:BHHexFromColor(color) specifier:self.colorSpec];
    [self reloadSpecifier:self.colorSpec animated:NO];
}

- (void)colorPickerViewController:(UIColorPickerViewController *)vc
                   didSelectColor:(UIColor *)color
                     continuously:(BOOL)continuously {
    if (!continuously) [self bh_saveColor:color];
}

- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)vc {
    [self bh_saveColor:vc.selectedColor];
}

#pragma mark - Nut

- (void)resetDefaults {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Khôi phục mặc định?"
                                                               message:@"Tất cả màu và kích thước sẽ trở về như ban đầu."
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Khôi phục" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        NSUserDefaults *d = [self prefs];
        for (PSSpecifier *s in [self specifiers]) {
            NSString *key = [s propertyForKey:@"key"];
            if (key) [d removeObjectForKey:key];
        }
        [d synchronize];
        [self bh_writeMirror];
        BHNotify();
        [self reloadSpecifiers];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)respring {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Respring?"
                                                               message:nil
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Respring" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        const char *path = "/var/jb/usr/bin/killall";
        if (access(path, X_OK) != 0) path = "/usr/bin/killall";
        pid_t pid;
        const char *args[] = {"killall", "-9", "SpringBoard", NULL};
        posix_spawn(&pid, path, NULL, NULL, (char *const *)args, NULL);
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
