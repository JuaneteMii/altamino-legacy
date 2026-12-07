#!/usr/bin/env bash
set -euo pipefail

# Build standalone NilKeyCrashFix.dylib (universal arm64 + arm64e, pure ObjC, zero Substrate dependency)
# Usage: IOS_SDK=/path/to/iPhoneOS14.5.sdk ./build.sh

SDK="${IOS_SDK:-$(xcrun --sdk iphoneos --show-sdk-path 2>/dev/null || true)}"
if [ -z "$SDK" ] || [ ! -d "$SDK" ]; then
    echo "Error: Set IOS_SDK=/path/to/iPhoneOS.sdk"
    exit 1
fi

mkdir -p build

clang -target arm64-apple-ios11.0 -isysroot "$SDK" \
    -dynamiclib -fobjc-arc -O2 -Wall \
    -install_name "@executable_path/Frameworks/NilKeyCrashFix.dylib" \
    -compatibility_version 1.0.0 -current_version 1.0.0 \
    -framework Foundation \
    NilKeyCrashFix.m -o build/NilKeyCrashFix_arm64.dylib

clang -target arm64e-apple-ios14.0 -isysroot "$SDK" \
    -dynamiclib -fobjc-arc -O2 -Wall \
    -install_name "@executable_path/Frameworks/NilKeyCrashFix.dylib" \
    -compatibility_version 1.0.0 -current_version 1.0.0 \
    -framework Foundation \
    NilKeyCrashFix.m -o build/NilKeyCrashFix_arm64e.dylib

lipo -create build/NilKeyCrashFix_arm64.dylib build/NilKeyCrashFix_arm64e.dylib \
    -output build/NilKeyCrashFix.dylib
codesign -f -s - build/NilKeyCrashFix.dylib
chmod 755 build/NilKeyCrashFix.dylib

echo "Built: build/NilKeyCrashFix.dylib"
