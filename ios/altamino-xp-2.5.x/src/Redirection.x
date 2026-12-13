#import <Foundation/Foundation.h>
#import "AASettings.h"

static NSString *LegacyRedirect(NSString *URLString) {
    if (!URLString || ![URLString isKindOfClass:[NSString class]]) return URLString;
    NSString *s = URLString;
    if ([s containsString:@"narvii.com"]) {
        s = [s stringByReplacingOccurrencesOfString:@"narvii.com" withString:@"aminoapps.com"];
    }
    s = [[AASettings shared] redirectedURLString:s];
    if ([s hasPrefix:@"http://"] && ([s containsString:@"altamino.top"] || [s containsString:@"narvii.com"])) {
        s = [s stringByReplacingCharactersInRange:NSMakeRange(0, 4) withString:@"https"];
    }
    return s;
}

%hook NSURL
- (instancetype)initWithString:(NSString *)URLString {
    return %orig(LegacyRedirect(URLString));
}
- (instancetype)initWithString:(NSString *)URLString relativeToURL:(NSURL *)baseURL {
    return %orig(LegacyRedirect(URLString), baseURL);
}
+ (instancetype)URLWithString:(NSString *)URLString {
    return %orig(LegacyRedirect(URLString));
}
+ (instancetype)URLWithString:(NSString *)URLString relativeToURL:(NSURL *)baseURL {
    return %orig(LegacyRedirect(URLString), baseURL);
}
%end
