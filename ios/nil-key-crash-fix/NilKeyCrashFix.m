#import <Foundation/Foundation.h>
#import <objc/runtime.h>

static void (*orig_dict_setSubscript)(id, SEL, id, id);
static void (*orig_dict_setObj)(id, SEL, id, id);
static void (*orig_dict_remKey)(id, SEL, id);

static void (*orig_arr_insert)(id, SEL, id, NSUInteger);
static void (*orig_arr_add)(id, SEL, id);
static void (*orig_arr_replace)(id, SEL, NSUInteger, id);
static void (*orig_arr_setSubscript)(id, SEL, id, NSUInteger);

static void (*orig_set_add)(id, SEL, id);

static void safe_dict_setSubscript(id self, SEL _cmd, id obj, id key) {
    if (!key) return;
    orig_dict_setSubscript(self, _cmd, obj, key);
}

static void safe_dict_setObj(id self, SEL _cmd, id obj, id key) {
    if (!key || !obj) return;
    orig_dict_setObj(self, _cmd, obj, key);
}

static void safe_dict_remKey(id self, SEL _cmd, id key) {
    if (!key) return;
    orig_dict_remKey(self, _cmd, key);
}

static void safe_arr_insert(id self, SEL _cmd, id obj, NSUInteger idx) {
    if (!obj) return;
    NSUInteger cnt = [(NSArray *)self count];
    if (idx > cnt) idx = cnt;
    orig_arr_insert(self, _cmd, obj, idx);
}

static void safe_arr_add(id self, SEL _cmd, id obj) {
    if (!obj) return;
    orig_arr_add(self, _cmd, obj);
}

static void safe_arr_replace(id self, SEL _cmd, NSUInteger idx, id obj) {
    if (!obj) return;
    if (idx >= [(NSArray *)self count]) return;
    orig_arr_replace(self, _cmd, idx, obj);
}

static void safe_arr_setSubscript(id self, SEL _cmd, id obj, NSUInteger idx) {
    if (!obj) return;
    if (idx > [(NSArray *)self count]) return;
    orig_arr_setSubscript(self, _cmd, obj, idx);
}

static void safe_set_add(id self, SEL _cmd, id obj) {
    if (!obj) return;
    orig_set_add(self, _cmd, obj);
}

#define HOOK_M(cls, sel, origVar, safeFn) do { \
    Method _m = class_getInstanceMethod(cls, sel); \
    if (_m) { \
        origVar = (typeof(origVar))method_getImplementation(_m); \
        method_setImplementation(_m, (IMP)safeFn); \
    } \
} while (0)

__attribute__((constructor))
static void installNilKeyCrashFix(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class dictCls = objc_getClass("__NSDictionaryM");
        if (dictCls) {
            HOOK_M(dictCls, @selector(setObject:forKeyedSubscript:), orig_dict_setSubscript, safe_dict_setSubscript);
            HOOK_M(dictCls, @selector(setObject:forKey:), orig_dict_setObj, safe_dict_setObj);
            HOOK_M(dictCls, @selector(removeObjectForKey:), orig_dict_remKey, safe_dict_remKey);
        }
        Class arrCls = objc_getClass("__NSArrayM");
        if (arrCls) {
            HOOK_M(arrCls, @selector(insertObject:atIndex:), orig_arr_insert, safe_arr_insert);
            HOOK_M(arrCls, @selector(addObject:), orig_arr_add, safe_arr_add);
            HOOK_M(arrCls, @selector(replaceObjectAtIndex:withObject:), orig_arr_replace, safe_arr_replace);
            HOOK_M(arrCls, @selector(setObject:atIndexedSubscript:), orig_arr_setSubscript, safe_arr_setSubscript);
        }
        Class setCls = objc_getClass("__NSSetM");
        if (setCls) {
            HOOK_M(setCls, @selector(addObject:), orig_set_add, safe_set_add);
        }
    });
}
