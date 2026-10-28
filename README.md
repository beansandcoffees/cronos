# cronos

A minimal desktop clock for macOS.

crønøs displays the current local time (24-hour `HH:mm`) and date as a
transparent, draggable desktop element. Built with native AppKit + SwiftUI,
no third-party dependencies. Ships as a Universal binary for Intel and
Apple Silicon Macs.

## Features (v0.1 — Clock Core)

- 24-hour clock (HH:mm, no seconds) with the localized date
- Borderless, fully transparent window that blends into the desktop
- Drag to position; position is restored on launch
- Lock the clock and enable click-through via the menu bar
- Multi-display support with a reliable fallback to the primary display
- Preferences persisted locally via `UserDefaults`

## Requirements

- macOS 14.0 or later
- Xcode 16 / Swift 6.1
- Intel (x86_64) and Apple Silicon (arm64), natively — no Rosetta 2 required

## Build

Using only the native toolchain:

```sh
./scripts/make_app.sh            # universal release build -> .build/app/cronos.app
open .build/app/cronos.app
```

The script compiles the app twice (`--arch x86_64` and `--arch arm64`, each in
its own SwiftPM build directory), merges the two thin binaries with `lipo`
into a single Universal executable, verifies both slices, and ad-hoc signs
the bundle after the merge. No paid Apple Developer account is required for
local use.

For development:

```sh
swift run
```

## Verify architectures

```sh
lipo -archs .build/app/cronos.app/Contents/MacOS/cronos
# expected output: x86_64 arm64
```

Signature check:

```sh
codesign --verify --strict .build/app/cronos.app
```

## Known limitations

- The arm64 slice is cross-compiled on an Intel host and verified at the
  binary level (`lipo`, `otool`, signature). Launch behavior on Apple
  Silicon should be identical, but it has not been exercised on M-series
  hardware yet — run the app once on an Apple Silicon Mac to confirm.

## Controls

All controls live in the menu bar item labeled **crønøs**:

- **Lock Clock / Unlock Clock** — prevent or allow dragging
- **Enable Click-Through / Disable Click-Through** — ignore mouse events
- **Center Clock on Display** — center the clock on its current display
- **Quit crønøs** (`⌘Q`)

The clock can always be unlocked from the menu bar, even while click-through
mode ignores mouse events on the window itself.
