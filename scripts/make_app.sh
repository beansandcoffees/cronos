#!/usr/bin/env bash
#
# Builds the cronos executable and assembles it into a minimal cronos.app
# bundle using only the native toolchain (swift build + codesign).
#
# Usage: scripts/make_app.sh [debug|release]

set -euo pipefail

CONFIG="${1:-release}"
APP_NAME="cronos.app"
APP_DIR=".build/app/${APP_NAME}"

swift build -c "$CONFIG"
BIN_PATH="$(swift build -c "$CONFIG" --show-bin-path)"

mkdir -p "$APP_DIR/Contents/MacOS"
cp "$BIN_PATH/cronos" "$APP_DIR/Contents/MacOS/cronos"
cp Info.plist "$APP_DIR/Contents/Info.plist"
printf 'APPL????' > "$APP_DIR/Contents/PkgInfo"

# Ad-hoc signature so the bundle launches locally without Gatekeeper issues.
codesign --force --sign - "$APP_DIR"

echo "Built ${APP_DIR}"
