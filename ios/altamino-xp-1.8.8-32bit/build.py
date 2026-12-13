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
    "src/substrate_stub.m",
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

# Exact proven iOS 7/8 32-bit recipe:
# - thin armv7, -miphoneos-version-min=7.0, -fno-objc-arc, -fno-exceptions, -O0
# - Substrate-free (pure ObjC MSHookMessageEx in substrate_stub.m)
# - Clear 0x40 in __objc_imageinfo flags
# - Set bit 0 (Thumb bit) on all __mod_init_func constructor pointers
out_dylib = os.path.join(BUILD_DIR, "aa-xp.dylib")
subprocess.run([
    "clang",
    "-arch", "armv7",
    "-miphoneos-version-min=7.0",
    "-isysroot", SDK_PATH,
    "-I" + INCLUDE_DIR,
    "-I" + SRC_DIR,
    "-I" + os.path.join(SRC_DIR, "settings"),
    "-I" + os.path.join(SRC_DIR, "fixes"),
    "-I" + os.path.join(SRC_DIR, "features"),
    "-framework", "Foundation",
    "-framework", "UIKit",
    "-framework", "CoreGraphics",
    "-framework", "QuartzCore",
    "-framework", "CoreFoundation",
    "-framework", "Security",
    "-lobjc",
    "-fno-objc-arc",
    "-fno-exceptions",
    "-dynamiclib",
    "-Wno-deprecated-declarations",
    "-Wno-unguarded-availability-new",
    "-install_name", "/Library/MobileSubstrate/DynamicLibraries/aa-xp.dylib",
    "-O0",
    "-o", out_dylib
] + m_files, check=True)

with open(out_dylib, "rb") as f:
    data = bytearray(f.read())

LC_SEGMENT = 0x1
LC_VERSION_MIN_IPHONEOS = 0x25
ncmds = struct.unpack_from("<I", data, 16)[0]
p = 28
ver_patches = 0
imageinfo_patches = 0
thumb_patches = 0

for _ in range(ncmds):
    cmd, cmdsz = struct.unpack_from("<II", data, p)
    if cmd == LC_VERSION_MIN_IPHONEOS and cmdsz == 16:
        struct.pack_into("<I", data, p + 8, 0x00070000)
        ver_patches += 1
    elif cmd == LC_SEGMENT:
        nsects = struct.unpack_from("<I", data, p + 48)[0]
        sh = p + 56
        for s in range(nsects):
            so = sh + s * 68
            sname = data[so:so + 16].split(b"\x00")[0]
            if sname == b"__objc_imageinfo":
                sec_off = struct.unpack_from("<I", data, so + 40)[0]
                flags_off = sec_off + 4
                flags = struct.unpack_from("<I", data, flags_off)[0]
                if flags & 0x40:
                    struct.pack_into("<I", data, flags_off, flags & ~0x40)
                    imageinfo_patches += 1
            elif sname == b"__mod_init_func":
                sec_sz = struct.unpack_from("<I", data, so + 36)[0]
                sec_off = struct.unpack_from("<I", data, so + 40)[0]
                for pp in range(sec_sz // 4):
                    poff = sec_off + pp * 4
                    pval = struct.unpack_from("<I", data, poff)[0]
                    if pval and not (pval & 1):
                        struct.pack_into("<I", data, poff, pval | 1)
                        thumb_patches += 1
    p += cmdsz

with open(out_dylib, "wb") as f:
    f.write(data)

print(f"Patched: ver={ver_patches}, imageinfo={imageinfo_patches}, thumb={thumb_patches}")
print("Build successful:", out_dylib)
subprocess.run(["lipo", "-info", out_dylib], check=True)
subprocess.run(["otool", "-L", out_dylib], check=True)
