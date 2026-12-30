#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

echo "==> Running unit tests..."
swift test

echo "==> Building Blemmi.app for this Mac..."
BLEMMI_SINGLE_ARCH=1 bash Scripts/bundle_app.sh

echo "==> Installing to /Applications/Blemmi.app..."
rm -rf /Applications/Blemmi.app
cp -R dist/Blemmi.app /Applications/Blemmi.app

echo "==> Installed /Applications/Blemmi.app. Launching..."
open /Applications/Blemmi.app
