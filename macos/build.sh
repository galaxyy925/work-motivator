#!/bin/zsh
set -e
cd "$(dirname "$0")"
APP="牛马打气站.app"
BUILD_DIR=".build/release"
SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"
SOURCES=(SalaryLogic.swift HolidayStore.swift LogicTests.swift AppMain.swift)
mkdir -p "$APP/Contents/MacOS" "$BUILD_DIR"

swiftc -O -parse-as-library "${SOURCES[@]}" -target arm64-apple-macosx13.0 -sdk "$SDK_PATH" -o "$BUILD_DIR/SalaryWidget-arm64" -framework AppKit -framework CoreGraphics
swiftc -O -parse-as-library "${SOURCES[@]}" -target x86_64-apple-macosx13.0 -sdk "$SDK_PATH" -o "$BUILD_DIR/SalaryWidget-x86_64" -framework AppKit -framework CoreGraphics
lipo -create "$BUILD_DIR/SalaryWidget-arm64" "$BUILD_DIR/SalaryWidget-x86_64" -output "$APP/Contents/MacOS/SalaryWidget"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null
