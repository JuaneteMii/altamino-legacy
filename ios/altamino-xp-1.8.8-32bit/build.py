#!/usr/bin/env python3
import subprocess
import os
import struct
import io
import tarfile
import zipfile
import shutil

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
SCRATCH_DIR = "/Users/juanetemii/.gemini/antigravity/scratch/altamino-xp"
LOGOS_BIN = os.path.join(SCRATCH_DIR, "logos/bin/logos.pl")
SDK_PATH = os.path.join(SCRATCH_DIR, "sdk/iPhoneOS14.5.sdk")
BUILD_DIR = os.path.join(BASE_DIR, "build")
INCLUDE_DIR = os.path.join(BASE_DIR, "include")
OUT_DIR = os.path.dirname(BASE_DIR)
IPA_SRC = os.path.join(OUT_DIR, "com.narvii.master-iOS7.0-(Clutch-2.0.4).ipa")

os.makedirs(BUILD_DIR, exist_ok=True)
os.makedirs(INCLUDE_DIR, exist_ok=True)

# 1. substrate.h & runtime stub (includes backward-compatibility shims for iOS 7/8)
substrate_h = """#ifndef SUBSTRATE_H
#define SUBSTRATE_H

#import <Foundation/Foundation.h>
#import <objc/runtime.h>

#ifdef __cplusplus
extern "C" {
#endif

void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);

#ifdef __cplusplus
}
#endif

#endif
"""
with open(os.path.join(INCLUDE_DIR, "substrate.h"), "w") as f:
    f.write(substrate_h)

stub_m = """#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

// Shims for symbols introduced in iOS 9+ that clang ARC emits
id objc_alloc(Class cls) {
    if (!cls) return nil;
    return ((id (*)(id, SEL))objc_msgSend)((id)cls, sel_registerName("alloc"));
}

id objc_alloc_init(Class cls) {
    if (!cls) return nil;
    id obj = ((id (*)(id, SEL))objc_msgSend)((id)cls, sel_registerName("alloc"));
    return ((id (*)(id, SEL))objc_msgSend)(obj, sel_registerName("init"));
}

void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old) {
    if (!_class || !message) return;
    Method m = class_getInstanceMethod(_class, message);
    if (!m) {
        m = class_getClassMethod(_class, message);
    }
    if (!m) {
        if (class_addMethod(_class, message, hook, "c@:@@")) {
            return;
        }
        m = class_getInstanceMethod(_class, message);
    }
    if (!m) return;
    
    const char *types = method_getTypeEncoding(m);
    if (class_addMethod(_class, message, hook, types)) {
        if (old) *old = method_getImplementation(m);
    } else {
        IMP prev = method_setImplementation(m, hook);
        if (old) *old = prev;
    }
}
"""
stub_path = os.path.join(BUILD_DIR, "substrate_stub.m")
with open(stub_path, "w") as f:
    f.write(stub_m)

source_files = [
    "src/Redirection.x"
]

m_files = [stub_path]

for src in source_files:
    src_path = os.path.join(BASE_DIR, src)
    stem = os.path.splitext(os.path.basename(src))[0]
    out_m = os.path.join(BUILD_DIR, stem + ".m")
    
    res = subprocess.run([LOGOS_BIN, src_path], capture_output=True, text=True, check=True)
    code = res.stdout.replace('__asm__(".linker_option \\"-framework\\", \\"CydiaSubstrate\\"");', '')
    with open(out_m, "w") as f:
        f.write(code)
    m_files.append(out_m)

out_dylib = os.path.join(BUILD_DIR, "aa-xp.dylib")
cmd = [
    "clang",
    # Use miphoneos-version-min instead of -target ios9.0:
    # This prevents clang from emitting objc_alloc / objc_alloc_init / objc_retain_autorelease
    # which are iOS 9+ only and cause dyld to crash before main() even runs.
    "-arch", "armv7",
    "-miphoneos-version-min=7.0",
    "-isysroot", SDK_PATH,
    "-I" + INCLUDE_DIR,
    "-framework", "Foundation",
    "-framework", "CoreFoundation",
    "-lobjc",
    # NO -fobjc-arc: ARC with miphoneos-version-min=7.0 still emits objc_retain/release
    # which may reference symbols not in iOS 7/8's libobjc. Use MRC instead.
    "-fno-objc-arc",
    "-fno-exceptions",
    "-dynamiclib",
    "-install_name", "/Library/MobileSubstrate/DynamicLibraries/aa-xp.dylib",
    "-O0",   # Debug: no optimisation to avoid ARC optimisation passes emitting new symbols
    "-o", out_dylib
] + m_files

subprocess.run(cmd, check=True)

# With -miphoneos-version-min=7.0, LC_VERSION_MIN_IPHONEOS is already 7.0 — verify
with open(out_dylib, "rb") as f:
    data = bytearray(f.read())

LC_VERSION_MIN_IPHONEOS = 0x25
patched = 0
for i in range(0, len(data) - 16, 4):
    c, csz = struct.unpack_from("<II", data, i)
    if c == LC_VERSION_MIN_IPHONEOS and csz == 16:
        ver = struct.unpack_from("<I", data, i + 8)[0]
        if ver != 0x00070000:
            struct.pack_into("<I", data, i + 8, 0x00070000)
            patched += 1

with open(out_dylib, "wb") as f:
    f.write(data)

print(f"Build successful: {out_dylib} (patched {patched} LC_VERSION_MIN_IPHONEOS headers)")

# ── Patch __objc_imageinfo flags: clear bit 0x40 ──────────────────────────────
# The 0x40 flag is set by clang even with -fno-objc-arc.
# On iOS 7/8's ObjC runtime this causes image validation differences vs Main (flags=0x00000000).
# We find the __objc_imageinfo section by parsing the Mach-O load commands properly.

def patch_imageinfo_in_slice(data, slice_offset):
    """
    Parse a 32-bit Mach-O slice and clear 0x40 from __objc_imageinfo flags.
    segment_command (32-bit) layout:
      cmd(0) cmdsize(4) segname[16](8) vmaddr(24) vmsize(28)
      fileoff(32) filesize(36) maxprot(40) initprot(44) nsects(48) flags(52)
    section (32-bit) layout:
      sectname[16](0) segname[16](16) addr(32) size(36) offset(40) ...
    Wait — section 32-bit layout:
      sectname[16](0) segname[16](16) addr(32) size(36) offset(40) align(44)...
    Actually from Apple headers:
      sectname[16], segname[16], addr(uint32), size(uint32), offset(uint32), align, reloff, nreloc, flags, reserved1, reserved2
      = 16+16+4+4+4+4+4+4+4+4+4 = 68 bytes. offset is at byte 32+4=... let's count:
      0:sectname(16), 16:segname(16), 32:addr(4), 36:size(4), 40:offset(4), 44:align(4)...
    """
    patches = 0
    magic = struct.unpack_from("<I", data, slice_offset)[0]
    if magic != 0xFEEDFACE:
        return patches
    hdr_size = 28  # sizeof(mach_header) for 32-bit
    ncmds = struct.unpack_from("<I", data, slice_offset + 16)[0]
    pos = slice_offset + hdr_size
    for _ in range(ncmds):
        cmd, cmdsz = struct.unpack_from("<II", data, pos)
        if cmd == 0x1:  # LC_SEGMENT (32-bit)
            # nsects is at offset 48 within the segment_command structure
            nsects = struct.unpack_from("<I", data, pos + 48)[0]
            # section headers start at offset 56 (sizeof segment_command = 56)
            sect_hdr = pos + 56
            sect_sz  = 68  # sizeof(section) for 32-bit
            for s in range(nsects):
                so = sect_hdr + s * sect_sz
                sname = data[so:so+16].rstrip(b'\x00').decode('latin1', errors='replace')
                if sname == '__objc_imageinfo':
                    # section.offset (at so+40) is the file offset within the slice
                    # (relative to slice start, NOT to fat start)
                    sect_rel_off = struct.unpack_from("<I", data, so + 40)[0]
                    flags_abs = slice_offset + sect_rel_off + 4
                    if flags_abs + 4 <= len(data):
                        flags = struct.unpack_from("<I", data, flags_abs)[0]
                        if flags & 0x40:
                            struct.pack_into("<I", data, flags_abs, flags & ~0x40)
                            patches += 1
        pos += cmdsz
    return patches

with open(out_dylib, "rb") as f:
    data = bytearray(f.read())

imageinfo_patches = 0
fat_magic = struct.unpack_from(">I", data, 0)[0]
if fat_magic == 0xCAFEBABE:
    nfat = struct.unpack_from(">I", data, 4)[0]
    for i in range(nfat):
        arch_off = 8 + i * 20
        slice_offset = struct.unpack_from(">I", data, arch_off + 8)[0]
        imageinfo_patches += patch_imageinfo_in_slice(data, slice_offset)
else:
    imageinfo_patches += patch_imageinfo_in_slice(data, 0)

with open(out_dylib, "wb") as f:
    f.write(data)

print(f"  __objc_imageinfo: cleared 0x40 flag in {imageinfo_patches} slice(s)")

# ── Patch __mod_init_func: add Thumb bit (+1) to all function pointers ─────────
# The clang/ld64 linker emits __mod_init_func pointers WITHOUT the Thumb bit (bit 0).
# In a normal Mach-O the dyld rebase table corrects this at load time, but our dylib
# has no rebase entries for __mod_init_func (clang omits them when targeting armv7
# with -miphoneos-version-min).  Without bit 0 set, dyld calls the constructor in
# ARM mode instead of Thumb mode → the CPU sees Thumb opcodes as ARM → SIGILL.
# Fix: OR every pointer in __mod_init_func with 1 (safe — this is the standard Thumb
# calling convention, identical to what the runtime does for interworking).

with open(out_dylib, "rb") as f:
    data = bytearray(f.read())

thumb_patches = 0
fat_magic_b = struct.unpack_from(">I", data, 0)[0]
n_fat = struct.unpack_from(">I", data, 4)[0] if fat_magic_b == 0xCAFEBABE else 1

for i in range(n_fat):
    if fat_magic_b == 0xCAFEBABE:
        slice_off_b = struct.unpack_from(">I", data, 8 + i * 20 + 8)[0]
    else:
        slice_off_b = 0
    h = slice_off_b
    hdr_sz = 28
    nc = struct.unpack_from("<I", data, h + 16)[0]
    p = h + hdr_sz
    for _ in range(nc):
        cmd_b, cmdsz_b = struct.unpack_from("<II", data, p)
        if cmd_b == 0x1:  # LC_SEGMENT 32-bit
            nsects_b = struct.unpack_from("<I", data, p + 48)[0]
            sh = p + 56
            for s in range(nsects_b):
                so_b = sh + s * 68
                sn = data[so_b:so_b+16].rstrip(b'\x00').decode('latin1', errors='replace')
                if sn == '__mod_init_func':
                    sec_file_off = struct.unpack_from("<I", data, so_b + 40)[0]
                    sec_sz_b = struct.unpack_from("<I", data, so_b + 36)[0]
                    abs_b = slice_off_b + sec_file_off
                    for pp in range(sec_sz_b // 4):
                        poff = abs_b + pp * 4
                        pval = struct.unpack_from("<I", data, poff)[0]
                        if pval and not (pval & 1):
                            struct.pack_into("<I", data, poff, pval | 1)
                            thumb_patches += 1
        p += cmdsz_b

with open(out_dylib, "wb") as f:
    f.write(data)

print(f"  __mod_init_func: added Thumb bit to {thumb_patches} constructor pointer(s)")

# ── Package .deb ───────────────────────────────────────────────────────────────
print("\n=== Packaging Debian package (.deb) ===")
deb_work = f"{SCRATCH_DIR}/deb_32_final"
shutil.rmtree(deb_work, ignore_errors=True)
os.makedirs(deb_work)

data_dir = f"{deb_work}/data"
dylib_dest = f"{data_dir}/Library/MobileSubstrate/DynamicLibraries"
os.makedirs(dylib_dest, exist_ok=True)
shutil.copy2(out_dylib, f"{dylib_dest}/aa-xp.dylib")

plist = '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Filter</key>
    <dict>
        <key>Bundles</key>
        <array>
            <string>com.narvii.master</string>
        </array>
    </dict>
</dict>
</plist>'''
with open(f"{dylib_dest}/aa-xp.plist", "w") as f:
    f.write(plist)

ctrl_dir = f"{deb_work}/control"
os.makedirs(ctrl_dir, exist_ok=True)
ctrl_text = """Package: com.altamino.xp
Name: AltAmino XPerience (Amino 1.8.8 iOS 7/8 32-bit)
Version: 1.2.12-legacy-32bit
Architecture: iphoneos-arm
Description: AltAmino XP adapted for 32-bit legacy Amino 1.8.8 on iOS 7.0+! Redirects to AltAmino, fixes device IDs, User-Agent, RSA signatures and auth.
Maintainer: AltAmino / azureshader
Author: azureshader
Section: Tweaks
Depends: mobilesubstrate (>= 0.9.5000)
"""
with open(f"{ctrl_dir}/control", "w") as f:
    f.write(ctrl_text)

def make_clean_tar(src_dir):
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz", format=tarfile.USTAR_FORMAT) as tar:
        root_ti = tarfile.TarInfo("./")
        root_ti.type = tarfile.DIRTYPE
        root_ti.mode = 0o755
        root_ti.uid = 0
        root_ti.gid = 0
        root_ti.uname = "root"
        root_ti.gname = "wheel"
        root_ti.mtime = 1473713542
        root_ti.pax_headers = {}
        tar.addfile(root_ti)

        for root, dirs, files in os.walk(src_dir):
            dirs.sort()
            files.sort()
            for d in dirs:
                p = os.path.join(root, d)
                rel = os.path.relpath(p, src_dir)
                ti = tarfile.TarInfo(f"./{rel}")
                ti.type = tarfile.DIRTYPE
                ti.mode = 0o755
                ti.uid = 0
                ti.gid = 0
                ti.uname = "root"
                ti.gname = "wheel"
                ti.mtime = 1473713542
                ti.pax_headers = {}
                tar.addfile(ti)
            for f in files:
                p = os.path.join(root, f)
                rel = os.path.relpath(p, src_dir)
                ti = tarfile.TarInfo(f"./{rel}")
                ti.type = tarfile.REGTYPE
                st = os.stat(p)
                ti.size = st.st_size
                ti.mode = 0o755 if rel.endswith('.dylib') else 0o644
                ti.uid = 0
                ti.gid = 0
                ti.uname = "root"
                ti.gname = "wheel"
                ti.mtime = 1473713542
                ti.pax_headers = {}
                with open(p, "rb") as fp:
                    tar.addfile(ti, fp)
    return buf.getvalue()

def build_deb_archive(control_bytes, data_bytes, out_path):
    def ar_member(name, content):
        hdr = f"{name:<16}{1473713542:<12}{0:<6}{0:<6}{100644:<8}{len(content):<10}`\n".encode("latin1")
        padded_content = content + (b"\n" if len(content) % 2 != 0 else b"")
        return hdr + padded_content

    ar_data = b"!<arch>\n"
    ar_data += ar_member("debian-binary", b"2.0\n")
    ar_data += ar_member("control.tar.gz", control_bytes)
    ar_data += ar_member("data.tar.gz", data_bytes)
    
    with open(out_path, "wb") as f:
        f.write(ar_data)

deb_out = os.path.join(OUT_DIR, "com.altamino.xp_1.0.0-1.8.8_iphoneos-arm.deb")
ctrl_bytes = make_clean_tar(f"{deb_work}/control")
data_bytes = make_clean_tar(f"{deb_work}/data")
build_deb_archive(ctrl_bytes, data_bytes, deb_out)
print(f"  ✅ Built .deb: {deb_out} ({os.path.getsize(deb_out)} bytes)")

# ── Package pre-injected IPA ───────────────────────────────────────────────────
print("\n=== Packaging pre-injected 32-bit IPA ===")
ipa_work = f"{SCRATCH_DIR}/ipa_32_clean"
shutil.rmtree(ipa_work, ignore_errors=True)
os.makedirs(ipa_work)

with zipfile.ZipFile(IPA_SRC, "r") as z:
    z.extractall(ipa_work)

payload_dir = f"{ipa_work}/Payload"
app_name = next(d for d in os.listdir(payload_dir) if d.endswith(".app"))
app_dir  = f"{payload_dir}/{app_name}"

bundled_dylib = f"{app_dir}/aa-xp.dylib"
shutil.copy2(out_dylib, bundled_dylib)
subprocess.run([
    "install_name_tool",
    "-id", "@executable_path/aa-xp.dylib",
    bundled_dylib
], check=True)

main_bin = f"{app_dir}/Main"
with open(main_bin, "rb") as f:
    bin_data = bytearray(f.read())

offset = 0x4000
pos = offset + 28
ncmds = struct.unpack_from('<I', bin_data, offset+16)[0]

replaced = False
for i in range(ncmds):
    cmd, cmdsz = struct.unpack_from('<II', bin_data, pos)
    if cmd in (0xc, 0x18, 0x80000018):
        str_off = struct.unpack_from('<I', bin_data, pos+8)[0]
        dylib_name = bin_data[pos+str_off:pos+cmdsz].split(b'\x00')[0].decode('latin1')
        if "UserNotifications" in dylib_name:
            print(f"  Found weak UserNotifications at pos={hex(pos)}, size={cmdsz}")
            new_name = b"@executable_path/aa-xp.dylib\x00"
            hdr_size = 24
            name_padded = new_name.ljust(cmdsz - hdr_size, b'\x00')
            new_cmd = struct.pack("<IIIIII",
                0x0000000C, cmdsz, # LC_LOAD_DYLIB
                hdr_size, 1, 0x00010000, 0x00010000
            ) + name_padded
            bin_data[pos:pos+cmdsz] = new_cmd
            replaced = True
            break
    pos += cmdsz

assert replaced, "Failed to find UserNotifications command to replace!"

with open(main_bin, "wb") as f:
    f.write(bin_data)
print("  ✅ Patched Main binary: replaced unused weak dylib with @executable_path/aa-xp.dylib")

ipa_out = os.path.join(OUT_DIR, "com.narvii.master_1.8.8_altamino_patched.ipa")
if os.path.exists(ipa_out):
    os.remove(ipa_out)

with zipfile.ZipFile(ipa_out, "w", zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk(ipa_work):
        for file in files:
            fp = os.path.join(root, file)
            arc = os.path.relpath(fp, ipa_work)
            z.write(fp, arc)

size_mb = os.path.getsize(ipa_out) / 1024 / 1024
print(f"  ✅ Built patched IPA: {ipa_out} ({size_mb:.1f} MB)")
print("=== COMPLETE ===")
