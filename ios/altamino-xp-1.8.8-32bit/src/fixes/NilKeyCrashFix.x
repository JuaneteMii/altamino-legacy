#import <Foundation/Foundation.h>

// Prevents NSInvalidArgumentException ("key cannot be nil" / "object cannot be nil")
// when AltAmino server returns chat/bubble objects with null/missing IDs.
%hook __NSDictionaryM

- (void)setObject:(id)obj forKeyedSubscript:(id<NSCopying>)key {
    if (!key) return;
    %orig(obj, key);
}

- (void)setObject:(id)obj forKey:(id<NSCopying>)key {
    if (!key || !obj) return;
    %orig(obj, key);
}

- (void)removeObjectForKey:(id)key {
    if (!key) return;
    %orig(key);
}

%end

%hook __NSArrayM

- (void)insertObject:(id)obj atIndex:(NSUInteger)index {
    if (!obj) return;
    NSUInteger cnt = [(NSArray *)self count];
    if (index > cnt) index = cnt;
    %orig(obj, index);
}

- (void)addObject:(id)obj {
    if (!obj) return;
    %orig(obj);
}

- (void)replaceObjectAtIndex:(NSUInteger)index withObject:(id)obj {
    if (!obj) return;
    if (index >= [(NSArray *)self count]) return;
    %orig(index, obj);
}

- (void)setObject:(id)obj atIndexedSubscript:(NSUInteger)index {
    if (!obj) return;
    if (index > [(NSArray *)self count]) return;
    %orig(obj, index);
}

%end

%hook __NSSetM

- (void)addObject:(id)obj {
    if (!obj) return;
    %orig(obj);
}

%end
