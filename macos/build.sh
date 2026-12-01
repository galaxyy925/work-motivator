#!/bin/zsh
set -e
cd "$(dirname "$0")"
APP="Work Motivator.app"
BUILD_DIR=".build/release"
SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"
SOURCES=(SalaryLogic.swift HolidayStore.swift LogicTests.swift AppMain.swift)
mkdir -p "$APP/Contents/MacOS" "$BUILD_DIR"

swiftc -O -parse-as-library "${SOURCES[@]}" -target arm64-apple-macosx13.0 -sdk "$SDK_PATH" -o "$BUILD_DIR/WorkMotivator-arm64" -framework AppKit -framework CoreGraphics
swiftc -O -parse-as-library "${SOURCES[@]}" -target x86_64-apple-macosx13.0 -sdk "$SDK_PATH" -o "$BUILD_DIR/WorkMotivator-x86_64" -framework AppKit -framework CoreGraphics
lipo -create "$BUILD_DIR/WorkMotivator-arm64" "$BUILD_DIR/WorkMotivator-x86_64" -output "$APP/Contents/MacOS/WorkMotivator"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null
