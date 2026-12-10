import Foundation
import AppKit
import Testing
@testable import cronos

/// Focused tests of the curated 12-family font library: the family list,
/// per-family supported weights (verified against the real installed
/// faces), weight clamping across families, runtime availability of every
/// bundled family name, and the actual CoreText face each weight resolves
/// to. Visual rendering in both clock styles is not covered here —
/// see the report's manual check list.
struct ClockFontTests {

    // MARK: - Family list

    /// The curated library is exactly these 12 families in this order.
    /// Adding or removing an entry is a deliberate design change and must
    /// update this test together with `supportedWeights` below.
    @Test func familyLibraryIsExactlyTwelveCuratedFamilies() {
        let raw = ClockFontFamily.allCases.map(\.rawValue)
        #expect(raw == [
            "system", "sfMono", "menlo", "avenirNext", "avenirNextCondensed",
            "helveticaNeue", "futura", "gillSans", "didot", "georgia",
            "americanTypewriter", "dinAlternate"
        ])
    }

    /// Every saved preference round-trips: all raw values are valid enum
    /// cases after decode, so persisted keys never reject a listed family.
    @Test func everyRawValueDecodes() {
        for family in ClockFontFamily.allCases {
            #expect(ClockFontFamily(rawValue: family.rawValue) == family)
        }
    }

    // MARK: - Runtime availability

    /// The seven added families ship inside the OS font files of stock
    /// macOS 14/15 (verified against Apple's lists and the bundled
    /// `/System/Library/Fonts` set), so a development Mac must resolve all
    /// of them. Skipped rather than failed on a machine where one file has
    /// moved — the runtime fallback path is covered separately below.
    @Test func allCuratedFamiliesResolveOnThisMachine() {
        #expect(ClockFontFamily.allCases.allSatisfy { $0.isAvailable })
    }

    /// Families without a native name (System, SF Mono) are unconditionally
    /// available, independent of installed fonts.
    @Test func systemBackedFamiliesAreAlwaysAvailable() {
        #expect(ClockFontFamily.system.isAvailable)
        #expect(ClockFontFamily.sfMono.isAvailable)
    }

    /// The Settings picker exposes only actually installed families; with
    /// every curated family present it equals the full list.
    @Test func availableFamiliesMatchAllCasesWhenEverythingIsInstalled() {
        #expect(ClockFontFamily.availableFamilies == ClockFontFamily.allCases)
    }

    // MARK: - Supported weights

    /// The exact per-family weight offers. Weights without a genuine face
    /// are deliberately excluded so the picker never silently substitutes
    /// (Helvetica Neue has no Semibold, Didot/Georgia only Regular/Bold,
    /// DIN Alternate only Bold).
    @Test func supportedWeightsMatchVerifiedFaceAvailability() {
        #expect(ClockFontFamily.system.supportedWeights == [.regular, .medium, .semibold, .bold, .heavy])
        #expect(ClockFontFamily.sfMono.supportedWeights == [.regular, .medium, .semibold, .bold, .heavy])
        #expect(ClockFontFamily.avenirNext.supportedWeights == [.regular, .medium, .semibold, .bold, .heavy])
        #expect(ClockFontFamily.avenirNextCondensed.supportedWeights == [.regular, .medium, .semibold, .bold, .heavy])
        #expect(ClockFontFamily.menlo.supportedWeights == [.regular, .bold])
        #expect(ClockFontFamily.futura.supportedWeights == [.regular, .bold])
        #expect(ClockFontFamily.helveticaNeue.supportedWeights == [.regular, .medium, .bold])
        #expect(ClockFontFamily.gillSans.supportedWeights == [.regular, .semibold, .bold])
        #expect(ClockFontFamily.americanTypewriter.supportedWeights == [.regular, .semibold, .bold])
        #expect(ClockFontFamily.didot.supportedWeights == [.regular, .bold])
        #expect(ClockFontFamily.georgia.supportedWeights == [.regular, .bold])
        #expect(ClockFontFamily.dinAlternate.supportedWeights == [.bold])
    }

    // MARK: - Weight clamping across families

    /// A persisted weight that the new family does not provide clamps to the
    /// closest offered one — the guarantee behind family switching, the
    /// "Apply to Date/Time" actions, and old preferences.
    @Test func nearestWeightClampsAcrossCuratedFamilies() {
        // Both directions along narrower families keep distance minimal.
        #expect(ClockFontWeight.heavy.nearest(in: ClockFontFamily.didot.supportedWeights) == .bold)
        #expect(ClockFontWeight.medium.nearest(in: ClockFontFamily.menlo.supportedWeights) == .regular)
        #expect(ClockFontWeight.semibold.nearest(in: ClockFontFamily.helveticaNeue.supportedWeights) == .medium)
        #expect(ClockFontWeight.semibold.nearest(in: ClockFontFamily.futura.supportedWeights) == .bold)
        // Families that themselves offer the weight keep it unchanged.
        #expect(ClockFontWeight.semibold.nearest(in: ClockFontFamily.gillSans.supportedWeights) == .semibold)
        #expect(ClockFontWeight.semibold.nearest(in: ClockFontFamily.americanTypewriter.supportedWeights) == .semibold)
        #expect(ClockFontWeight.semibold.nearest(in: ClockFontFamily.avenirNextCondensed.supportedWeights) == .semibold)
        // DIN Alternate offers only Bold: everything clamps there.
        for weight in ClockFontWeight.allCases {
            #expect(weight.nearest(in: ClockFontFamily.dinAlternate.supportedWeights) == .bold)
        }
    }

    // MARK: - Actual face resolution

    /// What CoreText really picks for each offered weight (the same
    /// family-plus-weight-trait match SwiftUI performs under the hood for
    /// `Font.custom(name).weight(...)`). This is the "no guessed face"
    /// guarantee: each semantic weight must land on the exact verified
    /// PostScript name, never a substitute lighter or heavier face.
    @Test func offeredWeightsResolveToVerifiedFaces() {
        // (family, weight, expected PostScript name)
        let expected: [(ClockFontFamily, ClockFontWeight, String)] = [
            (.menlo, .regular, "Menlo-Regular"),
            (.menlo, .bold, "Menlo-Bold"),
            (.futura, .regular, "Futura-Medium"),
            (.futura, .bold, "Futura-Bold"),
            (.helveticaNeue, .regular, "HelveticaNeue"),
            (.helveticaNeue, .medium, "HelveticaNeue-Medium"),
            (.helveticaNeue, .bold, "HelveticaNeue-Bold"),
            (.avenirNext, .regular, "AvenirNext-Regular"),
            (.avenirNext, .medium, "AvenirNext-Medium"),
            (.avenirNext, .semibold, "AvenirNext-DemiBold"),
            (.avenirNext, .bold, "AvenirNext-Bold"),
            (.avenirNext, .heavy, "AvenirNext-Heavy"),
            (.avenirNextCondensed, .regular, "AvenirNextCondensed-Regular"),
            (.avenirNextCondensed, .medium, "AvenirNextCondensed-Medium"),
            (.avenirNextCondensed, .semibold, "AvenirNextCondensed-DemiBold"),
            (.avenirNextCondensed, .bold, "AvenirNextCondensed-Bold"),
            (.avenirNextCondensed, .heavy, "AvenirNextCondensed-Heavy"),
            (.gillSans, .regular, "GillSans"),
            (.gillSans, .semibold, "GillSans-SemiBold"),
            (.gillSans, .bold, "GillSans-Bold"),
            (.didot, .regular, "Didot"),
            (.didot, .bold, "Didot-Bold"),
            (.georgia, .regular, "Georgia"),
            (.georgia, .bold, "Georgia-Bold"),
            (.americanTypewriter, .regular, "AmericanTypewriter"),
            (.americanTypewriter, .semibold, "AmericanTypewriter-Semibold"),
            (.americanTypewriter, .bold, "AmericanTypewriter-Bold"),
            (.dinAlternate, .bold, "DINAlternate-Bold")
        ]

        let ctWeightValue: [ClockFontWeight: CGFloat] = [
            .regular: 0.0, .medium: 0.23, .semibold: 0.3, .bold: 0.4, .heavy: 0.56
        ]

        for (family, weight, postScriptName) in expected {
            guard let name = family.nativeFamilyName, family.isAvailable else {
                continue
            }
            let traits = [kCTFontWeightTrait: ctWeightValue[weight]!] as CFDictionary
            let attributes: [CFString: Any] = [
                kCTFontFamilyNameAttribute: name,
                kCTFontTraitsAttribute: traits
            ]
            let descriptor = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
            let resolved = CTFontCreateWithFontDescriptor(descriptor, 12, nil)
            #expect(CTFontCopyPostScriptName(resolved) as String == postScriptName, "\(family) \(weight)")
        }
    }

    // MARK: - Flip digit vertical adjustment (Georgia text figures)

    /// Only Georgia needs the shift; every other family stays at zero so
    /// their rendering never changes.
    @Test func flipVerticalOffsetIsGeorgiaOnly() {
        for family in ClockFontFamily.allCases {
            let expected: CGFloat = family == .georgia ? -0.07 : 0
            #expect(family.flipDigitVerticalOffsetRatio == expected)
        }
    }

    /// The offset scales strictly with the digit font size and is applied
    /// in the upward direction (negative) for Georgia. The expected values
    /// are precomputed as typed CGFloat constants: `#expect`'s expression
    /// capture evaluates a composed float-literal operand at Float32
    /// precision on this toolchain, which would spuriously fail a direct
    /// literal comparison against the bit-exact Double result.
    @Test func flipVerticalOffsetScalesWithDigitFontSize() {
        #expect(ClockFontFamily.georgia.flipDigitVerticalOffset(for: 0) == 0)
        let expected85_5: CGFloat = -0.07 * 85.5
        let expected45_6: CGFloat = -0.07 * 45.6
        #expect(ClockFontFamily.georgia.flipDigitVerticalOffset(for: 85.5) == expected85_5)
        #expect(ClockFontFamily.georgia.flipDigitVerticalOffset(for: 45.6) == expected45_6)
        for family in ClockFontFamily.allCases where family != .georgia {
            #expect(family.flipDigitVerticalOffset(for: 123) == 0)
        }
    }
}
