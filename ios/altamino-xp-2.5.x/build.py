#!/usr/bin/env python3
"""
Portable builder for AltAmino XP v1.2.0-legacy (iOS 11+ arm64 & arm64e, Substrate-free).

Combines upstream altamino/ios-xp v1.2.0+ features & fixes with Legacy 2.5.x
protocol fixes (ClientFix, NilKeyCrashFix, narvii.com redirection, iOS12Compat).

Usage:
  IOS_SDK=/path/to/iPhoneOS14.5.sdk LOGOS_BIN=/path/to/logos.pl python3 build.py
"""
import os
import subprocess
import sys

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
SRC_DIR = os.path.join(BASE_DIR, "src")
BUILD_DIR = os.path.join(BASE_DIR, "build")
INCLUDE_DIR = os.path.join(BASE_DIR, "include")

SDK_PATH = os.environ.get("IOS_SDK")
LOGOS_BIN = os.environ.get("LOGOS_BIN", os.path.expanduser("~/theos/bin/logos.pl"))

if not SDK_PATH or not os.path.isdir(SDK_PATH):
    print("Error: set IOS_SDK=/path/to/iPhoneOS.sdk", file=sys.stderr)
    sys.exit(1)

if not os.path.isfile(LOGOS_BIN):
    print("Error: set LOGOS_BIN=/path/to/logos.pl (from Theos)", file=sys.stderr)
    sys.exit(1)

os.makedirs(BUILD_DIR, exist_ok=True)
os.makedirs(INCLUDE_DIR, exist_ok=True)

with open(os.path.join(INCLUDE_DIR, "substrate.h"), "w") as f:
    f.write(
        "#ifndef SUBSTRATE_H\n#define SUBSTRATE_H\n"
        "#import <Foundation/Foundation.h>\n#import <objc/runtime.h>\n"
        "void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);\n"
        "#endif\n"
    )

m_files = [
    os.path.join(BASE_DIR, "substrate_stub.m"),
    os.path.join(BASE_DIR, "iOS12Compat.m"),
]

# Preprocess all .x files with logos.pl and collect all .m files under src/
for root, _, files in sorted(os.walk(SRC_DIR)):
    for fn in sorted(files):
        full = os.path.join(root, fn)
        if fn.endswith(".x"):
            out_m = os.path.join(BUILD_DIR, os.path.splitext(fn)[0] + ".m")
            res = subprocess.run([LOGOS_BIN, full], capture_output=True, text=True, check=True)
            code = res.stdout.replace('__asm__(".linker_option \\"-framework\\", \\"CydiaSubstrate\\"");', "")
            with open(out_m, "w") as f:
                f.write(code)
            m_files.append(out_m)
        elif fn.endswith(".m"):
            m_files.append(full)

common_flags = [
    "-isysroot", SDK_PATH,
    "-I" + INCLUDE_DIR,
    "-I" + os.path.join(SRC_DIR, "settings"),
    "-I" + os.path.join(SRC_DIR, "features"),
    "-I" + os.path.join(SRC_DIR, "fixes"),
    "-framework", "Foundation", "-framework", "UIKit",
    "-framework", "CoreGraphics", "-framework", "CoreFoundation",
    "-framework", "AVFoundation", "-framework", "AVKit",
    "-framework", "CoreMedia", "-framework", "ImageIO", "-framework", "QuartzCore",
    "-weak_framework", "PhotosUI",
    "-lz",
    "-fobjc-arc", "-dynamiclib", "-O2",
    "-Wno-unguarded-availability", "-Wno-unguarded-availability-new", "-Wno-deprecated-declarations",
    "-install_name", "/Library/MobileSubstrate/DynamicLibraries/aa-xp.dylib",
]

for arch, target in [("arm64", "arm64-apple-ios11.0"), ("arm64e", "arm64e-apple-ios14.0")]:
    out_slice = os.path.join(BUILD_DIR, f"aa-xp_{arch}.dylib")
    subprocess.run(["clang", "-target", target, *common_flags, *m_files, "-o", out_slice], check=True)

out_dylib = os.path.join(BUILD_DIR, "aa-xp.dylib")
subprocess.run([
    "lipo", "-create",
    os.path.join(BUILD_DIR, "aa-xp_arm64.dylib"),
    os.path.join(BUILD_DIR, "aa-xp_arm64e.dylib"),
    "-output", out_dylib,
], check=True)
subprocess.run(["codesign", "-f", "-s", "-", out_dylib], check=True)
print(f"Built universal dylib ({len(m_files)} sources): {out_dylib}")
