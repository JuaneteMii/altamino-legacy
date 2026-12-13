#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <CommonCrypto/CommonHMAC.h>
#include <CommonCrypto/CommonDigest.h>
#include <stdio.h>

//
// AltAmino XP para Amino 1.8.8 en iOS 7/8 (32-bit armv7)
// MRC-safe: compilado con -fno-objc-arc
//

// ── 0. File Logger ────────────────────────────────────────────────────────────
static FILE *g_logfile = NULL;
static void logInit(void) {
    if (!g_logfile) {
        g_logfile = fopen("/tmp/aa-xp.log", "a");
        if (g_logfile) {
            fprintf(g_logfile, "\n=== aa-xp loaded ===\n");
            fflush(g_logfile);
        }
    }
}
static void aaxpLog(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
static void aaxpLog(const char *fmt, ...) {
    if (!g_logfile) return;
    va_list ap;
    va_start(ap, fmt);
    vfprintf(g_logfile, fmt, ap);
    va_end(ap);
    fprintf(g_logfile, "\n");
    fflush(g_logfile);
}

// ── 1. AltAmino Keys ──────────────────────────────────────────────────────────
static const unsigned char ALTAMINO_DEVICE_KEY[20] = {
    0xe7, 0x30, 0x9e, 0xcc, 0x09, 0x53, 0xc6, 0xfa,
    0x60, 0x00, 0x5b, 0x27, 0x65, 0xf9, 0x9d, 0xbb,
    0xc9, 0x65, 0xc8, 0xe9
};

static const unsigned char ALTAMINO_SIG_KEY[20] = {
    0xdf, 0xa5, 0xed, 0x19, 0x2d, 0xda, 0x6e, 0x88,
    0xa1, 0x2f, 0xe1, 0x21, 0x30, 0xdc, 0x62, 0x06,
    0xb1, 0x25, 0x1e, 0x44
};

// ── 2. DeviceID Generator & Persistent Storage ────────────────────────────────
static NSString *getAltaminoDeviceID(void) {
    static NSString *cachedID = nil;
    if (cachedID) return cachedID;

    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *saved = [defaults stringForKey:@"AltAmino_Fixed_DeviceID_v19"];
    if (saved && [saved length] == 80 && [saved hasPrefix:@"19"]) {
        cachedID = [saved copy];
        aaxpLog("[aa-xp] Loaded persistent DeviceID: %s", [cachedID UTF8String]);
        return cachedID;
    }

    unsigned char raw[20];
    raw[0] = 0x19;
    for (int i = 1; i < 20; i++) {
        raw[i] = (unsigned char)(arc4random() & 0xFF);
    }

    unsigned char mac[CC_SHA1_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA1, ALTAMINO_DEVICE_KEY, 20, raw, 20, mac);

    NSMutableString *hex = [[NSMutableString alloc] initWithCapacity:80];
    for (int i = 0; i < 20; i++) {
        [hex appendFormat:@"%02X", raw[i]];
    }
    for (int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02X", mac[i]];
    }

    cachedID = [hex copy];
    [hex release];

    [defaults setObject:cachedID forKey:@"AltAmino_Fixed_DeviceID_v19"];
    [defaults setObject:cachedID forKey:@"kNDCRawDeviceID"];
    [defaults setObject:cachedID forKey:@"NDCDEVICEID"];
    [defaults synchronize];

    aaxpLog("[aa-xp] Generated & saved persistent DeviceID: %s", [cachedID UTF8String]);
    return cachedID;
}

// ── 3. MSG Signature ──────────────────────────────────────────────────────────
static NSString *calcMsgSig(NSData *body) {
    if (!body || [body length] == 0) return nil;

    unsigned char mac[CC_SHA1_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA1, ALTAMINO_SIG_KEY, 20,
           [body bytes], [body length], mac);

    NSMutableData *sigData = [[NSMutableData alloc] initWithCapacity:21];
    unsigned char prefix = 0x19;
    [sigData appendBytes:&prefix length:1];
    [sigData appendBytes:mac length:CC_SHA1_DIGEST_LENGTH];

    NSString *result = [sigData base64EncodedStringWithOptions:0];
    [sigData release];
    return result;
}

// ── 4. URL Redirect ───────────────────────────────────────────────────────────
static NSString *getBaseDomain(void) {
    NSString *custom = [[NSUserDefaults standardUserDefaults] stringForKey:@"AltAmino_BaseDomain"];
    if (custom && [custom isKindOfClass:[NSString class]] && [custom length] > 0) {
        return custom;
    }
    return @"altamino.top";
}

static NSString *redirectURL(NSString *s) {
    if (!s || ![s isKindOfClass:[NSString class]]) return s;
    NSString *base = getBaseDomain();
    NSString *r = s;
    if ([r rangeOfString:@"narvii.com"].location != NSNotFound) {
        r = [r stringByReplacingOccurrencesOfString:@"narvii.com"
                                         withString:base];
    }
    if ([r rangeOfString:@"aminoapps.com"].location != NSNotFound) {
        r = [r stringByReplacingOccurrencesOfString:@"aminoapps.com"
                                         withString:base];
    }
    // Force HTTPS
    if ([r hasPrefix:@"http://"] &&
        ([r rangeOfString:base].location != NSNotFound ||
         [r rangeOfString:@"altamino.top"].location != NSNotFound)) {
        r = [@"https://" stringByAppendingString:[r substringFromIndex:7]];
    }
    return r;
}

// ── 4b. AUID storage (required by AltAmino alongside sid) ─────────────────────
static NSString *g_auid = nil;
static NSString *getAUID(void) {
    if (!g_auid) {
        NSString *s = [[NSUserDefaults standardUserDefaults] stringForKey:@"AltAmino_AUID"];
        if (s && [s length] > 0) g_auid = [s copy];
    }
    return g_auid;
}
static void saveAUID(NSString *uid) {
    if (!uid || ![uid isKindOfClass:[NSString class]] || [uid length] < 30) return;
    if (g_auid && [g_auid isEqualToString:uid]) return;
    [g_auid release];
    g_auid = [uid copy];
    [[NSUserDefaults standardUserDefaults] setObject:g_auid forKey:@"AltAmino_AUID"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    aaxpLog("[aa-xp] Saved AUID: %s", [g_auid UTF8String]);
}

// ── 5. Request Modifier ───────────────────────────────────────────────────────
static NSURLRequest *modifyRequest(NSURLRequest *req) {
    if (!req) return req;
    NSString *abs = [[req URL] absoluteString];
    if (!abs || ([abs rangeOfString:@"altamino.top"].location == NSNotFound &&
                 [abs rangeOfString:getBaseDomain()].location == NSNotFound)) {
        return req;
    }

    aaxpLog("[aa-xp] modifyRequest for: %s", [abs UTF8String]);

    NSMutableURLRequest *mr = [req mutableCopy];

    // Override User-Agent & DeviceID
    [mr setValue:@"Apple iPhone14,2 iOS v16.7.10 Main/3.29.0"
       forHTTPHeaderField:@"User-Agent"];
    [mr setValue:getAltaminoDeviceID()
       forHTTPHeaderField:@"NDCDEVICEID"];

    // AltAmino requires AUID header with the session
    NSString *auid = getAUID();
    if (auid && [mr valueForHTTPHeaderField:@"NDCAUTH"]) {
        [mr setValue:auid forHTTPHeaderField:@"AUID"];
    }

    // Patch body: add "0 " prefix to secret, patch deviceID, add timestamp & NDC-MSG-SIG
    NSData *body = [mr HTTPBody];
    if (body && [body length] > 0) {
        NSError *err = nil;
        id json = [NSJSONSerialization JSONObjectWithData:body
                                                 options:NSJSONReadingMutableContainers
                                                   error:&err];
        if (!err && [json isKindOfClass:[NSMutableDictionary class]]) {
            NSMutableDictionary *dict = (NSMutableDictionary *)json;
            BOOL changed = NO;

            // 1. Device ID replacement
            if (dict[@"deviceID"]) {
                dict[@"deviceID"] = getAltaminoDeviceID();
                changed = YES;
            }

            // 2. Secret / Password normalization
            NSString *secret = dict[@"secret"];
            if (secret && [secret isKindOfClass:[NSString class]] && [secret hasPrefix:@"31 "]) {
                // "31 <uid> <ip> <token> ..." -> extract uid as AUID fallback
                NSArray *parts = [secret componentsSeparatedByString:@" "];
                if ([parts count] > 1) saveAUID(parts[1]);
            }
            if (secret && [secret isKindOfClass:[NSString class]]) {
                if (![secret hasPrefix:@"0 "] && ![secret hasPrefix:@"54 "] && ![secret hasPrefix:@"31 "]) {
                    dict[@"secret"] = [NSString stringWithFormat:@"0 %@", secret];
                    changed = YES;
                }
            }

            // 3. Map identity -> email if needed
            if (!dict[@"email"] && dict[@"identity"]) {
                dict[@"email"] = dict[@"identity"];
                changed = YES;
            }

            // 4. Timestamp - ALWAYS inject current UTC timestamp in milliseconds
            NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
            long long nowMs = (long long)(now * 1000.0);
            dict[@"timestamp"] = [NSNumber numberWithLongLong:nowMs];
            changed = YES;

            if (changed) {
                NSData *newBody = [NSJSONSerialization dataWithJSONObject:dict
                                                                  options:0
                                                                    error:nil];
                if (newBody) {
                    [mr setHTTPBody:newBody];
                    body = newBody;
                    [mr setValue:[NSString stringWithFormat:@"%lu", (unsigned long)[newBody length]]
                       forHTTPHeaderField:@"Content-Length"];
                    [mr setValue:@"application/json; charset=utf-8"
                       forHTTPHeaderField:@"Content-Type"];
                }
            }
        }

        // 5. Always calculate & set NDC-MSG-SIG for AltAmino API requests
        NSString *sig = calcMsgSig(body);
        if (sig) {
            [mr setValue:sig forHTTPHeaderField:@"NDC-MSG-SIG"];
        }
    }

    return [mr autorelease];
}

// ── 6. Hooks ──────────────────────────────────────────────────────────────────

// --- NSURL -initWithString:relativeToURL: ---
%hook NSURL
- (id)initWithString:(NSString *)URLString relativeToURL:(NSURL *)baseURL {
    return %orig(redirectURL(URLString), baseURL);
}
%end

// --- NSURLConnection ---
%hook NSURLConnection
- (id)initWithRequest:(NSURLRequest *)request delegate:(id)delegate {
    return %orig(modifyRequest(request), delegate);
}
- (id)initWithRequest:(NSURLRequest *)request delegate:(id)delegate startImmediately:(BOOL)startImmediately {
    return %orig(modifyRequest(request), delegate, startImmediately);
}
+ (NSData *)sendSynchronousRequest:(NSURLRequest *)request returningResponse:(NSURLResponse **)response error:(NSError **)error {
    return %orig(modifyRequest(request), response, error);
}
%end

// --- Capture "auid" from login responses & strip AltAmino dark hallway override ---
%hook NSJSONSerialization
+ (id)JSONObjectWithData:(NSData *)data options:(NSJSONReadingOptions)opt error:(NSError **)error {
    id r = %orig(data, opt, error);
    if (r && [r isKindOfClass:[NSDictionary class]]) {
        NSDictionary *d = (NSDictionary *)r;
        id auid = [d objectForKey:@"auid"];
        if (auid && [auid isKindOfClass:[NSString class]] && [d objectForKey:@"sid"]) {
            saveAUID(auid);
        }
        id appSet = [d objectForKey:@"appearanceSettings"];
        if (appSet && [[appSet description] rangeOfString:@"global-background"].location != NSNotFound) {
            NSMutableDictionary *cleaned = [d mutableCopy];
            [cleaned removeObjectForKey:@"appearanceSettings"];
            return [cleaned autorelease];
        }
    }
    return r;
}
%end

// --- Keep default home background & primary color (ignore cached global-background / #000000) ---
%hook NDCAppearanceSetting
- (id)backgroundMediaList {
    id orig = %orig;
    if (orig && [[orig description] rangeOfString:@"global-background"].location != NSNotFound) {
        return nil;
    }
    return orig;
}
- (id)backgroundMedia {
    id orig = %orig;
    if (orig && [[orig description] rangeOfString:@"global-background"].location != NSNotFound) {
        return nil;
    }
    return orig;
}
- (id)primaryColor {
    id orig = %orig;
    if (orig && [orig isKindOfClass:[NSString class]]) {
        NSString *low = [(NSString *)orig lowercaseString];
        if ([low isEqualToString:@"#000000"] || [low isEqualToString:@"000000"] || [low isEqualToString:@"#ff000000"]) {
            return nil;
        }
    }
    return orig;
}
%end

// --- Prevent crash when chat bubble has nil/empty resourceURL ---
%hook NDCChatMessageBubbleInfo
- (NSString *)resourceURL {
    NSString *url = %orig;
    if (!url || [url length] == 0) {
        return @"file:///dev/null/aa-xp-missing-package.zip";
    }
    return url;
}
%end

// --- NSData -verifyRSASignature:certData: (bypass cert check) ---
%hook NSData
- (BOOL)verifyRSASignature:(id)sig certData:(id)cert {
    return YES;
}
%end

// --- NSError -userInfo: bypass API status 270 ---
%hook NSError
- (NSDictionary *)userInfo {
    NSDictionary *orig = %orig;
    if (orig) {
        id statusCode = orig[@"kNDCServiceAPIStatusCodeKey"];
        if (statusCode && [statusCode respondsToSelector:@selector(integerValue)] &&
            [statusCode integerValue] == 270) {
            NSMutableDictionary *patched = [orig mutableCopy];
            patched[@"kNDCErrorUserInfoResponseVerifiedKey"] = @YES;
            return [patched autorelease];
        }
    }
    return orig;
}
%end

%ctor {
    logInit();
    aaxpLog("[aa-xp] ctor - installing hooks");
    %init;
    aaxpLog("[aa-xp] hooks installed OK");
}
