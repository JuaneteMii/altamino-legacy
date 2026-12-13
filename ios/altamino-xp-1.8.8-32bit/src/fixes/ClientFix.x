// ClientFix.x — Comprehensive DeviceID, User-Agent, Auth & Signature Fix for AltAmino
//
// 1. Enforces compliant User-Agent for AltAmino backend
// 2. Generates & persists valid 80-char HMAC-SHA1 signed DeviceID (prefix 19)
// 3. Normalizes auth payloads (ensures '0 ' prefix on secret & maps identity -> email)
// 4. Recalculates NDC-MSG-SIG and Content-Length to match modified body data
// 5. Intercepts NSUserDefaults, Keychain, Headers, Body, and WebSockets

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <sys/sysctl.h>
#include <CommonCrypto/CommonHMAC.h>
#include <CommonCrypto/CommonDigest.h>

// ── 1. AltAmino Device ID Generation (Prefix 19) ──────────────────────────────
static const unsigned char ALTAMINO_KEY_19[20] = {
    0xe7, 0x30, 0x9e, 0xcc, 0x09, 0x53, 0xc6, 0xfa,
    0x60, 0x00, 0x5b, 0x27, 0x65, 0xf9, 0x9d, 0xbb,
    0xc9, 0x65, 0xc8, 0xe9
};

static NSString *generateAltaminoDeviceID(void) {
    unsigned char raw[20];
    raw[0] = 0x19;
    arc4random_buf(&raw[1], 19);

    unsigned char mac[CC_SHA1_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA1, ALTAMINO_KEY_19, sizeof(ALTAMINO_KEY_19), raw, sizeof(raw), mac);

    char hex[81];
    char *p = hex;
    for (int i = 0; i < 20; i++) {
        p += sprintf(p, "%02X", raw[i]);
    }
    for (int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) {
        p += sprintf(p, "%02X", mac[i]);
    }
    *p = '\0';

    return [NSString stringWithUTF8String:hex];
}

static NSString *getValidAltaminoDeviceID(void) {
    static NSString *cachedID = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        NSString *saved = [defaults stringForKey:@"AltAmino_Fixed_DeviceID_v19"];
        if (saved && saved.length == 80 && [saved hasPrefix:@"19"]) {
            cachedID = saved;
        } else {
            cachedID = generateAltaminoDeviceID();
            [defaults setObject:cachedID forKey:@"AltAmino_Fixed_DeviceID_v19"];
            [defaults setObject:cachedID forKey:@"kNDCRawDeviceID"];
            [defaults setObject:cachedID forKey:@"NDCDEVICEID"];
            [defaults synchronize];
            NSLog(@"[AltAmino-ClientFix] Generated persistent NDCDEVICEID: %@", cachedID);
        }
    });
    return cachedID;
}

// ── 2. Compliant User-Agent Builder ───────────────────────────────────────────
static NSString *getRealMachineModel(void) {
    size_t size = 0;
    sysctlbyname("hw.machine", NULL, &size, NULL, 0);
    if (size == 0) return @"iPhone14,2";
    char *machine = malloc(size);
    sysctlbyname("hw.machine", machine, &size, NULL, 0);
    NSString *result = [NSString stringWithUTF8String:machine];
    free(machine);

    if (!result || ![result hasPrefix:@"iPhone"] || [result isEqualToString:@"iPhone1,1"] ||
        [result isEqualToString:@"iPhone1,2"] || [result isEqualToString:@"iPhone2,1"] ||
        [result isEqualToString:@"iPhone3,1"] || [result isEqualToString:@"iPhone4,1"] ||
        [result isEqualToString:@"iPhone5,1"] || [result isEqualToString:@"iPhone5,2"] ||
        [result isEqualToString:@"iPhone6,1"] || [result isEqualToString:@"iPhone6,2"] ||
        [result isEqualToString:@"iPhone7,1"] || [result isEqualToString:@"iPhone7,2"]) {
        return @"iPhone14,2";
    }
    return result;
}

static NSString *buildCompliantUserAgent(void) {
    static NSString *cachedUA = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSString *model = getRealMachineModel();
        NSString *osVersion = [[UIDevice currentDevice] systemVersion];
        if (!osVersion || [osVersion floatValue] < 14.0) {
            osVersion = @"16.7.10";
        }
        cachedUA = [NSString stringWithFormat:@"Apple %@ iOS v%@ Main/3.29.0", model, osVersion];
        NSLog(@"[AltAmino-ClientFix] Active User-Agent: %@", cachedUA);
    });
    return cachedUA;
}

// ── 3. AltAmino NDC-MSG-SIG Generator (Prefix 19) ─────────────────────────────
static const unsigned char ALTAMINO_SIG_KEY_19[20] = {
    0xdf, 0xa5, 0xed, 0x19, 0x2d, 0xda, 0x6e, 0x88,
    0xa1, 0x2f, 0xe1, 0x21, 0x30, 0xdc, 0x62, 0x06,
    0xb1, 0x25, 0x1e, 0x44
};

static NSString *calculateAltaminoMsgSig(NSData *bodyData) {
    if (!bodyData || bodyData.length == 0) return nil;
    unsigned char mac[CC_SHA1_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA1, ALTAMINO_SIG_KEY_19, sizeof(ALTAMINO_SIG_KEY_19), [bodyData bytes], [bodyData length], mac);

    NSMutableData *sigData = [NSMutableData dataWithCapacity:21];
    unsigned char prefix = 0x19;
    [sigData appendBytes:&prefix length:1];
    [sigData appendBytes:mac length:CC_SHA1_DIGEST_LENGTH];

    return [sigData base64EncodedStringWithOptions:0];
}

// ── 3b. Persistent AUID helper for authenticated requests ───────────────────────
static NSString *g_altaminoAUID = nil;
static NSString *getSavedAltaminoAUID(void) {
    if (!g_altaminoAUID) {
        NSString *s = [[NSUserDefaults standardUserDefaults] stringForKey:@"AltAmino_Saved_AUID"];
        if (s && s.length > 0) g_altaminoAUID = [s copy];
    }
    return g_altaminoAUID;
}
static void saveAltaminoAUID(NSString *uid) {
    if (!uid || ![uid isKindOfClass:[NSString class]] || uid.length < 30) return;
    if (g_altaminoAUID && [g_altaminoAUID isEqualToString:uid]) return;
    g_altaminoAUID = [uid copy];
    [[NSUserDefaults standardUserDefaults] setObject:g_altaminoAUID forKey:@"AltAmino_Saved_AUID"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

static NSData *normalizeAltaminoJSONBody(NSData *data) {
    if (!data || data.length == 0) return data;
    NSError *err = nil;
    id json = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:&err];
    if (!err && [json isKindOfClass:[NSMutableDictionary class]]) {
        NSMutableDictionary *dict = (NSMutableDictionary *)json;
        if (dict[@"deviceID"]) {
            dict[@"deviceID"] = getValidAltaminoDeviceID();
        }
        if (dict[@"secret"]) {
            NSString *sec = [NSString stringWithFormat:@"%@", dict[@"secret"]];
            if ([sec hasPrefix:@"31 "]) {
                NSArray *parts = [sec componentsSeparatedByString:@" "];
                if (parts.count > 1) saveAltaminoAUID(parts[1]);
            } else if (![sec hasPrefix:@"0 "] && ![sec hasPrefix:@"54 "]) {
                dict[@"secret"] = [NSString stringWithFormat:@"0 %@", sec];
            }
        }
        if (!dict[@"email"] && dict[@"identity"]) {
            dict[@"email"] = dict[@"identity"];
        }
        long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
        dict[@"timestamp"] = @(nowMs);

        NSData *newData = [NSJSONSerialization dataWithJSONObject:dict options:0 error:nil];
        if (newData) return newData;
    }
    return data;
}

static NSString *normalizeContentType(NSString *ct) {
    if (!ct) return ct;
    NSString *lower = [ct lowercaseString];
    if ([lower containsString:@"application/json"]) {
        return @"application/json; charset=utf-8";
    }
    return ct;
}

static NSURLRequest *finalizeAltaminoRequest(NSURLRequest *req) {
    if (!req) return req;
    NSString *urlStr = req.URL.absoluteString;
    if (!urlStr || ![urlStr containsString:@"altamino.top"]) return req;

    NSMutableURLRequest *mr = [req mutableCopy];
    [mr setValue:buildCompliantUserAgent() forHTTPHeaderField:@"User-Agent"];
    [mr setValue:getValidAltaminoDeviceID() forHTTPHeaderField:@"NDCDEVICEID"];

    NSString *ct = [mr valueForHTTPHeaderField:@"Content-Type"];
    if (ct) {
        [mr setValue:normalizeContentType(ct) forHTTPHeaderField:@"Content-Type"];
    }

    if ([mr valueForHTTPHeaderField:@"NDCAUTH"] && ![mr valueForHTTPHeaderField:@"AUID"]) {
        NSString *auid = getSavedAltaminoAUID();
        if (auid) {
            [mr setValue:auid forHTTPHeaderField:@"AUID"];
        }
    }

    NSData *body = mr.HTTPBody;
    if (body && body.length > 0) {
        body = normalizeAltaminoJSONBody(body);
        mr.HTTPBody = body;
        NSString *sig = calculateAltaminoMsgSig(body);
        if (sig) {
            [mr setValue:sig forHTTPHeaderField:@"NDC-MSG-SIG"];
        }
        [mr setValue:[NSString stringWithFormat:@"%lu", (unsigned long)body.length] forHTTPHeaderField:@"Content-Length"];
        if (![mr valueForHTTPHeaderField:@"Content-Type"]) {
            [mr setValue:@"application/json; charset=utf-8" forHTTPHeaderField:@"Content-Type"];
        }
        if ([urlStr containsString:@"/message"]) {
            NSLog(@"[AltAmino-Msg] POST %@ CT=%@ CL=%lu SIG=%@", urlStr, [mr valueForHTTPHeaderField:@"Content-Type"], (unsigned long)body.length, sig);
        }
    }
    return mr;
}

// ── 4. Hook NSUserDefaults ────────────────────────────────────────────────────
%hook NSUserDefaults

- (id)objectForKey:(NSString *)defaultName {
    if ([defaultName isEqualToString:@"kNDCRawDeviceID"] ||
        [defaultName isEqualToString:@"NDCDEVICEID"] ||
        [defaultName isEqualToString:@"rawDeviceID"] ||
        [defaultName isEqualToString:@"deviceID"]) {
        return getValidAltaminoDeviceID();
    }
    return %orig(defaultName);
}

- (NSString *)stringForKey:(NSString *)defaultName {
    if ([defaultName isEqualToString:@"kNDCRawDeviceID"] ||
        [defaultName isEqualToString:@"NDCDEVICEID"] ||
        [defaultName isEqualToString:@"rawDeviceID"] ||
        [defaultName isEqualToString:@"deviceID"]) {
        return getValidAltaminoDeviceID();
    }
    return %orig(defaultName);
}

- (void)setObject:(id)value forKey:(NSString *)defaultName {
    if ([defaultName isEqualToString:@"kNDCRawDeviceID"] ||
        [defaultName isEqualToString:@"NDCDEVICEID"] ||
        [defaultName isEqualToString:@"rawDeviceID"] ||
        [defaultName isEqualToString:@"deviceID"]) {
        %orig(getValidAltaminoDeviceID(), defaultName);
        return;
    }
    %orig(value, defaultName);
}

%end

// ── 5. Hook KeychainItemWrapper ───────────────────────────────────────────────
%hook KeychainItemWrapper

- (id)objectForKey:(id)key {
    id orig = %orig;
    if (orig && [orig isKindOfClass:[NSString class]]) {
        NSString *str = (NSString *)orig;
        if ([str hasPrefix:@"01"] && str.length >= 80) {
            return getValidAltaminoDeviceID();
        }
    } else if (orig && [orig isKindOfClass:[NSData class]]) {
        NSString *str = [[NSString alloc] initWithData:(NSData *)orig encoding:NSUTF8StringEncoding];
        if (str && [str hasPrefix:@"01"] && str.length >= 80) {
            return [getValidAltaminoDeviceID() dataUsingEncoding:NSUTF8StringEncoding];
        }
    }
    return orig;
}

%end

// ── 6. Hook NSMutableURLRequest ───────────────────────────────────────────────
%hook NSMutableURLRequest

- (void)setValue:(NSString *)value forHTTPHeaderField:(NSString *)field {
    if (!field) {
        %orig(value, field);
        return;
    }
    if ([field caseInsensitiveCompare:@"User-Agent"] == NSOrderedSame) {
        %orig(buildCompliantUserAgent(), field);
        return;
    }
    if ([field caseInsensitiveCompare:@"NDCDEVICEID"] == NSOrderedSame) {
        %orig(getValidAltaminoDeviceID(), field);
        return;
    }
    if ([field caseInsensitiveCompare:@"Content-Type"] == NSOrderedSame) {
        %orig(normalizeContentType(value), field);
        return;
    }
    if ([field caseInsensitiveCompare:@"NDC-MSG-SIG"] == NSOrderedSame) {
        if (self.HTTPBody && self.HTTPBody.length > 0) {
            NSString *sig = calculateAltaminoMsgSig(self.HTTPBody);
            if (sig) {
                %orig(sig, field);
                return;
            }
        }
    }
    %orig(value, field);
}

- (void)addValue:(NSString *)value forHTTPHeaderField:(NSString *)field {
    if (!field) {
        %orig(value, field);
        return;
    }
    if ([field caseInsensitiveCompare:@"User-Agent"] == NSOrderedSame) {
        %orig(buildCompliantUserAgent(), field);
        return;
    }
    if ([field caseInsensitiveCompare:@"NDCDEVICEID"] == NSOrderedSame) {
        %orig(getValidAltaminoDeviceID(), field);
        return;
    }
    if ([field caseInsensitiveCompare:@"Content-Type"] == NSOrderedSame) {
        %orig(normalizeContentType(value), field);
        return;
    }
    if ([field caseInsensitiveCompare:@"NDC-MSG-SIG"] == NSOrderedSame) {
        if (self.HTTPBody && self.HTTPBody.length > 0) {
            NSString *sig = calculateAltaminoMsgSig(self.HTTPBody);
            if (sig) {
                %orig(sig, field);
                return;
            }
        }
    }
    %orig(value, field);
}

- (void)setAllHTTPHeaderFields:(NSDictionary<NSString *,NSString *> *)headerFields {
    if (headerFields) {
        NSMutableDictionary *m = [headerFields mutableCopy];
        for (NSString *k in [headerFields allKeys]) {
            if ([k caseInsensitiveCompare:@"Content-Type"] == NSOrderedSame) {
                NSString *v = headerFields[k];
                [m removeObjectForKey:k];
                m[@"Content-Type"] = normalizeContentType(v);
            } else if ([k caseInsensitiveCompare:@"NDCDEVICEID"] == NSOrderedSame) {
                [m removeObjectForKey:k];
            } else if ([k caseInsensitiveCompare:@"User-Agent"] == NSOrderedSame) {
                [m removeObjectForKey:k];
            } else if ([k caseInsensitiveCompare:@"NDC-MSG-SIG"] == NSOrderedSame) {
                [m removeObjectForKey:k];
            }
        }
        m[@"NDCDEVICEID"] = getValidAltaminoDeviceID();
        m[@"User-Agent"] = buildCompliantUserAgent();
        if (self.HTTPBody && self.HTTPBody.length > 0) {
            NSString *sig = calculateAltaminoMsgSig(self.HTTPBody);
            if (sig) {
                m[@"NDC-MSG-SIG"] = sig;
            }
        }
        %orig(m);
        return;
    }
    %orig(headerFields);
}

- (void)setHTTPBody:(NSData *)data {
    NSData *finalData = data;
    if (data && data.length > 0) {
        NSError *err = nil;
        id json = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:&err];
        if (!err && [json isKindOfClass:[NSMutableDictionary class]]) {
            NSMutableDictionary *dict = (NSMutableDictionary *)json;
            BOOL modified = NO;

            // 1. Device ID replacement
            if (dict[@"deviceID"]) {
                dict[@"deviceID"] = getValidAltaminoDeviceID();
                modified = YES;
            }

            // 2. Auth login normalization for AltAmino backend
            if (dict[@"secret"]) {
                NSString *sec = [NSString stringWithFormat:@"%@", dict[@"secret"]];
                if ([sec hasPrefix:@"31 "]) {
                    NSArray *parts = [sec componentsSeparatedByString:@" "];
                    if (parts.count > 1) saveAltaminoAUID(parts[1]);
                } else if (![sec hasPrefix:@"0 "] && ![sec hasPrefix:@"54 "]) {
                    dict[@"secret"] = [NSString stringWithFormat:@"0 %@", sec];
                    modified = YES;
                    NSLog(@"[AltAmino-Auth] Formatted secret with '0 ' prefix for AltAmino backend");
                }
            }
            if (!dict[@"email"] && dict[@"identity"]) {
                dict[@"email"] = dict[@"identity"];
                modified = YES;
                NSLog(@"[AltAmino-Auth] Mapped identity to email: %@", dict[@"email"]);
            }

            // 3. Ensure fresh UTC millisecond timestamp for AltAmino (prevents 10501 on chat/message POSTs)
            long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
            dict[@"timestamp"] = @(nowMs);
            modified = YES;

            if (modified) {
                NSData *newData = [NSJSONSerialization dataWithJSONObject:dict options:0 error:nil];
                if (newData) {
                    finalData = newData;
                }
            }
        }
    }

    // Set body FIRST so self.HTTPBody matches when recalculating NDC-MSG-SIG
    %orig(finalData);

    // ALWAYS recalculate Content-Length and NDC-MSG-SIG for any non-empty body (including chat messages!)
    if (finalData && finalData.length > 0) {
        NSString *lenStr = [NSString stringWithFormat:@"%lu", (unsigned long)finalData.length];
        [self setValue:lenStr forHTTPHeaderField:@"Content-Length"];

        NSString *newSig = calculateAltaminoMsgSig(finalData);
        if (newSig) {
            [self setValue:newSig forHTTPHeaderField:@"NDC-MSG-SIG"];
        }
    }
}

%end

// ── 6b. Hook NSURLSession & NSJSONSerialization ──────────────────────────────
%hook NSURLSession

- (NSURLSessionDataTask *)dataTaskWithRequest:(NSURLRequest *)request {
    return %orig(finalizeAltaminoRequest(request));
}

- (NSURLSessionDataTask *)dataTaskWithRequest:(NSURLRequest *)request completionHandler:(void (^)(NSData *, NSURLResponse *, NSError *))completionHandler {
    return %orig(finalizeAltaminoRequest(request), completionHandler);
}

- (NSURLSessionUploadTask *)uploadTaskWithRequest:(NSURLRequest *)request fromData:(NSData *)bodyData {
    NSURLRequest *req = finalizeAltaminoRequest(request);
    NSData *finalBody = bodyData;
    if (bodyData && bodyData.length > 0 && req.URL.absoluteString && [req.URL.absoluteString containsString:@"altamino.top"]) {
        finalBody = normalizeAltaminoJSONBody(bodyData);
        NSMutableURLRequest *mr = [req mutableCopy];
        NSString *sig = calculateAltaminoMsgSig(finalBody);
        if (sig) [mr setValue:sig forHTTPHeaderField:@"NDC-MSG-SIG"];
        [mr setValue:[NSString stringWithFormat:@"%lu", (unsigned long)finalBody.length] forHTTPHeaderField:@"Content-Length"];
        if ([req.URL.absoluteString containsString:@"/message"]) {
            NSLog(@"[AltAmino-Msg] UPLOAD %@ CT=%@ CL=%lu SIG=%@", req.URL.absoluteString, [mr valueForHTTPHeaderField:@"Content-Type"], (unsigned long)finalBody.length, sig);
        }
        req = mr;
    }
    return %orig(req, finalBody);
}

- (NSURLSessionUploadTask *)uploadTaskWithRequest:(NSURLRequest *)request fromData:(NSData *)bodyData completionHandler:(void (^)(NSData *, NSURLResponse *, NSError *))completionHandler {
    NSURLRequest *req = finalizeAltaminoRequest(request);
    NSData *finalBody = bodyData;
    if (bodyData && bodyData.length > 0 && req.URL.absoluteString && [req.URL.absoluteString containsString:@"altamino.top"]) {
        finalBody = normalizeAltaminoJSONBody(bodyData);
        NSMutableURLRequest *mr = [req mutableCopy];
        NSString *sig = calculateAltaminoMsgSig(finalBody);
        if (sig) [mr setValue:sig forHTTPHeaderField:@"NDC-MSG-SIG"];
        [mr setValue:[NSString stringWithFormat:@"%lu", (unsigned long)finalBody.length] forHTTPHeaderField:@"Content-Length"];
        if ([req.URL.absoluteString containsString:@"/message"]) {
            NSLog(@"[AltAmino-Msg] UPLOAD-CB %@ CT=%@ CL=%lu SIG=%@", req.URL.absoluteString, [mr valueForHTTPHeaderField:@"Content-Type"], (unsigned long)finalBody.length, sig);
        }
        req = mr;
    }
    return %orig(req, finalBody, completionHandler);
}

%end

%hook __NSURLSessionLocal

- (NSURLSessionDataTask *)dataTaskWithRequest:(NSURLRequest *)request {
    return %orig(finalizeAltaminoRequest(request));
}

- (NSURLSessionDataTask *)dataTaskWithRequest:(NSURLRequest *)request completionHandler:(void (^)(NSData *, NSURLResponse *, NSError *))completionHandler {
    return %orig(finalizeAltaminoRequest(request), completionHandler);
}

- (NSURLSessionUploadTask *)uploadTaskWithRequest:(NSURLRequest *)request fromData:(NSData *)bodyData {
    NSURLRequest *req = finalizeAltaminoRequest(request);
    NSData *finalBody = bodyData;
    if (bodyData && bodyData.length > 0 && req.URL.absoluteString && [req.URL.absoluteString containsString:@"altamino.top"]) {
        finalBody = normalizeAltaminoJSONBody(bodyData);
        NSMutableURLRequest *mr = [req mutableCopy];
        NSString *sig = calculateAltaminoMsgSig(finalBody);
        if (sig) [mr setValue:sig forHTTPHeaderField:@"NDC-MSG-SIG"];
        [mr setValue:[NSString stringWithFormat:@"%lu", (unsigned long)finalBody.length] forHTTPHeaderField:@"Content-Length"];
        req = mr;
    }
    return %orig(req, finalBody);
}

- (NSURLSessionUploadTask *)uploadTaskWithRequest:(NSURLRequest *)request fromData:(NSData *)bodyData completionHandler:(void (^)(NSData *, NSURLResponse *, NSError *))completionHandler {
    NSURLRequest *req = finalizeAltaminoRequest(request);
    NSData *finalBody = bodyData;
    if (bodyData && bodyData.length > 0 && req.URL.absoluteString && [req.URL.absoluteString containsString:@"altamino.top"]) {
        finalBody = normalizeAltaminoJSONBody(bodyData);
        NSMutableURLRequest *mr = [req mutableCopy];
        NSString *sig = calculateAltaminoMsgSig(finalBody);
        if (sig) [mr setValue:sig forHTTPHeaderField:@"NDC-MSG-SIG"];
        [mr setValue:[NSString stringWithFormat:@"%lu", (unsigned long)finalBody.length] forHTTPHeaderField:@"Content-Length"];
        req = mr;
    }
    return %orig(req, finalBody, completionHandler);
}

%end

%hook NSURLConnection

- (id)initWithRequest:(NSURLRequest *)request delegate:(id)delegate {
    return %orig(finalizeAltaminoRequest(request), delegate);
}

- (id)initWithRequest:(NSURLRequest *)request delegate:(id)delegate startImmediately:(BOOL)startImmediately {
    return %orig(finalizeAltaminoRequest(request), delegate, startImmediately);
}

+ (NSData *)sendSynchronousRequest:(NSURLRequest *)request returningResponse:(NSURLResponse **)response error:(NSError **)error {
    return %orig(finalizeAltaminoRequest(request), response, error);
}

%end

%hook NSJSONSerialization

+ (id)JSONObjectWithData:(NSData *)data options:(NSJSONReadingOptions)opt error:(NSError **)error {
    id r = %orig(data, opt, error);
    if (r && [r isKindOfClass:[NSDictionary class]]) {
        id auid = [(NSDictionary *)r objectForKey:@"auid"];
        if (auid && [auid isKindOfClass:[NSString class]] && [(NSDictionary *)r objectForKey:@"sid"]) {
            saveAltaminoAUID(auid);
        }
    }
    return r;
}

%end

// ── 7. Hook NSURLSessionConfiguration ────────────────────────────────────────
%hook NSURLSessionConfiguration

- (void)setHTTPAdditionalHeaders:(NSDictionary *)HTTPAdditionalHeaders {
    if (HTTPAdditionalHeaders) {
        NSMutableDictionary *m = [HTTPAdditionalHeaders mutableCopy];
        m[@"NDCDEVICEID"] = getValidAltaminoDeviceID();
        m[@"User-Agent"] = buildCompliantUserAgent();
        %orig(m);
        return;
    }
    %orig(HTTPAdditionalHeaders);
}

%end

// ── 8. Hook NDCSRWebSocket (for real-time WebSocket connection) ───────────────
%hook NDCSRWebSocket

- (void)connectToURL:(NSURL *)url userID:(id)userID token:(id)token deviceID:(NSString *)deviceID {
    NSString *validDID = getValidAltaminoDeviceID();
    NSLog(@"[AltAmino-ClientFix] NDCSRWebSocket connectToURL with validDID: %@", validDID);
    %orig(url, userID, token, validDID);
}

%end

// ── 9. Dynamic Method Swizzling for all NDC / DTK / Main classes ─────────────
static id Altamino_DeviceID_IMP(id self, SEL _cmd) {
    return getValidAltaminoDeviceID();
}

static void swizzleSelectorIfPresent(Class cls, SEL sel) {
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (m) {
        method_setImplementation(m, (IMP)Altamino_DeviceID_IMP);
    }
    Method cm = class_getClassMethod(cls, sel);
    if (cm) {
        method_setImplementation(cm, (IMP)Altamino_DeviceID_IMP);
    }
}

%ctor {
    %init;
    NSLog(@"[AltAmino-ClientFix] Initializing with persistent DID: %@", getValidAltaminoDeviceID());

    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setObject:getValidAltaminoDeviceID() forKey:@"kNDCRawDeviceID"];
    [ud setObject:getValidAltaminoDeviceID() forKey:@"NDCDEVICEID"];
    [ud synchronize];

    unsigned int count = 0;
    Class *classList = objc_copyClassList(&count);
    if (classList && count > 0) {
        SEL targetSelectors[] = {
            @selector(currentSessionDeviceID),
            @selector(signedDeviceID),
            @selector(rawDeviceID),
            @selector(ndc_rawDeviceIDString),
            @selector(ndc_cachedRawDeviceIDString),
            @selector(deviceIDFromKeychain),
            @selector(generateDeviceID),
            @selector(deviceID)
        };
        size_t numSelectors = sizeof(targetSelectors) / sizeof(targetSelectors[0]);

        for (unsigned int i = 0; i < count; i++) {
            Class cls = classList[i];
            const char *name = class_getName(cls);
            if (!name) continue;
            if (strncmp(name, "NDC", 3) == 0 || strncmp(name, "DTK", 3) == 0 || strncmp(name, "Main", 4) == 0) {
                for (size_t s = 0; s < numSelectors; s++) {
                    swizzleSelectorIfPresent(cls, targetSelectors[s]);
                }
            }
        }
        free(classList);
    }
}
