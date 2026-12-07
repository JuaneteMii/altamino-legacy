#import <Foundation/Foundation.h>

//
// Hostname and URL redirection adapted for Amino 2.5.6 (2019) & modern versions.
//
static NSString *RedirectURLString(NSString *URLString) {
    if (!URLString || ![URLString isKindOfClass:[NSString class]]) {
        return URLString;
    }

    NSString *result = URLString;

    // In Amino 2.5.6 (2019), endpoints used narvii.com:
    if ([result containsString:@"narvii.com"]) {
        result = [result stringByReplacingOccurrencesOfString:@"narvii.com"
                                                   withString:@"altamino.top"];
    }

    // In newer Amino versions, aminoapps.com is used:
    if ([result containsString:@"aminoapps.com"]) {
        result = [result stringByReplacingOccurrencesOfString:@"aminoapps.com"
                                                   withString:@"altamino.top"];
    }

    // Ensure HTTPS for altamino web endpoints to satisfy modern ATS and Cloudflare SSL
    if ([result hasPrefix:@"http://"] && [result containsString:@"altamino.top"]) {
        result = [result stringByReplacingCharactersInRange:NSMakeRange(0, 4) withString:@"https"];
    }

    return result;
}

%hook NSURL
- (id)initWithString:(NSString *)URLString relativeToURL:(NSURL *)baseURL {
    return %orig(RedirectURLString(URLString), baseURL);
}
%end
