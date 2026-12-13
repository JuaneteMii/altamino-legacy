#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static UIColor *compat_bg(id self, SEL _cmd) { return [UIColor colorWithWhite:0.11 alpha:1.0]; }
static UIColor *compat_secBg(id self, SEL _cmd) { return [UIColor colorWithWhite:0.16 alpha:1.0]; }
static UIColor *compat_fill(id self, SEL _cmd) { return [UIColor colorWithWhite:0.22 alpha:1.0]; }
static UIColor *compat_label(id self, SEL _cmd) { return [UIColor whiteColor]; }
static UIColor *compat_secLabel(id self, SEL _cmd) { return [UIColor colorWithWhite:0.72 alpha:1.0]; }
static UIColor *compat_tertLabel(id self, SEL _cmd) { return [UIColor colorWithWhite:0.50 alpha:1.0]; }
static UIColor *compat_sep(id self, SEL _cmd) { return [UIColor colorWithWhite:0.28 alpha:1.0]; }
static UIColor *compat_indigo(id self, SEL _cmd) { return [UIColor colorWithRed:0.35 green:0.34 blue:0.84 alpha:1.0]; }
static UIColor *compat_pink(id self, SEL _cmd) { return [UIColor colorWithRed:1.0 green:0.18 blue:0.33 alpha:1.0]; }
static UIImage *compat_sysImg(id self, SEL _cmd, NSString *name) { return nil; }
static void compat_setOverrideStyle(id self, SEL _cmd, NSInteger style) {}
static NSInteger compat_getOverrideStyle(id self, SEL _cmd) { return 0; }
static void compat_setPrefSymConfig(id self, SEL _cmd, id cfg, UIControlState state) {}

static void addClassMethodIfMissing(Class cls, SEL sel, IMP imp, const char *types) {
    Class meta = object_getClass((id)cls);
    if (!class_getInstanceMethod(meta, sel)) {
        class_addMethod(meta, sel, imp, types);
    }
}

static void addInstanceMethodIfMissing(Class cls, SEL sel, IMP imp, const char *types) {
    if (!class_getInstanceMethod(cls, sel)) {
        class_addMethod(cls, sel, imp, types);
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

    // iOS 13+ UIUserInterfaceStyle & SF Symbol config fallbacks
    addInstanceMethodIfMissing([UIViewController class], @selector(setOverrideUserInterfaceStyle:), (IMP)compat_setOverrideStyle, "v@:q");
    addInstanceMethodIfMissing([UIViewController class], @selector(overrideUserInterfaceStyle), (IMP)compat_getOverrideStyle, "q@:");
    addInstanceMethodIfMissing([UIView class], @selector(setOverrideUserInterfaceStyle:), (IMP)compat_setOverrideStyle, "v@:q");
    addInstanceMethodIfMissing([UIView class], @selector(overrideUserInterfaceStyle), (IMP)compat_getOverrideStyle, "q@:");
    addInstanceMethodIfMissing([UIButton class], @selector(setPreferredSymbolConfiguration:forImageInState:), (IMP)compat_setPrefSymConfig, "v@:@Q");
}
