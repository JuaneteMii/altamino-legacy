#!/usr/bin/env python3
import subprocess
import os
import struct

BASE_DIR = "/Users/juanetemii/.gemini/antigravity/scratch/altamino-xp/altamino-xp-1.8.8"
SCRATCH_DIR = "/Users/juanetemii/.gemini/antigravity/scratch/altamino-xp"
LOGOS_BIN = os.path.join(SCRATCH_DIR, "logos/bin/logos.pl")
SDK_PATH = os.path.join(SCRATCH_DIR, "sdk/iPhoneOS14.5.sdk")
BUILD_DIR = os.path.join(BASE_DIR, "build")
INCLUDE_DIR = os.path.join(BASE_DIR, "include")
SRC_DIR = os.path.join(BASE_DIR, "src")
FW_32 = os.path.join(SCRATCH_DIR, "fw_32")

os.makedirs(BUILD_DIR, exist_ok=True)
os.makedirs(INCLUDE_DIR, exist_ok=True)

x_files = [
    "src/Redirection.x",
    "src/fixes/ClientFix.x",
    "src/fixes/NilKeyCrashFix.x",
    "src/fixes/ChatBubbleNilResourceURLFix.x",
    "src/fixes/DefaultHomeThemeFix.x",
    "src/fixes/CommunityIconFix.x",
    "src/fixes/ProfileSaveFix.x",
    "src/fixes/ShareLinksFix.x",
    "src/fixes/FirebaseKeychainFixes.x",
    "src/fixes/ServersNdcMsgSigIsNotExist.x",
    "src/fixes/UIIncorrectColorFix.x",
    "src/fixes/UsersSearchFix.x",
    "src/features/AdKiller.x",
    "src/features/TrackKiller.x",
    "src/settings/AASettingsMenu.x",
]

plain_m_files = [
    "src/iOS8Compat.m",
    "src/settings/AALocalization.m",
    "src/settings/AASettings.m",
    "src/settings/AASettingsDomainPickerViewController.m",
    "src/settings/AASettingsViewController.m",
]

m_files = []

for src in x_files:
    src_path = os.path.join(BASE_DIR, src)
    stem = os.path.splitext(os.path.basename(src))[0]
    out_m = os.path.join(BUILD_DIR, stem + ".m")

    res = subprocess.run([LOGOS_BIN, src_path], capture_output=True, text=True, check=True)
    code = res.stdout
    code = code.replace('__asm__(".linker_option \\"-framework\\", \\"CydiaSubstrate\\"");', '')
    with open(out_m, "w") as f:
        f.write(code)
    m_files.append(out_m)

for src in plain_m_files:
    m_files.append(os.path.join(BASE_DIR, src))

# Compile each arch with -miphoneos-version-min=8.0 (avoids iOS 9+ ___NSArray0__ and iOS 10+ objc_unsafeClaimAutoreleasedReturnValue),
# then link with -miphoneos-version-min=9.0 (avoids missing libarclite_iphoneos.a in modern Xcode) and patch LC_VERSION_MIN_IPHONEOS to 7.0.
slices = []
for arch in ("armv7", "armv7s"):
    objs = []
    obj_dir = os.path.join(BUILD_DIR, f"obj_{arch}")
    os.makedirs(obj_dir, exist_ok=True)
    for mf in m_files:
        obj = os.path.join(obj_dir, os.path.splitext(os.path.basename(mf))[0] + ".o")
        subprocess.run([
            "clang", "-c", mf, "-o", obj,
            "-arch", arch,
            "-miphoneos-version-min=8.0",
            "-isysroot", SDK_PATH,
            "-I" + INCLUDE_DIR,
            "-I" + SRC_DIR,
            "-I" + os.path.join(SRC_DIR, "settings"),
            "-I" + os.path.join(SRC_DIR, "fixes"),
            "-I" + os.path.join(SRC_DIR, "features"),
            "-fobjc-arc", "-O2",
            "-Wno-deprecated-declarations",
            "-Wno-unguarded-availability-new",
            "-Wno-arc-performSelector-leaks",
        ], check=True)
        objs.append(obj)

    slice_path = os.path.join(BUILD_DIR, f"aa-xp_{arch}.dylib")
    subprocess.run([
        "clang", "-dynamiclib",
        "-arch", arch,
        "-miphoneos-version-min=9.0",
        "-isysroot", SDK_PATH,
        "-F" + FW_32,
        "-framework", "CydiaSubstrate",
        "-framework", "Foundation",
        "-framework", "UIKit",
        "-framework", "CoreGraphics",
        "-framework", "QuartzCore",
        "-framework", "CoreFoundation",
        "-framework", "Security",
        "-lobjc",
        "-install_name", "/Library/MobileSubstrate/DynamicLibraries/aa-xp.dylib",
        "-o", slice_path
    ] + objs, check=True)
    slices.append(slice_path)

out_dylib = os.path.join(BUILD_DIR, "aa-xp.dylib")
subprocess.run(["lipo", "-create"] + slices + ["-output", out_dylib], check=True)

# Patch LC_VERSION_MIN_IPHONEOS to version 7.0 (0x00070000) for iOS 7/8 compatibility
with open(out_dylib, "rb") as f:
    data = bytearray(f.read())

LC_VERSION_MIN_IPHONEOS = 0x25
patched = 0
for i in range(0, len(data) - 16, 4):
    c, csz = struct.unpack_from("<II", data, i)
    if c == LC_VERSION_MIN_IPHONEOS and csz == 16:
        struct.pack_into("<I", data, i + 8, 0x00070000)
        patched += 1

with open(out_dylib, "wb") as f:
    f.write(data)

print(f"Patched {patched} LC_VERSION_MIN_IPHONEOS headers to 7.0")
print("Build successful:", out_dylib)
