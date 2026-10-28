# cronos

A minimal desktop clock for macOS.

crønøs displays the current local time (24-hour `HH:mm`) and date as a
transparent, draggable desktop element. Built with native AppKit + SwiftUI,
no third-party dependencies, optimized for Intel Macs.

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
- Intel (x86_64) or Apple Silicon

## Build

Using only the native toolchain:

```sh
./scripts/make_app.sh            # release build -> .build/app/cronos.app
open .build/app/cronos.app
```

For development:

```sh
swift run
```

## Controls

All controls live in the menu bar item labeled **crønøs**:

- **Lock Clock / Unlock Clock** — prevent or allow dragging
- **Enable Click-Through / Disable Click-Through** — ignore mouse events
- **Center Clock on Display** — center the clock on its current display
- **Quit crønøs** (`⌘Q`)

The clock can always be unlocked from the menu bar, even while click-through
mode ignores mouse events on the window itself.
