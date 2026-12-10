# crønøs

**crønøs** is a native macOS desktop clock by **mū:mechanics**.
It displays the time — and optionally the date — as a transparent element
that blends into your desktop or floats above your windows. Built with
native AppKit + SwiftUI. No third-party dependencies. Ships as a Universal
binary for Intel and Apple Silicon Macs. Free download.

## Features

### Clock styles
- **Digital** — a classic text clock with fully adjustable typography
- **Flip** — split-flap cards with a smooth, continuous flip animation
- **12-hour (with localized AM/PM indicator) and 24-hour** time formats
- **Optional seconds display** for both styles

### Typography
- Independent typography for time and date: family, weight, and size
- 12 curated font families that ship with macOS (SF Pro, SF Mono, Menlo,
  Avenir Next, Avenir Next Condensed, Helvetica Neue, Futura, Gill Sans,
  Didot, Georgia, American Typewriter, DIN Alternate) — no downloads,
  only faces actually installed on your Mac are offered
- Adjustable letter spacing for time and date
- Time text can be set as small as 10 pt in both Digital and Flip
- One-click "Copy Font to Date" / "Copy Font to Time" actions

### Personalization
- Independent colors for time and date
- Flip card themes: Light, Dark, Auto (follows system appearance), or a
  custom card color with an optional custom border color
- Adjustable card spacing and date distance from the time
- Optional date in three localized formats (short, long, numeric)

### Desktop integration
- Fully transparent, borderless window that blends into the wallpaper
- **Locked mode (default):** sits on the desktop behind all regular
  windows; mouse events pass through
- **Unlocked mode:** floats above windows and can be dragged freely
- Position is saved per display and restored on launch
- Multi-display support with a reliable fallback to the primary display;
  the clock can never end up stranded outside any screen
- Visible on every Space, including fullscreen apps

### Menu bar & settings
- All controls live in the menu bar item labeled **crønøs**:
  - **Lock Clock / Unlock Clock** — switch between desktop and floating mode
  - **Center Clock on Display** — center the time display on its current screen
  - **Settings…** (`⌘,`) — open the settings window
  - **Quit crønøs** (`⌘Q`)
- A redesigned Settings window, set in **IBM Plex Mono**, with Light and
  Dark appearance and compact sliders showing live values, adjustable in
  fine steps via keyboard
- The clock can always be unlocked from the menu bar, even while locked
  mode passes mouse events through the window itself
- All settings apply immediately and persist locally (`UserDefaults`)

## Requirements

- A Mac with macOS 14.0 (Sonoma) or later
- Intel or Apple Silicon — no Rosetta 2 required

## Installation

1. Download the latest crønøs disk image (DMG) from the
   [releases page](../../releases).
2. Open the DMG and drag **crønøs.app** into your **Applications** folder.
3. Launch crønøs from Applications. See *First Launch & Gatekeeper* below
   if macOS asks for confirmation.

## First Launch & Gatekeeper

crønøs is ad-hoc signed but **not notarized**. Because of this, macOS may
block the first launch with the message that the app "cannot be verified".
To allow it:

1. If a warning dialog appears, click **Done** (do not move it to Trash).
2. Open **System Settings → Privacy & Security** and scroll to the
   **Security** section.
3. Next to the message about crønøs being blocked, click **Open Anyway**,
   then confirm with **Open**.

This manual approval is only required once per app version: after updating
crønøs, macOS may ask for confirmation again. After that, crønøs starts
normally. Once running, crønøs lives in the menu bar — it has no Dock icon.

## Building from Source

### Development requirements

- macOS with Xcode 27.2 and Swift 6.4.2 (the toolchain used to build and
  verify this release; any toolchain satisfying Swift Tools 6.1 may work
  but is untested)
- No third-party dependencies

### Build the app bundle

```sh
./scripts/make_app.sh            # universal release build -> .build/app/cronos.app
open .build/app/cronos.app
```

The script compiles the app twice (`--arch x86_64` and `--arch arm64`, each
in its own SwiftPM build directory), merges the two thin binaries with
`lipo` into a single Universal executable, generates the app icon with the
native `sips`/`iconutil` tools, and ad-hoc signs the bundle after the
merge. No paid Apple Developer account is required for local use.

For development:

```sh
swift run
```

Run the test suite (covering typography, flip animation timing, and
display formatting):

```sh
swift test
```

## Verifying the Build

```sh
lipo -archs .build/app/cronos.app/Contents/MacOS/cronos
# expected output: x86_64 arm64
```

```sh
codesign --verify --strict .build/app/cronos.app
```

## Architecture & Testing Notes

The Universal binary (x86_64 + arm64) of the v0.2.0 release has been
verified at the binary level (`lipo`, signature check); it has not been
manually exercised on both architectures. Hands-on testing on Intel and
Apple Silicon hardware was documented for v0.1.0. The minimum deployment
target is macOS 14.0; this does not imply that every macOS release from
14.0 onward has been individually exercised.

## Limitations

- crønøs is ad-hoc signed and not notarized, so first launch — and any
  updated build — may require manual approval (see *First Launch &
  Gatekeeper* above)
- Date and time formatting follows your macOS language and region settings;
  changes apply live, while switching the system language of the app itself
  may require a relaunch

## License

crønøs is free and **source-available**, not open-source in the OSI sense.
The source code is publicly readable under the
[MIT License](LICENSE) with the
[Commons Clause License Condition v1.0](LICENSE): use, modification, and
redistribution are free of charge, but selling the software itself is not
permitted. See the [LICENSE](LICENSE) file for the complete license texts.

## Credits

crønøs is designed and developed by **mū:mechanics**.
