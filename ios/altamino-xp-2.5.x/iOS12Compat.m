#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static UIColor *compat_bg(id self, SEL _cmd) { return [UIColor whiteColor]; }
static UIColor *compat_secBg(id self, SEL _cmd) { return [UIColor colorWithWhite:0.95 alpha:1.0]; }
static UIColor *compat_fill(id self, SEL _cmd) { return [UIColor colorWithWhite:0.90 alpha:1.0]; }
static UIColor *compat_label(id self, SEL _cmd) { return [UIColor blackColor]; }
static UIColor *compat_secLabel(id self, SEL _cmd) { return [UIColor darkGrayColor]; }
static UIColor *compat_tertLabel(id self, SEL _cmd) { return [UIColor grayColor]; }
static UIColor *compat_sep(id self, SEL _cmd) { return [UIColor lightGrayColor]; }
static UIColor *compat_indigo(id self, SEL _cmd) { return [UIColor colorWithRed:0.35 green:0.34 blue:0.84 alpha:1.0]; }
static UIColor *compat_pink(id self, SEL _cmd) { return [UIColor colorWithRed:1.0 green:0.18 blue:0.33 alpha:1.0]; }
static UIImage *compat_sysImg(id self, SEL _cmd, NSString *name) { return nil; }

static void addClassMethodIfMissing(Class cls, SEL sel, IMP imp, const char *types) {
    Class meta = object_getClass((id)cls);
    if (!class_getInstanceMethod(meta, sel)) {
        class_addMethod(meta, sel, imp, types);
    }
}

__attribute__((constructor))
static void installIOS12Compat(void) {
    addClassMethodIfMissing([UIColor class], @selector(systemBackgroundColor), (IMP)compat_bg, "@@:");
    addClassMethodIfMissing([UIColor class], @selector(secondarySystemBackgroundColor), (IMP)compat_secBg, "@@:");
    addClassMethodIfMissing([UIColor class], @selector(secondarySystemFillColor), (IMP)compat_fill, "@@:");
    addClassMethodIfMissing([UIColor class], @selector(tertiarySystemFillColor), (IMP)compat_fill, "@@:");
    addClassMethodIfMissing([UIColor class], @selector(labelColor), (IMP)compat_label, "@@:");
    addClassMethodIfMissing([UIColor class], @selector(secondaryLabelColor), (IMP)compat_secLabel, "@@:");
    addClassMethodIfMissing([UIColor class], @selector(tertiaryLabelColor), (IMP)compat_tertLabel, "@@:");
    addClassMethodIfMissing([UIColor class], @selector(separatorColor), (IMP)compat_sep, "@@:");
    addClassMethodIfMissing([UIColor class], @selector(systemIndigoColor), (IMP)compat_indigo, "@@:");
    addClassMethodIfMissing([UIColor class], @selector(systemPinkColor), (IMP)compat_pink, "@@:");
    addClassMethodIfMissing([UIImage class], @selector(systemImageNamed:), (IMP)compat_sysImg, "@@:@");
}
