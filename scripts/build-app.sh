#!/bin/sh
# Builds OpenVader.app into ./build. Usage: scripts/build-app.sh [debug|release]
# APP_OUTPUT=build/Other.app builds a separate copy.
# UNIVERSAL=1 builds for both Apple silicon and Intel.
# SIGN_IDENTITY=<certificate name or SHA-1> signs with a real certificate instead of ad hoc,
# so macOS keeps the Accessibility permission across rebuilds.
set -eu
cd "$(dirname "$0")/.."
CONFIG="${1:-release}"
VERSION="$(sed -n 's/.*string = "\(.*\)"/\1/p' Sources/VaderKit/Device/DeviceBackup.swift)"
ARCHS=""
if [ "${UNIVERSAL:-0}" = 1 ]; then ARCHS="--arch arm64 --arch x86_64"; fi

swift build -c "$CONFIG" $ARCHS --product OpenVader
swift build -c "$CONFIG" $ARCHS --product vaderctl
BIN="$(swift build -c "$CONFIG" $ARCHS --show-bin-path)"

APP="${APP_OUTPUT:-build/OpenVader.app}"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/OpenVader" "$APP/Contents/MacOS/OpenVader"
cp -R "$BIN/OpenVader_OpenVader.bundle" "$APP/Contents/Resources/"
cp "$BIN/vaderctl" build/vaderctl

if [ ! -f build/AppIcon.icns ]; then
    rm -rf build/AppIcon.iconset
    swift scripts/make-icon.swift build/AppIcon.iconset
    iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
fi
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

sed "s/__VERSION__/$VERSION/g" Resources/Info.plist > "$APP/Contents/Info.plist"
codesign --force --sign "${SIGN_IDENTITY:--}" --timestamp=none "$APP"
echo "Built $APP ($VERSION) and build/vaderctl"
