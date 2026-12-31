#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Blemmi"
BUNDLE_ID="com.blemmi.app"
VERSION="${BLEMMI_VERSION:-2.2.0}"
BUILD_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS}/MacOS"
RESOURCES_DIR="${CONTENTS}/Resources"

cd "${ROOT_DIR}"

if [[ "${BLEMMI_SINGLE_ARCH:-0}" == "1" ]]; then
    echo "==> Building ${APP_NAME} v${VERSION} (native arch)..."
    swift build -c release --product "${APP_NAME}"
    BIN_DIR="$(swift build -c release --product "${APP_NAME}" --show-bin-path 2>/dev/null)"
    BIN_PATH="${BIN_DIR}/${APP_NAME}"
    RESOURCE_BUNDLE="${BIN_DIR}/Blemmi_BlemmiApp.bundle"
    mkdir -p "${BUILD_DIR}"
    cp "${BIN_PATH}" "${BUILD_DIR}/${APP_NAME}-universal"
else
    echo "==> Building ${APP_NAME} v${VERSION} (Universal arm64 + x86_64)..."
    swift build -c release --arch arm64 --product "${APP_NAME}"
    swift build -c release --arch x86_64 --product "${APP_NAME}"
    ARM_DIR="$(swift build -c release --arch arm64 --product "${APP_NAME}" --show-bin-path 2>/dev/null)"
    X86_DIR="$(swift build -c release --arch x86_64 --product "${APP_NAME}" --show-bin-path 2>/dev/null)"
    ARM_BIN="${ARM_DIR}/${APP_NAME}"
    X86_BIN="${X86_DIR}/${APP_NAME}"
    RESOURCE_BUNDLE="${ARM_DIR}/Blemmi_BlemmiApp.bundle"
    mkdir -p "${BUILD_DIR}"
    lipo -create -output "${BUILD_DIR}/${APP_NAME}-universal" "${ARM_BIN}" "${X86_BIN}"
fi

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}/Sprites"

cp "${BUILD_DIR}/${APP_NAME}-universal" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"
rm -f "${BUILD_DIR}/${APP_NAME}-universal"

# Copy sprites + 12-16fps clip strips directly and keep SwiftPM resource bundle for Bundle.module compatibility
cp "${ROOT_DIR}/Sources/BlemmiApp/Resources/Sprites/"*.png "${RESOURCES_DIR}/Sprites/"
if [[ -d "${ROOT_DIR}/Sources/BlemmiApp/Resources/Sprites/Clips" ]]; then
    cp -R "${ROOT_DIR}/Sources/BlemmiApp/Resources/Sprites/Clips" "${RESOURCES_DIR}/Sprites/"
fi
if [[ -d "${RESOURCE_BUNDLE}" ]]; then
    cp -R "${RESOURCE_BUNDLE}" "${RESOURCES_DIR}/"
fi

# Generate AppIcon.icns from Assets/AppIcon.png
ICON_SRC="${ROOT_DIR}/Assets/AppIcon.png"
if [[ -f "${ICON_SRC}" ]] && command -v sips >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1; then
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
