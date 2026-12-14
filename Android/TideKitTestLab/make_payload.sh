#!/bin/bash
# Builds TideKit's tests for Android (ARM64) and gathers what the test app copies to the device:
# the test runner, the Swift runtime libraries and the resource folders, in payload/tk.
# Needs a Swift toolchain with the Swift SDK for Android installed and ANDROID_NDK_HOME set.
# Then build the APKs: gradle assembleDebug assembleDebugAndroidTest (sdk.dir in local.properties).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PKG="$HERE/../../Packages/TideKit"
SDK_NAME="${SWIFT_ANDROID_SDK:-$(swift sdk list | grep _android | head -1)}"
TRIPLE=aarch64-unknown-linux-android28
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# TideUI needs SwiftUI, which Android doesn't have: build TideKit and its tests from a manifest without it.
mkdir -p "$WORK/Sources" "$WORK/Tests"
ln -s "$PKG/Sources/TideKit" "$WORK/Sources/TideKit"
ln -s "$PKG/Tests/TideKitTests" "$WORK/Tests/TideKitTests"
cat > "$WORK/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "TideKit",
    targets: [
        .target(name: "TideKit", resources: [.process("Resources")]),
        .testTarget(name: "TideKitTests", dependencies: ["TideKit"], resources: [.copy("Fixtures")]),
    ]
)
MANIFEST
(cd "$WORK" && swift build --swift-sdk "$TRIPLE" --build-tests)

B="$WORK/.build/debug"
# Ask SwiftPM where the SDK keeps its libraries (the folder differs between Linux and macOS).
RES="$(swift sdk configure --show-configuration "$SDK_NAME" "$TRIPLE" | sed -n 's/^swiftResourcesPath: //p')"
LIBS="$RES/android"
CXX="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so"
OUT="$HERE/payload/tk"
rm -rf "$HERE/payload"; mkdir -p "$OUT"
cp "$B/TideKitTests-test-runner" "$B/TideKitTests.so" "$OUT/"
cp -R "$B/TideKit_TideKit.bundle" "$B/TideKit_TideKitTests.bundle" "$OUT/"
cp "$LIBS"/*.so "$CXX" "$OUT/"
echo "payload ready: $(du -sh "$HERE/payload" | cut -f1)"
