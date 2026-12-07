#!/usr/bin/env python3
import subprocess
import os
import struct

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
LOGOS_BIN = os.environ.get("LOGOS_BIN", os.path.expanduser("~/theos/bin/logos.pl"))
SDK_PATH = os.environ.get("IOS_SDK", "")
BUILD_DIR = os.path.join(BASE_DIR, "build")
INCLUDE_DIR = os.path.join(BASE_DIR, "include")
FW_32 = os.path.join(SCRATCH_DIR, "fw_32")

os.makedirs(BUILD_DIR, exist_ok=True)
os.makedirs(INCLUDE_DIR, exist_ok=True)

source_files = [
    "src/Redirection.x",
    "src/fixes/ClientFix.x",
    "src/fixes/FirebaseKeychainFixes.x",
    "src/fixes/ServersNdcMsgSigIsNotExist.x",
    "src/fixes/UIIncorrectColorFix.x",
    "src/fixes/UsersSearchFix.x"
]

m_files = []

for src in source_files:
    src_path = os.path.join(BASE_DIR, src)
    stem = os.path.splitext(os.path.basename(src))[0]
    out_m = os.path.join(BUILD_DIR, stem + ".m")
    
    print(f"Pre-processing with logos: {src} -> {out_m}")
    res = subprocess.run([LOGOS_BIN, src_path], capture_output=True, text=True, check=True)
    code = res.stdout
    code = code.replace('__asm__(".linker_option \\"-framework\\", \\"CydiaSubstrate\\"");', '')
    with open(out_m, "w") as f:
        f.write(code)
    m_files.append(out_m)

out_dylib = os.path.join(BUILD_DIR, "aa-xp.dylib")
print("Compiling 32-bit universal dylib (armv7 & armv7s)...")
cmd = [
    "clang",
    "-target", "armv7-apple-ios9.0",
    "-isysroot", SDK_PATH,
    "-arch", "armv7",
    "-arch", "armv7s",
    "-I" + INCLUDE_DIR,
    "-F" + FW_32,
    "-framework", "CydiaSubstrate",
    "-framework", "Foundation",
    "-framework", "UIKit",
    "-framework", "CoreGraphics",
    "-framework", "CoreFoundation",
    "-framework", "Security",
    "-lobjc",
    "-fobjc-arc",
    "-dynamiclib",
    "-install_name", "/Library/MobileSubstrate/DynamicLibraries/aa-xp.dylib",
    "-O2",
    "-o", out_dylib
] + m_files

print("Running:", " ".join(cmd))
subprocess.run(cmd, check=True)

# Patch LC_VERSION_MIN_IPHONEOS to version 7.0 (0x00070000) for iOS 7 compatibility
print("Patching LC_VERSION_MIN_IPHONEOS to iOS 7.0...")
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

res = subprocess.run(["lipo", "-info", out_dylib], capture_output=True, text=True)
print(res.stdout.strip())
res = subprocess.run(["otool", "-L", out_dylib], capture_output=True, text=True)
print(res.stdout.strip())
