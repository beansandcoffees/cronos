import AppKit
import SwiftUI
import CoreText

// MARK: - Product Identity v1
//
// Central definition of the crønøs Product Identity v1: the brand accent,
// the adaptive Settings color roles (light/dark), the two bundled branding
// PDFs, the Settings footer logo, and the bundled IBM Plex Mono UI font.
//
// Resources live in `Sources/cronos/Resources/` and are copied into
// `cronos_cronos.bundle` by SwiftPM; the app script stages that bundle
// inside `Contents/Resources/`.
//
// The Settings palette is intentionally **fixed light/dark pairs**, not
// semantic system materials: the window reads as the branded product
// surface in both appearances while native controls keep their system
// rendering. Ochre Yellow is reserved for the wordmark and the app icon —
// never for text (it would fall below contrast thresholds on either
// background).

enum Branding {

    // MARK: Identity palette (fixed brand values)

    /// Ochre Yellow #B99A3D — the Product Identity v1 accent. Used for the
    /// wordmark artwork and the app icon; not for text.
    static let ochre = Color(
        red: 185.0 / 255.0,
        green: 154.0 / 255.0,
        blue: 61.0 / 255.0
    )

    /// Pale Mineral #F5F7F7 — light window/form background, and the Settings
    /// text color in dark appearance.
    private static let paleMineral = Color(
        red: 245.0 / 255.0,
        green: 247.0 / 255.0,
        blue: 247.0 / 255.0
    )

    /// Carbon Grey #292D30 — Settings text color in light appearance, and
    /// the window/form background in dark appearance.
    private static let carbonGrey = Color(
        red: 41.0 / 255.0,
        green: 45.0 / 255.0,
        blue: 48.0 / 255.0
    )

    /// Soft Mineral #EEF0F0 — grouped row background in light appearance.
    private static let softMineral = Color(
        red: 238.0 / 255.0,
        green: 240.0 / 255.0,
        blue: 240.0 / 255.0
    )

    /// Provisional dark row background (#34393C). Deliberately a named,
    /// isolated constant so the final dark palette can be swapped in a
    /// single line once confirmed.
    private static let darkRowBackground = Color(
        red: 52.0 / 255.0,
        green: 57.0 / 255.0,
        blue: 60.0 / 255.0
    )

    /// Mineral Grey #E2E5E5 — subtle separators in light appearance.
    private static let mineralGrey = Color(
        red: 226.0 / 255.0,
        green: 229.0 / 255.0,
        blue: 229.0 / 255.0
    )

    // MARK: Settings color roles (adaptive)

    /// Window and form background for the given appearance.
    /// Light: Pale Mineral #F5F7F7 · Dark: Carbon Grey #292D30.
    static func windowBackground(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? carbonGrey : paleMineral
    }

    /// Grouped row background for the given appearance.
    /// Light: Soft Mineral #EEF0F0 · Dark: provisional #34393C.
    static func rowBackground(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? darkRowBackground : softMineral
    }

    /// Settings text (labels, headings, subtitle, version) for the given
    /// appearance. Light: Carbon Grey #292D30 · Dark: Pale Mineral #F5F7F7.
    static func text(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? paleMineral : carbonGrey
    }

    /// Subtle separators for the given appearance. Light: Mineral Grey
    /// #E2E5E5 · Dark: an adaptive translucent white (12 %), so the divider
    /// stays perceptually similar on the dark Carbon Grey window.
    static func separator(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.12) : mineralGrey
    }

    /// AppKit counterpart for the Settings window background, used by the
    /// window controller (AppKit, not SwiftUI).
    static func nsWindowBackground(isDarkAppearance: Bool) -> NSColor {
        isDarkAppearance
            ? NSColor(srgbRed: 41.0 / 255.0, green: 45.0 / 255.0, blue: 48.0 / 255.0, alpha: 1)
            : NSColor(srgbRed: 245.0 / 255.0, green: 247.0 / 255.0, blue: 247.0 / 255.0, alpha: 1)
    }

    /// Active control accent for Settings interactive states (toggle "on"
    /// track, custom picker chevron): Carbon Grey in light, Pale Mineral in
    /// dark — deliberately not the system blue accent.
    static func accent(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? paleMineral : carbonGrey
    }

    /// AppKit counterpart of `accent(_:)` for native controls (the slider
    /// track fill): Carbon Grey #292D30 in light, Pale Mineral #F5F7F7 in
    /// dark. Kept next to `accent(_:)` so the two can never drift apart.
    static func nsAccent(_ colorScheme: ColorScheme) -> NSColor {
        colorScheme == .dark
            ? NSColor(srgbRed: 245.0 / 255.0, green: 247.0 / 255.0, blue: 247.0 / 255.0, alpha: 1)
            : NSColor(srgbRed: 41.0 / 255.0, green: 45.0 / 255.0, blue: 48.0 / 255.0, alpha: 1)
    }

    // MARK: Settings UI typeface (bundled IBM Plex Mono)

    /// The three bundled IBM Plex Mono faces, resolved by their verified
    /// PostScript names. IBM Plex Mono exposes Medium and SemiBold as their
    /// own legacy families ("IBM Plex Mono Medium"/"… SemiBold"), so a
    /// family + SwiftUI weight lookup would not reliably reach them —
    /// resolving by PostScript name does.
    enum SettingsFont {
        case regular
        case medium
        case semibold

        var postScriptName: String {
            switch self {
            case .regular: "IBMPlexMono-Regular"
            case .medium: "IBMPlexMono-Medium"
            case .semibold: "IBMPlexMono-SemiBold"
            }
        }

        func font(_ size: CGFloat) -> Font {
            .custom(postScriptName, size: size)
        }
    }

    /// Registers the bundled IBM Plex Mono faces for this process only
    /// (`CTFontManagerRegisterFontsForURL` with `.process` scope — no
    /// admin rights, no system-wide install). Called once at launch so the
    /// fonts resolve on any Mac, even where IBM Plex Mono is not installed.
    /// Re-registration attempts are harmless.
    static func registerBundledFonts() {
        let bundle = brandingBundle ?? Bundle.module
        for name in ["IBMPlexMono-Regular", "IBMPlexMono-Medium", "IBMPlexMono-SemiBold"] {
            guard let url = bundle.url(forResource: name, withExtension: "ttf") else { continue }
            var error: Unmanaged<CFError>?
            _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        }
    }

    // MARK: Footer destinations

    /// The public repository ("Give crønøs a star on GitHub").
    static let githubURL = URL(string: "https://github.com/beansandcoffees/cronos")!

    /// The crønøs product page on mū:mechanics ("Made by" + logo link).
    static let muMechanicsURL = URL(string: "https://mu-mechanics.com/cronos/")!

    // MARK: Assets

    /// Resolves the SwiftPM-generated branding resource bundle in a form that
    /// keeps working after the app is copied or installed somewhere else.
    ///
    /// The accessor SwiftPM generates for `Bundle.module` (Swift 6.1) only
    /// probes `Bundle.main.bundleURL/cronos_cronos.bundle` (the `.app` root)
    /// plus a hard-coded path on the original build machine, so an installed
    /// app would fatally crash even though the bundle is correctly staged in
    /// `Contents/Resources`. This lookup instead checks locations that are
    /// valid *inside* the installed `.app` and for direct `swift run` builds:
    ///
    /// - `Bundle.main.resourceURL` — installed app:
    ///   `<...>/cronos.app/Contents/Resources`
    /// - `Bundle.main.bundleURL` — plain `swift build`/`swift run` layouts
    /// - the executable's directory — fallback for non-bundled layouts
    ///
    /// If none of these contain the bundle, `Bundle.module` is still consulted
    /// last so that truly broken packaging fails loudly with the generated
    /// diagnostic instead of silently dropping the branding assets.
    /// Internal (not private) so the asset tests can verify bundled resources.
    static let brandingBundle: Bundle? = {
        let bundleName = "cronos_cronos.bundle"
        let candidates: [URL?] = [
            Bundle.main.resourceURL,
            Bundle.main.bundleURL,
            Bundle.main.executableURL?.deletingLastPathComponent(),
        ]
        for directory in candidates.compactMap({ $0 }) {
            if let bundle = Bundle(url: directory.appendingPathComponent(bundleName)) {
                return bundle
            }
        }
        return nil
    }()

    /// Loads one of the bundled branding PDFs as a vector-backed NSImage.
    @MainActor
    private static func brandImage(_ resource: String) -> NSImage? {
        // `Bundle.module` is non-optional, so as a last-ditch fallback it is
        // used directly after the scoped lookup has failed; in that case its
        // generated accessor provides the loud diagnostic for broken packaging.
        let bundle = brandingBundle ?? Bundle.module
        guard let url = bundle.url(
            forResource: resource,
            withExtension: "pdf"
        ) else { return nil }
        return NSImage(contentsOf: url)
    }

    /// The crønøs wordmark (Ochre Yellow #B99A3D vector artwork). The white
    /// lettering and counters are transparent cutouts in the single filled
    /// path, so the mark reads correctly on any background. Displayed at its
    /// intrinsic aspect ratio (112.44 × 18 pt ≈ 6.246:1).
    @MainActor
    static let wordmark: NSImage? = brandImage("cronos-wordmark")

    /// The mū:mechanics logo for the Settings footer ("Made by" link).
    /// Red artwork with transparency; loaded from the bundled PNG.
    @MainActor
    static let muMechanicsMark: NSImage? = {
        let bundle = brandingBundle ?? Bundle.module
        guard let url = bundle.url(
            forResource: "mumechanics-mark",
            withExtension: "png"
        ) else { return nil }
        return NSImage(contentsOf: url)
    }()

    /// The menu bar symbol. Returns a **template** image (`isTemplate = true`)
    /// so macOS renders it correctly on light and dark menu bars without any
    /// custom tinting.
    @MainActor
    static let menuBarImage: NSImage? = {
        guard let image = brandImage("cronos-menubar") else { return nil }
        // The PDF's media box is already 18 × 18 pt; enforce it explicitly so
        // the status item reserves the right amount of space.
        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        return image
    }()
}
