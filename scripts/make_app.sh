#!/usr/bin/env bash
#
# Builds the cronos executable as a Universal (x86_64 + arm64) binary and
# assembles it into a minimal cronos.app bundle using only the native
# toolchain (swift build + lipo + codesign).
#
# Each architecture is compiled explicitly into SwiftPM's per-triple build
# directory (.build/<triple>-apple-macosx/<config>), so the two builds never
# overwrite each other's outputs. The thin binaries are then combined with
# lipo, and the bundle is ad-hoc signed after the merge.
#
# Usage: scripts/make_app.sh [debug|release]

set -euo pipefail

CONFIG="${1:-release}"
APP_NAME="cronos.app"
APP_DIR=".build/app/${APP_NAME}"
UNIVERSAL_ARCHS=(x86_64 arm64)

# Stage the thin binaries in a temporary directory so lipo never mixes
# architecture outputs.
THIN_BIN_DIR="$(mktemp -d)"
trap 'rm -rf "$THIN_BIN_DIR"' EXIT

THIN_BIN_PATHS=()
for ARCH in "${UNIVERSAL_ARCHS[@]}"; do
  echo "Building cronos (${ARCH}, ${CONFIG})..."
  swift build -c "$CONFIG" --arch "$ARCH"
  BIN_PATH="$(swift build -c "$CONFIG" --arch "$ARCH" --show-bin-path)"
  THIN_BIN_PATHS+=("${THIN_BIN_DIR}/cronos-${ARCH}")
  cp "${BIN_PATH}/cronos" "${THIN_BIN_DIR}/cronos-${ARCH}"
done

# Rebuild the bundle from scratch so no stale files or old signatures remain.
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"

# Combine the thin binaries into one Universal Mach-O executable.
lipo -create "${THIN_BIN_PATHS[@]}" -output "$APP_DIR/Contents/MacOS/cronos"

# Self-check: the universal executable must contain every requested slice.
DETECTED_ARCHS="$(lipo -archs "$APP_DIR/Contents/MacOS/cronos")"
for ARCH in "${UNIVERSAL_ARCHS[@]}"; do
  if [[ " $DETECTED_ARCHS " != *" $ARCH "* ]]; then
    echo "error: universal executable is missing the '${ARCH}' slice (lipo -archs: ${DETECTED_ARCHS})" >&2
    exit 1
  fi
done
echo "Universal executable contains: ${DETECTED_ARCHS}"

cp Info.plist "$APP_DIR/Contents/Info.plist"
printf 'APPL????' > "$APP_DIR/Contents/PkgInfo"

# Bundle the SwiftPM resource bundle (branding PDFs) alongside the
# executable: Bundle.module resolves it via Contents/Resources in the
# packaged app, mirroring how it sits next to the binary for plain
# `swift build`/`swift run`. The resources are architecture-independent, so
# the bundle from the last thin build is sufficient for the Universal app.
RESOURCE_BUNDLE_PATH="${BIN_PATH}/cronos_cronos.bundle"
if [[ ! -d "$RESOURCE_BUNDLE_PATH" ]]; then
  echo "error: resource bundle missing at ${RESOURCE_BUNDLE_PATH}" >&2
  exit 1
fi
mkdir -p "$APP_DIR/Contents/Resources"
cp -R "$RESOURCE_BUNDLE_PATH" "$APP_DIR/Contents/Resources/cronos_cronos.bundle"

# Guard: the branding assets must actually be in the packaged bundle.
for ASSET in cronos-wordmark.pdf cronos-menubar.pdf; do
  if [[ ! -f "$APP_DIR/Contents/Resources/cronos_cronos.bundle/$ASSET" ]]; then
    echo "error: branding asset '$ASSET' missing from packaged resource bundle" >&2
    exit 1
  fi
done

# Ad-hoc signature applied after combining the architectures so the bundle
# launches locally without Gatekeeper issues (no paid Developer account needed).
codesign --force --sign - "$APP_DIR"
codesign --verify --strict "$APP_DIR"

echo "Built ${APP_DIR}"
