#import <Foundation/Foundation.h>
#import <objc/runtime.h>

void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old) {
    if (!_class || !message || !hook) return;
    Method m = class_getInstanceMethod(_class, message);
    if (!m) m = class_getClassMethod(_class, message);
    if (!m) return;
    IMP origImp = method_getImplementation(m);
    if (old) *old = origImp;
    const char *types = method_getTypeEncoding(m);
    if (!class_addMethod(_class, message, hook, types)) {
        method_setImplementation(m, hook);
    }
}
