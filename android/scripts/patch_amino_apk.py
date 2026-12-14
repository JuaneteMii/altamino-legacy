#!/usr/bin/env python3
"""
AltAmino Legacy — Android APK Patcher (for Amino 2.1 - 3.4 Master & Standalone APKs)

Applies:
  - Host redirection (.narvii.com -> .altamino.top, forced https://)
  - Compliant User-Agent (3.5.35161)
  - Pure Smali NativeHelper (0x19 HMAC-SHA1 NDCDEVICEID & NDC-MSG-SIG)
  - RSA verifySig bypass
  - Optional standalone community ID override (--ndc-id) + live community.json fetch
  - Optional package ID rename (--package) so multiple versions coexist

Requirements: apktool, python3, and uber-apk-signer (or apksigner).
"""
import argparse
import hashlib
import hmac
import json
import os
import re
import shutil
import urllib.request


USER_AGENT = "Dalvik/2.1.0 (Linux; U; Android 13; SM-G991B Build/TP1A.220624.014; com.narvii.amino.master/3.5.35161)"
DEVICE_KEY = bytes.fromhex("e7309ecc0953c6fa60005b2765f99dbbc965c8e9")


def generate_device_id() -> str:
    raw = b"\x19" + os.urandom(19)
    mac = hmac.new(DEVICE_KEY, raw, hashlib.sha1).digest()
    return (raw + mac).hex().upper()


def fetch_community_json(ndc_id: int, out_path: str) -> None:
    url = f"https://service.altamino.top/api/v1/g/s/community/info?ndcId={ndc_id}"
    req = urllib.request.Request(url, headers={
        "User-Agent": USER_AGENT,
        "NDCDEVICEID": generate_device_id(),
    })
    with urllib.request.urlopen(req, timeout=15) as r:
        body = r.read().decode("utf-8")
    data = json.loads(body)
    if data.get("api:statuscode") != 0:
        raise RuntimeError(f"AltAmino API error for ndcId={ndc_id}: {data}")
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(body)
    print(f"Fetched community.json for ndcId={ndc_id} ({data['community']['name']})")


def replace_in_file(path: str, old: str, new: str) -> bool:
    if not os.path.isfile(path):
        return False
    with open(path, "r", encoding="utf-8") as f:
        s = f.read()
    if old not in s:
        return False
    with open(path, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new))
    return True


def find_file(root_dir: str, rel_suffix: str):
    for root, _, files in os.walk(root_dir):
        for fn in files:
            full = os.path.join(root, fn)
            if full.endswith(rel_suffix):
                return full
    return None


def patch_decompiled_dir(app_dir: str, native_helper_smali: str, ndc_id=None, new_pkg=None):
    # 1. Replace NativeHelper.smali
    nh_target = find_file(app_dir, "com/narvii/util/NativeHelper.smali")
    if nh_target:
        shutil.copy2(native_helper_smali, nh_target)
        print("Patched NativeHelper.smali:", nh_target)

    # 2. Host redirection (.narvii.com -> .altamino.top)
    for suffix in [
        "com/narvii/app/NVApplication.smali",
        "com/narvii/app/AminoApplication.smali",
        "com/narvii/app/incubator/IncubatorApplication.smali",
        "com/narvii/amino/BuildConfig.smali",
    ]:
        p = find_file(app_dir, suffix)
        if p:
            replace_in_file(p, '".narvii.com"', '".altamino.top"')

    # 3. ApiRequest$Builder: force https:// and altamino.top
    p_builder = find_file(app_dir, "com/narvii/util/http/ApiRequest$Builder.smali")
    if p_builder:
        replace_in_file(p_builder, '"service.narvii.com"', '"service.altamino.top"')
        replace_in_file(p_builder, '"up1.narvii.com"', '"up1.altamino.top"')
        replace_in_file(p_builder, '"http://"', '"https://"')

    # 4. ApiService: regex + User-Agent
    p_api = find_file(app_dir, "com/narvii/util/http/ApiService.smali")
    if p_api:
        replace_in_file(p_api, r'^(https?)://([a-zA-Z\\d-_]*).narvii.com(/.*)$', r'^(https?)://([a-zA-Z\\d-_]*).altamino.top(/.*)$')
        with open(p_api, "r", encoding="utf-8") as f:
            s = f.read()
        ua_pat = r'\.method public static userAgent\(Lcom/narvii/app/NVContext;\)Ljava/lang/String;.*?\.end method'
        ua_rep = (
            '.method public static userAgent(Lcom/narvii/app/NVContext;)Ljava/lang/String;\n'
            '    .locals 1\n\n'
            f'    const-string v0, "{USER_AGENT}"\n\n'
            '    return-object v0\n'
            '.end method'
        )
        s2, n = re.subn(ua_pat, ua_rep, s, count=1, flags=re.S)
        if n == 1:
            with open(p_api, "w", encoding="utf-8") as f:
                f.write(s2)
            print("Patched ApiService.userAgent()")

    # 5. WrappedRequest: bypass verifySig
    p_wr = find_file(app_dir, "com/narvii/util/http/ApiService$WrappedRequest.smali")
    if p_wr:
        with open(p_wr, "r", encoding="utf-8") as f:
            s = f.read()
        vs_pat = r'\.method private verifySig\(\[BLjava/lang/String;\)Z.*?\.end method'
        vs_rep = (
            '.method private verifySig([BLjava/lang/String;)Z\n'
            '    .locals 1\n\n'
            '    const/4 v0, 0x1\n\n'
            '    return v0\n'
            '.end method'
        )
        s2, n = re.subn(vs_pat, vs_rep, s, count=1, flags=re.S)
        if n == 1:
            with open(p_wr, "w", encoding="utf-8") as f:
                f.write(s2)
            print("Patched ApiService$WrappedRequest.verifySig() -> true")

    # 5b. Keep built-in default home background & primary color (ignore AltAmino dark hallway override)
    p_prefs = find_file(app_dir, "com/narvii/util/PreferencesHelper.smali")
    if p_prefs:
        with open(p_prefs, "r", encoding="utf-8") as f:
            s = f.read()
        s, n1 = re.subn(
            r'\.method public getMasterMediaList\(\)Ljava/util/List;.*?\.end method',
            '.method public getMasterMediaList()Ljava/util/List;\n    .locals 1\n\n    const/4 v0, 0x0\n\n    return-object v0\n.end method',
            s, count=1, flags=re.S
        )
        s, n2 = re.subn(
            r'\.method public getMasterThemeColor\(\)I.*?\.end method',
            '.method public getMasterThemeColor()I\n    .locals 1\n\n    const/4 v0, -0x1\n\n    return v0\n.end method',
            s, count=1, flags=re.S
        )
        if n1 or n2:
            with open(p_prefs, "w", encoding="utf-8") as f:
                f.write(s)
            print("Patched PreferencesHelper (default home background & primary color)")
    for root, _, files in os.walk(app_dir):
        if "/com/narvii/master" not in root and "/com/narvii/headlines" not in root:
            continue
        for fn in files:
            if fn.endswith(".smali"):
                fp = os.path.join(root, fn)
                replace_in_file(fp, '"/client-config/appearance-settings"', '"/client-config/disabled-appearance"')

    # 6. Optional standalone community ID override
    if ndc_id is not None:
        assets_json = os.path.join(app_dir, "assets", "community.json")
        if os.path.isdir(os.path.join(app_dir, "assets")):
            fetch_community_json(ndc_id, assets_json)
        p_pu = find_file(app_dir, "com/narvii/util/PackageUtils.smali")
        if p_pu:
            with open(p_pu, "r", encoding="utf-8") as f:
                s = f.read()
            pat = r'\.method public getCommunityIdFromPackageName\(\)I.*?\.end method'
            rep_m = (
                '.method public getCommunityIdFromPackageName()I\n'
                '    .locals 1\n\n'
                f'    const/16 v0, {hex(ndc_id)}\n\n'
                '    return v0\n'
                '.end method'
            )
            s2, n = re.subn(pat, rep_m, s, count=1, flags=re.S)
            if n == 1:
                with open(p_pu, "w", encoding="utf-8") as f:
                    f.write(s2)
                print(f"Patched PackageUtils.getCommunityIdFromPackageName() -> {ndc_id}")

    # 7. Optional package rename for side-by-side coexistence
    if new_pkg:
        man_path = os.path.join(app_dir, "AndroidManifest.xml")
        with open(man_path, "r", encoding="utf-8") as f:
            m = f.read()
        old_pkg_m = re.search(r'package="([^"]+)"', m)
        if old_pkg_m:
            old_pkg = old_pkg_m.group(1)
            m = m.replace(old_pkg, new_pkg)
            m = m.replace("com.narvii.amino.ACCESS_ACCOUNT", f"{new_pkg}.ACCESS_ACCOUNT")
            m = re.sub(r'com\.narvii\.amino\.account\.[^"]+', f"{new_pkg}.account", m)
            with open(man_path, "w", encoding="utf-8") as f:
                f.write(m)
            print(f"Renamed package {old_pkg} -> {new_pkg}")


def main():
    ap = argparse.ArgumentParser(description="Patch a decompiled Amino APK directory for AltAmino.")
    ap.add_argument("decompiled_dir", help="Path to apktool-decompiled APK folder")
    ap.add_argument("--ndc-id", type=int, default=None, help="Target community ID for standalone apps (e.g. 24)")
    ap.add_argument("--package", dest="new_pkg", default=None, help="New Android package ID (e.g. com.altamino.amino.x24)")
    args = ap.parse_args()

    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    nh_smali = os.path.join(repo_root, "smali", "v1.8-v3.4", "NativeHelper.smali")
    patch_decompiled_dir(args.decompiled_dir, nh_smali, ndc_id=args.ndc_id, new_pkg=args.new_pkg)
    print("Done! Now run: apktool b <dir> -o patched.apk && java -jar uber-apk-signer.jar -a patched.apk")


if __name__ == "__main__":
    main()
