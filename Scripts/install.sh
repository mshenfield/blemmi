#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
if [[ "${DEV_DIR}" == *".app/Contents/Developer"* ]]; then
    echo "==> Running unit tests..."
    swift test
else
    echo "==> Skipping swift test (XCTest requires full Xcode; Command Line Tools can still build the app)."
fi

echo "==> Building Blemmi.app for this Mac..."
BLEMMI_SINGLE_ARCH=1 bash Scripts/bundle_app.sh

echo "==> Installing to /Applications/Blemmi.app..."
rm -rf /Applications/Blemmi.app
cp -R dist/Blemmi.app /Applications/Blemmi.app

echo "==> Installed /Applications/Blemmi.app. Launching..."
open /Applications/Blemmi.app
