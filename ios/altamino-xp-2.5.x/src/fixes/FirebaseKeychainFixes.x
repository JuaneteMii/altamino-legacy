#import <Foundation/Foundation.h>
#import <objc/runtime.h>

//
// interfaces
//
@interface KeychainItemWrapper : NSObject
- (id)initWithIdentifier:(NSString *)identifier accessGroup:(NSString *)accessGroup;
@end

@interface FIRRemoteConfigValue : NSObject
- (NSString *)stringValue;
@end

//
// keychain fix (essential for running decrypted / sideloaded IPAs)
//
%hook KeychainItemWrapper
- (id)initWithIdentifier:(NSString *)identifier accessGroup:(NSString *)accessGroup {
    return %orig(identifier, nil);
}
%end

//
// firebase remote config bypass (guarded for versions that include FIRRemoteConfig)
//
%group FIRRemoteConfigGroup
%hook FIRRemoteConfigValue
- (NSString *)stringValue {
    NSString *originalValue = %orig;
    if (originalValue && [originalValue isEqualToString:@"false"]) {
        return @"true";
    }
    return originalValue;
}
%end
%end

%ctor {
    %init;
    if (objc_getClass("FIRRemoteConfigValue")) {
        %init(FIRRemoteConfigGroup);
    }
}
