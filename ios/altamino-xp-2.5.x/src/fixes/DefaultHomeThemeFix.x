#import <UIKit/UIKit.h>

// Keep the client's built-in default home/hallway background and primary color
// instead of letting AltAmino's server appearanceSettings override them with
// always-static/global-background.jpg and #000000.

static BOOL AAIsAltAminoDarkHallway(id obj) {
    if (!obj) return NO;
    NSString *desc = [obj description];
    return [desc containsString:@"global-background"];
}

static BOOL AAIsPureBlackColor(id obj) {
    if ([obj isKindOfClass:[NSString class]]) {
        NSString *s = [(NSString *)obj lowercaseString];
        return [s isEqualToString:@"#000000"] || [s isEqualToString:@"000000"] || [s isEqualToString:@"#ff000000"];
    }
    if ([obj isKindOfClass:[UIColor class]]) {
        CGFloat r = 1, g = 1, b = 1, a = 1;
        if ([(UIColor *)obj getRed:&r green:&g blue:&b alpha:&a]) {
            return r < 0.01 && g < 0.01 && b < 0.01;
        }
        CGFloat w = 1;
        if ([(UIColor *)obj getWhite:&w alpha:&a]) {
            return w < 0.01;
        }
    }
    return NO;
}

%hook NDCAppearanceSetting

- (void)setValuesFromDict:(NSDictionary *)dict {
    if ([dict isKindOfClass:[NSDictionary class]] && AAIsAltAminoDarkHallway(dict[@"backgroundMediaList"])) {
        return;
    }
    %orig;
}

- (id)backgroundMediaList {
    id orig = %orig;
    if (AAIsAltAminoDarkHallway(orig)) return nil;
    return orig;
}

- (id)backgroundMedia {
    id orig = %orig;
    if (AAIsAltAminoDarkHallway(orig)) return nil;
    return orig;
}

- (id)primaryColor {
    id orig = %orig;
    if (AAIsPureBlackColor(orig)) return nil;
    return orig;
}

%end
