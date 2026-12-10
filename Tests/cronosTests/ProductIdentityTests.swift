import AppKit
import SwiftUI
import Testing
@testable import cronos

/// Product Identity v1: verifies the centralized adaptive Settings palette,
/// the bundled IBM Plex Mono faces (registration + PostScript-name
/// resolution), the bundled resources, and the footer link destinations.
/// The wordmark/app icon recolor to Ochre Yellow is verified as part of the
/// packaging pipeline (asset hashes + rendered thumbnails), not here.
struct ProductIdentityTests {

    // MARK: Palette roles

    /// Window/form background: Pale Mineral #F5F7F7 (light),
    /// Carbon Grey #292D30 (dark).
    @Test func windowBackgroundMatchesIdentityV1() {
        #expect(Branding.windowBackground(.light) == Color(red: 245/255, green: 247/255, blue: 247/255))
        #expect(Branding.windowBackground(.dark) == Color(red: 41/255, green: 45/255, blue: 48/255))
    }

    /// Grouped rows: Soft Mineral #EEF0F0 (light), provisional #34393C (dark).
    @Test func rowBackgroundMatchesIdentityV1() {
        #expect(Branding.rowBackground(.light) == Color(red: 238/255, green: 240/255, blue: 240/255))
        #expect(Branding.rowBackground(.dark) == Color(red: 52/255, green: 57/255, blue: 60/255))
    }

    /// Text: Carbon Grey (light), Pale Mineral (dark) — inverted roles.
    @Test func textColorsMatchIdentityV1() {
        #expect(Branding.text(.light) == Color(red: 41/255, green: 45/255, blue: 48/255))
        #expect(Branding.text(.dark) == Color(red: 245/255, green: 247/255, blue: 247/255))
    }

    /// Separator: Mineral Grey #E2E5E5 in light; in dark a translucent
    /// adaptive white (documented additional value).
    @Test func separatorMatchesIdentityV1() {
        #expect(Branding.separator(.light) == Color(red: 226/255, green: 229/255, blue: 229/255))
        #expect(Branding.separator(.dark) == Color.white.opacity(0.12))
    }

    // MARK: Bundled fonts

    /// The bundled IBM Plex Mono faces register process-scoped and resolve
    /// through their verified PostScript names.
    @MainActor
    @Test func bundledFontsRegisterAndResolveByPostScriptName() {
        Branding.registerBundledFonts()
        for name in ["IBMPlexMono-Regular", "IBMPlexMono-Medium", "IBMPlexMono-SemiBold"] {
            #expect(NSFont(name: name, size: 12) != nil, "PostScript name \(name) did not resolve")
        }
    }

    /// The SettingsFont helper maps to exactly the three verified names.
    @Test func settingsFontHelperUsesVerifiedPostScriptNames() {
        #expect(Branding.SettingsFont.regular.postScriptName == "IBMPlexMono-Regular")
        #expect(Branding.SettingsFont.medium.postScriptName == "IBMPlexMono-Medium")
        #expect(Branding.SettingsFont.semibold.postScriptName == "IBMPlexMono-SemiBold")
    }

    // MARK: Bundled assets

    /// The branding bundle stages the recolored wordmark, the untouched
    /// menu bar template, the mū:mechanics footer logo, and the OFL license.
    @MainActor
    @Test func bundledResourcesResolve() throws {
        // Same resolution path as production code: scoped lookup first,
        // generated Bundle.module accessor as fallback (test-runner layout).
        let bundle = try #require(Branding.brandingBundle ?? Bundle.module)
        #expect(bundle.url(forResource: "cronos-wordmark", withExtension: "pdf") != nil)
        #expect(bundle.url(forResource: "cronos-menubar", withExtension: "pdf") != nil)
        #expect(bundle.url(forResource: "mumechanics-mark", withExtension: "png") != nil)
        #expect(bundle.url(forResource: "IBMPlexMono-Regular", withExtension: "ttf") != nil)
        #expect(bundle.url(forResource: "IBMPlexMono-Medium", withExtension: "ttf") != nil)
        #expect(bundle.url(forResource: "IBMPlexMono-SemiBold", withExtension: "ttf") != nil)
        #expect(bundle.url(forResource: "OFL", withExtension: "txt") != nil)
        #expect(Branding.wordmark != nil)
        #expect(Branding.muMechanicsMark != nil)
        #expect(Branding.menuBarImage != nil)
        // The menu bar icon must stay a template image (macOS tinting).
        #expect(Branding.menuBarImage?.isTemplate == true)
    }

    // MARK: Footer destinations

    /// The two footer links point to the verified public destinations.
    @Test func footerLinkDestinationsAreVerified() {
        #expect(Branding.githubURL.absoluteString == "https://github.com/beansandcoffees/cronos")
        #expect(Branding.muMechanicsURL.absoluteString == "https://mu-mechanics.com/cronos/")
    }
}
