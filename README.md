# AltAmino Legacy


**AltAmino Legacy** is an open-source collection of patches, Objective-C tweaks, Smali implementations, and tooling to revive classic **Narvii / Amino** clients (2016–2020) on **iOS** and **Android** against the [AltAmino](https://altamino.top) backend (`service.altamino.top`).
All credits go to the AltAmino team developing and maintaining the AltAmino project and servers.

This is very experimental, expect all kind of bugs. Please don't report bugs from AltAmino Legacy to AltAmino as this is an unofficial repo.

---

## Supported Clients

It should be compatible with a lot of versions both on Android and iOS, however I have only tested this on Amino 1.8.8 on a 32bit iPhone 5, 2.5.6/2.5.7 on an 64bit iPhone 6, 1.0 and 1.8 on a Galaxy S4 and 2.6 and 3.4 on a Galaxy S7 Edge.

---

## AltAmino Legacy Patcher (Android App)

You no longer need a PC or `apktool` to patch Android APKs! **AltAmino Legacy Patcher** is a native Android app (`Android 5.0+`) that patches and signs classic Amino APKs directly on your phone:

- **Download latest APK:** [AltAmino Legacy Patcher v1.0.5 (GitHub Release)](https://github.com/JuaneteMii/altamino-legacy/releases/tag/patcher-v1.0.5)
- **Automatic APK detection:** Reads the APK version and automatically detects whether it is a **Master** (`com.narvii.amino.master`) or **Community (`x`)** app.
- **One-tap Master patching:** Master APKs are patched immediately without extra steps.
- **Automatic Community conversion:** For standalone Community (`x`) APKs, paste any AltAmino community link (or ID like `24` / `x24`) and the patcher automatically resolves the **Community ID**, fetches `community.json`, and updates the **app name** and **launcher icon** to match the community.
- **Side-by-side coexistence:** Assigns a unique package ID per version and community (`com.altamino.master.v<ver>` or `com.altamino.x<id>.v<ver>`) so you can keep as many patched versions installed at the same time as you want.
- **Custom server domain:** Quickly switch between `altamino.top`, `mirror.altamino.top`, or any custom domain.
- **100% on-device:** Uses `smali-dexlib2`, `ARSCLib`, and Google `apksig` (v1/v2/v3 signing) natively on Android, with automatic **English & Spanish** UI.

---

## How It Works (Technical Overview)

Legacy Narvii clients fail against modern AltAmino servers for several protocol and compatibility reasons. **AltAmino Legacy** bridges every gap:

1. **Host & HTTPS Redirection**
   - Redirects `*.narvii.com` and `*.aminoapps.com` to `*.altamino.top` and upgrades `http://` to `https://` (AltAmino enforces HTTPS and returns `301` on plain HTTP).
   - For 2016 clients (`1.0`/`1.1`), remaps legacy `/account/login` and `/account/logout` endpoints to `/auth/login` and `/auth/logout`.

2. **Device ID (`NDCDEVICEID`) — `0x19` HMAC-SHA1**
   - Modern AltAmino rejects legacy `0x01`/`0x42` device IDs.
   - Generates and persists a compliant 80-character uppercase hex `NDCDEVICEID` with prefix `0x19` + 19 random bytes + 20-byte HMAC-SHA1 signature.
   - On Android, `NativeHelper.smali` replaces the JNI `libnh.so` implementation directly in pure Smali/Java (`javax.crypto.Mac`).

3. **Message Signature (`NDC-MSG-SIG`) & Fresh `timestamp`**
   - Recalculates `NDC-MSG-SIG` (`Base64(0x19 || HMAC-SHA1(body))`) on every POST payload.
   - Injects a fresh UTC millisecond `timestamp` into JSON bodies before signing to prevent `10501: Request is expired`.
   - On iOS 2.5.x, hooks both `NSMutableURLRequest` (`setHTTPBody:`, `setAllHTTPHeaderFields:`) and the concrete class-cluster subclass `__NSURLSessionLocal` (`dataTaskWithRequest:`, `uploadTaskWithRequest:fromData:`).

4. **Strict Header & Auth Compatibility**
   - **User-Agent:** Spoofs a supported client version (`Apple iPhone14,2 iOS v16.7.10 Main/3.29.0` on iOS; `Dalvik/2.1.0 (...; com.narvii.amino.master/3.5.35161)` on Android) to pass status `100` client checks.
   - **`AUID` Header:** Legacy 1.x clients do not send the `AUID` header alongside `NDCAUTH: sid=...`, causing `105: Session is invalid`. The patches capture `auid` from login responses and inject it automatically on authenticated HTTP & WebSocket requests.
   - **`Content-Type` Whitelist:** Legacy iOS 2.5.x sends `application/json; encoding=utf-8`, which AltAmino's middleware rejects with `103: Invalid request`. Normalized to exact `application/json; charset=utf-8`.
   - **Login `secret` Prefix:** Ensures plaintext passwords carry the `"0 "` prefix expected by `/auth/login` (and maps `identity` → `email` on older payloads).

5. **Server RSA Signature Verification Bypass**
   - Bypasses Narvii's hardcoded RSA public-key check (`-[NSData verifyRSASignature:certData:]` → `YES` on iOS; `verifySig` → `true` on Android) and patches API status `270` verification flags.

6. **iOS Chat Crash Protection (`NilKeyCrashFix`)**
   - Guards `__NSDictionaryM` (`setObject:forKeyedSubscript:`, `setObject:forKey:`, `removeObjectForKey:`), `__NSArrayM` (`insertObject:atIndex:`, `addObject:`, `replaceObjectAtIndex:withObject:`, `setObject:atIndexedSubscript:`), and `__NSSetM` (`addObject:`) against `nil` keys/objects.
   - Prevents fatal `NSInvalidArgumentException` crashes on iOS when the server returns `"Default"` chat bubbles with empty `config: {}` / `null` fields.

7. **Standalone Community Conversion & Side-by-Side Coexistence**
   - Fetches live `assets/community.json` for any target `ndcId` from AltAmino and overrides `PackageUtils.getCommunityIdFromPackageName()`.
   - Renames Android `package`, custom permissions (`ACCESS_ACCOUNT`, `C2D_MESSAGE`), and `ContentProvider` authorities so multiple versions and communities coexist on the same device.

8. **Upstream `altamino/ios-xp` v1.2.0+ Features & iOS 12 Compatibility**
   - Integrates the latest upstream `altamino/ios-xp` improvements: in-app Settings / Mod Menu (`AASettings`), chat reactions, spoilers, albums, view-once media, chat personas, dice results, bulk check-in, Profile Studio/effects, AltTeam badges, faster message sending (`AppAttestFastFail`), chat cursor fix, community/chat icon fix, profile save fix, share links fix, voice chat fixes, and Discover feed launch cache.
   - Includes `iOS12Compat.m`, a lightweight runtime UIKit shim providing safe fallbacks for iOS 13+ dynamic colors and SF Symbols (`systemImageNamed:`) so the updated tweak runs smoothly on iOS 12 as well.

---

## Repository Structure

```text
AltAmino-Legacy/
├── README.md
├── LICENSE
├── ios/
│   ├── altamino-xp-2.5.x/       # Universal arm64/arm64e (iOS 11+) Substrate-free tweak (ios-xp v1.2.0+)
│   │   ├── src/
│   │   ├── substrate_stub.m
│   │   ├── iOS12Compat.m
│   │   ├── aa-xp.plist
│   │   ├── control
│   │   └── build.py
│   ├── altamino-xp-1.8.8-32bit/ # 32-bit armv7 tweak for iOS 7/8 (iPhone 5)
│   │   ├── src/
│   │   └── build.py
│   └── nil-key-crash-fix/       # Standalone pure-ObjC NilKeyCrashFix.dylib (for 3.29.0+)
│       ├── NilKeyCrashFix.m
│       └── build.sh
└── android/
    ├── patcher-app/             # Native Android on-device APK Patcher app (Gradle project)
    ├── smali/
    │   ├── v1.8-v3.4/NativeHelper.smali
    │   └── v1.0-v1.1/NativeHelper.smali
    └── scripts/
        └── patch_amino_apk.py   # CLI APK patcher (Master & Standalone)
```

---

## Building & Usage

### iOS (2.5.x Tweak — Substrate-free, iOS 11+)
Requires `clang` (macOS/Xcode Command Line Tools), an iOS SDK (`iPhoneOS14.5.sdk`), and `logos.pl` from Theos:
```bash
cd ios/altamino-xp-2.5.x
IOS_SDK=/path/to/iPhoneOS14.5.sdk LOGOS_BIN=/path/to/logos.pl python3 build.py
```
This outputs a universal `arm64` (minOS 11.0) + `arm64e` (minOS 14.0) `build/aa-xp.dylib` with **zero** `CydiaSubstrate.framework` or Swift dependency—compatible with Cydia Substrate, Substitute, ElleKit, TrollFools, and IPA injection.


### Android (Master & Standalone APKs)
Requires `apktool`, `python3`, and `uber-apk-signer`:
```bash
# 1. Decompile your Amino APK
apktool d -f original.apk -o workdir

# 2. Patch for AltAmino (add --ndc-id and --package for standalone communities)
python3 android/scripts/patch_amino_apk.py workdir --ndc-id 24 --package com.altamino.amino.x24

# 3. Rebuild and sign
apktool b workdir -o patched-unsigned.apk
java -jar uber-apk-signer.jar -a patched-unsigned.apk -o signed/
```

> [!TIP]
> **Android 5.0 / 5.1 TLS Note:** Older Android 5 devices lack modern root CAs needed for Cloudflare/Google Trust Services (`GTS Root R4` and `ISRG Root X1`). Install `gtsr4.crt` and `isrgrootx1.crt` via *Settings → Security → Install from storage* if you see TLS handshake errors on Android 5.

---

## License

MIT License — see [LICENSE](LICENSE).
