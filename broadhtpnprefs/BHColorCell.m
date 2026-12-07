#import "BHColorCell.h"
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSListController.h>

UIColor *BHColorFromHex(NSString *s) {
    NSString *h = [[s isKindOfClass:[NSString class]] ? s : @"#000000"
                   stringByReplacingOccurrencesOfString:@"#" withString:@""];
    if (h.length != 6) h = @"000000";
    unsigned int v = 0;
    [[NSScanner scannerWithString:h] scanHexInt:&v];
    return [UIColor colorWithRed:((v >> 16) & 0xFF) / 255.0
                           green:((v >> 8) & 0xFF) / 255.0
                            blue:(v & 0xFF) / 255.0
                           alpha:1.0];
}

@implementation BHColorCell {
    UIView *_swatch;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid specifier:(PSSpecifier *)spec {
    if ((self = [super initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:rid specifier:spec])) {
        _swatch = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 28, 28)];
        _swatch.layer.cornerRadius = 14;
        _swatch.layer.borderWidth = 1;
        _swatch.layer.borderColor = [UIColor separatorColor].CGColor;
        self.accessoryView = _swatch;
    }
    return self;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)spec {
    [super refreshCellContentsWithSpecifier:spec];
    id target = spec.target;
    NSString *hex = nil;
    if ([target respondsToSelector:@selector(readPreferenceValue:)])
        hex = [target readPreferenceValue:spec];
    if (![hex isKindOfClass:[NSString class]]) hex = [spec propertyForKey:@"default"];
    _swatch.backgroundColor = BHColorFromHex(hex);
    self.textLabel.textColor = [UIColor labelColor];
    self.detailTextLabel.text = [hex uppercaseString];
}

@end
