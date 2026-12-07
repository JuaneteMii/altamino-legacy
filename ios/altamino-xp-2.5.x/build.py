#!/usr/bin/env python3
"""
Portable builder for AltAmino XP (iOS 2.5.x, iOS 11+ arm64 & arm64e, Substrate-free).

Usage:
  IOS_SDK=/path/to/iPhoneOS14.5.sdk LOGOS_BIN=/path/to/logos.pl python3 build.py
"""
import os
import subprocess
import sys

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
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

source_files = [
    "src/Redirection.x",
    "src/fixes/AgoraAppIdChanger.x",
    "src/fixes/ClientFix.x",
    "src/fixes/FirebaseKeychainFixes.x",
    "src/fixes/ServersNdcMsgSigIsNotExist.x",
    "src/fixes/UIIncorrectColorFix.x",
    "src/fixes/UsersSearchFix.x",
    "src/fixes/NilKeyCrashFix.x",
    "src/features/AdKiller.x",
    "src/features/TrackKiller.x",
    "src/features/VoiceChatUserVolume.x",
]

m_files = [os.path.join(BASE_DIR, "substrate_stub.m")]
for src in source_files:
    src_path = os.path.join(BASE_DIR, src)
    stem = os.path.splitext(os.path.basename(src))[0]
    out_m = os.path.join(BUILD_DIR, stem + ".m")
    res = subprocess.run([LOGOS_BIN, src_path], capture_output=True, text=True, check=True)
    code = res.stdout.replace('__asm__(".linker_option \\"-framework\\", \\"CydiaSubstrate\\"");', "")
    with open(out_m, "w") as f:
        f.write(code)
    m_files.append(out_m)

for arch, target in [("arm64", "arm64-apple-ios11.0"), ("arm64e", "arm64e-apple-ios14.0")]:
    out_slice = os.path.join(BUILD_DIR, f"aa-xp_{arch}.dylib")
    subprocess.run([
        "clang", "-target", target, "-isysroot", SDK_PATH,
        "-I" + INCLUDE_DIR,
        "-framework", "Foundation", "-framework", "UIKit",
        "-framework", "CoreGraphics", "-framework", "CoreFoundation",
        "-fobjc-arc", "-dynamiclib", "-O2",
        "-install_name", "/Library/MobileSubstrate/DynamicLibraries/aa-xp.dylib",
        *m_files, "-o", out_slice,
    ], check=True)

out_dylib = os.path.join(BUILD_DIR, "aa-xp.dylib")
subprocess.run([
    "lipo", "-create",
    os.path.join(BUILD_DIR, "aa-xp_arm64.dylib"),
    os.path.join(BUILD_DIR, "aa-xp_arm64e.dylib"),
    "-output", out_dylib,
], check=True)
subprocess.run(["codesign", "-f", "-s", "-", out_dylib], check=True)
print("Built universal dylib:", out_dylib)
