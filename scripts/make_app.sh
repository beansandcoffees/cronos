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

# Source artwork for the bundle icon. The PNG is the master as-is: it is only
# resampled down to each standard iconset representation (never enlarged or
# recolored). All representations fit within 1024x1024, so every downscaled
# variant retains full source quality.
ICON_PNG="assets/branding/cronos-app-icon.png"
ICNS_NAME="cronos.icns"

if [[ ! -f "$ICON_PNG" ]]; then
  echo "error: app icon source missing at ${ICON_PNG}" >&2
  exit 1
fi

# Stage the thin binaries in a temporary directory so lipo never mixes
# architecture outputs. A second temp directory holds the .iconset tree used
# for icon generation.
THIN_BIN_DIR="$(mktemp -d)"
ICONSET_DIR="$(mktemp -d)"
trap 'rm -rf "$THIN_BIN_DIR" "$ICONSET_DIR"' EXIT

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

# Bundle the SwiftPM resource bundle (branding PDFs) at the standard
# Contents/Resources location. Note: SwiftPM's generated Bundle.module
# accessor does NOT look there (it probes the .app root plus the original
# build directory), so Branding.swift performs its own scoped lookup that
# resolves the bundle from Bundle.main.resourceURL (= this location) for an
# installed or copied app, falling back to the executable's directory for
# plain `swift build`/`swift run`. The resources are architecture-independent,
# so the bundle from the last thin build is sufficient for the Universal app.
RESOURCE_BUNDLE_PATH="${BIN_PATH}/cronos_cronos.bundle"
if [[ ! -d "$RESOURCE_BUNDLE_PATH" ]]; then
  echo "error: resource bundle missing at ${RESOURCE_BUNDLE_PATH}" >&2
  exit 1
fi
mkdir -p "$APP_DIR/Contents/Resources"
cp -R "$RESOURCE_BUNDLE_PATH" "$APP_DIR/Contents/Resources/cronos_cronos.bundle"

# Guard: the branding assets must actually be in the packaged bundle.
# SwiftPM may copy resources flat or nested (both bundle layouts are
# supported since 358ef25), so each asset is probed under both roots.
for ASSET in cronos-wordmark.pdf cronos-menubar.pdf mumechanics-mark.png \
             IBMPlexMono-Regular.ttf IBMPlexMono-Medium.ttf \
             IBMPlexMono-SemiBold.ttf OFL.txt; do
  if [[ ! -f "$APP_DIR/Contents/Resources/cronos_cronos.bundle/$ASSET" ]] &&
     [[ ! -f "$APP_DIR/Contents/Resources/cronos_cronos.bundle/Contents/Resources/$ASSET" ]]; then
    echo "error: branding asset '$ASSET' missing from packaged resource bundle" >&2
    exit 1
  fi
done

# Generate the bundle icon: build a standard macOS .iconset tree from the
# supplied 1024x1024 PNG using sips, then compile it with the native iconutil
# (both system tools, no third-party dependencies). Every representation is
# downscaled from the master; none is enlarged. This runs before code signing
# so the icon is part of the signed bundle.
mkdir -p "$ICONSET_DIR/cronos.iconset"
# Each entry is "<pixel-edge-length>:<iconset filename>". The @2x variants use
# double pixels for the same on-screen point size (e.g. icon_16x16@2x = 32px).
for VARIANT in \
  "16:icon_16x16.png" \
  "32:icon_16x16@2x.png" \
  "32:icon_32x32.png" \
  "64:icon_32x32@2x.png" \
  "128:icon_128x128.png" \
  "256:icon_128x128@2x.png" \
  "256:icon_256x256.png" \
  "512:icon_256x256@2x.png" \
  "512:icon_512x512.png" \
  "1024:icon_512x512@2x.png"
do
  PIXELS="${VARIANT%%:*}"
  FILENAME="${VARIANT#*:}"
  sips -z "$PIXELS" "$PIXELS" "$ICON_PNG" \
    --out "$ICONSET_DIR/cronos.iconset/$FILENAME" >/dev/null
done

iconutil -c icns "$ICONSET_DIR/cronos.iconset" \
  -o "$APP_DIR/Contents/Resources/$ICNS_NAME"

# Guard: the generated bundle icon must be a real icns file. Verify the magic
# bytes ('icns') and confirm it round-trips through iconutil without error.
ICNS_PATH="$APP_DIR/Contents/Resources/$ICNS_NAME"
if [[ ! -s "$ICNS_PATH" ]] || [[ "$(LC_ALL=C head -c 4 "$ICNS_PATH")" != "icns" ]]; then
  echo "error: generated ${ICNS_NAME} is invalid (missing or wrong magic bytes)" >&2
  exit 1
fi
if ! iconutil -c iconset "$ICNS_PATH" -o "$ICONSET_DIR/roundtrip.iconset" >/dev/null 2>&1; then
  echo "error: generated ${ICNS_NAME} cannot be decoded by iconutil" >&2
  exit 1
fi
echo "Generated Contents/Resources/${ICNS_NAME} from ${ICON_PNG}"

# Ad-hoc signature applied after combining the architectures so the bundle
# launches locally without Gatekeeper issues (no paid Developer account needed).
codesign --force --sign - "$APP_DIR"
codesign --verify --strict "$APP_DIR"

echo "Built ${APP_DIR}"
