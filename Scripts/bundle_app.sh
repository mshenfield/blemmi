#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Blemmi"
BUNDLE_ID="com.blemmi.app"
VERSION="${BLEMMI_VERSION:-1.0.0}"
BUILD_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS}/MacOS"
RESOURCES_DIR="${CONTENTS}/Resources"

echo "==> Building ${APP_NAME} v${VERSION} (Universal arm64 + x86_64)..."
cd "${ROOT_DIR}"

if [[ "${BLEMMI_SINGLE_ARCH:-0}" == "1" ]]; then
    swift build -c release
    BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
    RESOURCE_BUNDLE="$(swift build -c release --show-bin-path)/Blemmi_BlemmiApp.bundle"
    mkdir -p "${BUILD_DIR}"
    cp "${BIN_PATH}" "${BUILD_DIR}/${APP_NAME}-universal"
else
    swift build -c release --arch arm64
    swift build -c release --arch x86_64
    ARM_BIN="${ROOT_DIR}/.build/arm64-apple-macosx/release/${APP_NAME}"
    X86_BIN="${ROOT_DIR}/.build/x86_64-apple-macosx/release/${APP_NAME}"
    RESOURCE_BUNDLE="${ROOT_DIR}/.build/arm64-apple-macosx/release/Blemmi_BlemmiApp.bundle"
    mkdir -p "${BUILD_DIR}"
    lipo -create -output "${BUILD_DIR}/${APP_NAME}-universal" "${ARM_BIN}" "${X86_BIN}"
fi

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}/Sprites"

cp "${BUILD_DIR}/${APP_NAME}-universal" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"
rm -f "${BUILD_DIR}/${APP_NAME}-universal"

# Copy sprites directly and also keep SwiftPM resource bundle for Bundle.module compatibility
cp "${ROOT_DIR}/Sources/BlemmiApp/Resources/Sprites/"*.png "${RESOURCES_DIR}/Sprites/"
if [[ -d "${RESOURCE_BUNDLE}" ]]; then
    cp -R "${RESOURCE_BUNDLE}" "${RESOURCES_DIR}/"
fi

# Generate AppIcon.icns from Assets/AppIcon.png
ICON_SRC="${ROOT_DIR}/Assets/AppIcon.png"
if [[ -f "${ICON_SRC}" ]]; then
    echo "==> Generating AppIcon.icns..."
    ICONSET_DIR="${BUILD_DIR}/AppIcon.iconset"
    rm -rf "${ICONSET_DIR}"
    mkdir -p "${ICONSET_DIR}"
    for sz in 16 32 128 256 512; do
        sips -z "${sz}" "${sz}" "${ICON_SRC}" --out "${ICONSET_DIR}/icon_${sz}x${sz}.png" >/dev/null
        double=$((sz * 2))
        sips -z "${double}" "${double}" "${ICON_SRC}" --out "${ICONSET_DIR}/icon_${sz}x${sz}@2x.png" >/dev/null
    done
    iconutil -c icns "${ICONSET_DIR}" -o "${RESOURCES_DIR}/AppIcon.icns"
    rm -rf "${ICONSET_DIR}"
fi

cat > "${CONTENTS}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>Blemmi reads the active browser tab URL during focus sessions to check whether the site is on your allowed list.</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "==> Ad-hoc code signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "${APP_BUNDLE}"
codesign --verify --deep --strict "${APP_BUNDLE}"

echo "==> Built ${APP_BUNDLE} successfully."
