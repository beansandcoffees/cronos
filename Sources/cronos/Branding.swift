import AppKit
import SwiftUI

// MARK: - Branding
//
// Central definition of the crønøs v0.1 visual identity: the brand color
// palette, derived tints for the Settings window, and the two bundled
// vector assets (PDFs live in `Sources/cronos/Resources/branding/` and are
// copied into `cronos_cronos.bundle` by SwiftPM; the app script stages that
// bundle inside `Contents/Resources/`).
//
// Brand color #928452 has ~3.7:1 contrast on white, which is fine for bold
// accents and headings, but below the ~4.5:1 threshold for small body text.
// `label` therefore uses a darkened brand variant (#6A5F3B, ~6.3:1) so
// settings labels stay legible while remaining visibly "gold".

enum Branding {

    // MARK: Colors

    /// Primary brand color (#928452), used for headings, accents and the
    /// "SETTINGS" subtitle.
    static let gold = Color(
        red: 146.0 / 255.0,
        green: 132.0 / 255.0,
        blue: 82.0 / 255.0
    )

    /// Darkened brand variant for small text (labels, subtitles) where
    /// #928452 would not meet the contrast threshold on white.
    static let label = Color(
        red: 106.0 / 255.0,
        green: 95.0 / 255.0,
        blue: 59.0 / 255.0
    )

    /// Row background for grouped settings controls: a 5% gold tint
    /// composited over pure white (#F9F8F5), replacing the default gray
    /// material with a subtly warm one.
    static let rowBackground = Color(
        red: 249.5 / 255.0,
        green: 248.8 / 255.0,
        blue: 246.5 / 255.0
    )

    // MARK: Assets

    /// Loads one of the bundled branding PDFs as a vector-backed NSImage.
    @MainActor
    private static func brandImage(_ resource: String) -> NSImage? {
        guard let url = Bundle.module.url(
            forResource: resource,
            withExtension: "pdf"
        ) else { return nil }
        return NSImage(contentsOf: url)
    }

    /// The crønøs wordmark (#928452 vector artwork). Displayed at its
    /// intrinsic aspect ratio (112.44 × 18 pt ≈ 6.246:1).
    @MainActor
    static let wordmark: NSImage? = brandImage("cronos-wordmark")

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
