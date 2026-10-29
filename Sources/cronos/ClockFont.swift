import SwiftUI
import AppKit

/// Font weights offered in Settings. Not every family provides every weight;
/// `ClockFontFamily.supportedWeights` lists what a family actually provides,
/// and `nearest(in:)` clamps a stored weight when the family changes.
enum ClockFontWeight: String, CaseIterable, Identifiable {
    case regular
    case medium
    case semibold
    case bold
    case heavy

    var id: String { rawValue }

    var label: String {
        switch self {
        case .regular: "Regular"
        case .medium: "Medium"
        case .semibold: "Semibold"
        case .bold: "Bold"
        case .heavy: "Heavy"
        }
    }

    var swiftUIWeight: Font.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        }
    }

    /// The supported weight closest to this one in the canonical order.
    /// Used when switching to a family with a narrower weight range so a
    /// persisted weight can never point at a nonexistent face.
    func nearest(in weights: [ClockFontWeight]) -> ClockFontWeight {
        if weights.contains(self) { return self }
        let order = Self.allCases
        guard let index = order.firstIndex(of: self), !weights.isEmpty else {
            return weights.first ?? .regular
        }
        return weights.min {
            abs(order.firstIndex(of: $0)! - index) < abs(order.firstIndex(of: $1)! - index)
        } ?? weights.first ?? .regular
    }
}

/// The small, curated selection of native macOS fonts offered in Settings.
/// Only faces that ship with macOS are listed — no downloads, no third-party
/// font services. Availability is verified at runtime and anything missing
/// falls back to the system font.
///
/// SF Mono is intentionally not resolved by name: it is produced through the
/// guaranteed `monospacedSystemFont` API (exposed here as the `.monospaced`
/// system design), which exists on every supported macOS version.
///
/// The seven native families beyond the original five were verified twice:
/// they appear in Apple's official font lists for macOS Sonoma and Sequoia,
/// and every `nativeFamilyName` below resolves through `NSFont(name:)` from
/// the OS-bundled files (`/System/Library/Fonts[Supplemental]`). Weight
/// mapping was verified empirically: for every offered semantic weight,
/// CoreText resolves the closest face the family provides (e.g. Futura
/// Regular → `Futura-Medium`, Avenir Next Condensed Semibold →
/// `AvenirNextCondensed-DemiBold`, Helvetica Neue Medium →
/// `HelveticaNeue-Medium`). Weights without a genuine face (Helvetica Neue
/// Semibold, Futura Medium/Semibold/Heavy, Didot/Georgia Medium+) are not
/// offered, so the picker never silently substitutes a heavier or lighter
/// face.
enum ClockFontFamily: String, CaseIterable, Identifiable {
    case system
    case sfMono
    case menlo
    case avenirNext
    case avenirNextCondensed
    case helveticaNeue
    case futura
    case gillSans
    case didot
    case georgia
    case americanTypewriter
    case dinAlternate

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "System (SF Pro)"
        case .sfMono: "SF Mono"
        case .menlo: "Menlo"
        case .avenirNext: "Avenir Next"
        case .avenirNextCondensed: "Avenir Next Condensed"
        case .helveticaNeue: "Helvetica Neue"
        case .futura: "Futura"
        case .gillSans: "Gill Sans"
        case .didot: "Didot"
        case .georgia: "Georgia"
        case .americanTypewriter: "American Typewriter"
        case .dinAlternate: "DIN Alternate"
        }
    }

    /// PostScript family name, or `nil` when the face is produced through a
    /// guaranteed system API instead of a font name. All names resolve from
    /// the OS-bundled font files on stock macOS 14 and 15.
    /// Internal (not private) so the curated-font tests can verify it.
    var nativeFamilyName: String? {
        switch self {
        case .system, .sfMono: nil
        case .menlo: "Menlo"
        case .avenirNext: "Avenir Next"
        case .avenirNextCondensed: "Avenir Next Condensed"
        case .helveticaNeue: "Helvetica Neue"
        case .futura: "Futura"
        case .gillSans: "Gill Sans"
        case .didot: "Didot"
        case .georgia: "Georgia"
        case .americanTypewriter: "American Typewriter"
        case .dinAlternate: "DIN Alternate"
        }
    }

    /// Whether the face can actually be resolved on this Mac. System-backed
    /// cases are always available.
    var isAvailable: Bool {
        guard let name = nativeFamilyName else { return true }
        return NSFont(name: name, size: 12) != nil
    }

    /// Vertical flip-clock adjustment as a fraction of the digit font size,
    /// 0 for every family except Georgia. Georgia ships old-style (text)
    /// figures only — no lining variant and no font feature to switch to
    /// one — so the digit bodies hang below the vertical line-box center
    /// that the flip card centers on (verified against the live app: the
    /// x-height digits cross the seam at ~64% of their ink height, versus
    /// ~50% for lining families). A small upward shift re-centers the
    /// figure set around the seam without touching card geometry, and it
    /// applies identically to static cards and animated flaps.
    var flipDigitVerticalOffsetRatio: CGFloat {
        self == .georgia ? -0.07 : 0
    }

    /// The offset in points for a given digit font size.
    func flipDigitVerticalOffset(for digitFontSize: CGFloat) -> CGFloat {
        flipDigitVerticalOffsetRatio * digitFontSize
    }

    /// The families actually installed on this Mac, used to populate the
    /// Settings picker so unavailable faces are never offered.
    static var availableFamilies: [ClockFontFamily] {
        allCases.filter { $0.isAvailable }
    }

    /// Weights the family actually provides on stock macOS, verified against
    /// the real installed faces (`NSFontManager.availableMembers`). The
    /// Settings weight picker shows only these, and persisted weights are
    /// clamped here when the family changes. Weights whose closest face
    /// would be a silent substitute are not offered (e.g. Helvetica Neue has
    /// no Semibold face, Didot/Georgia only Regular and Bold).
    var supportedWeights: [ClockFontWeight] {
        switch self {
        case .system, .sfMono, .avenirNext, .avenirNextCondensed: ClockFontWeight.allCases
        case .menlo, .futura: [.regular, .bold]
        case .helveticaNeue: [.regular, .medium, .bold]
        case .gillSans, .americanTypewriter: [.regular, .semibold, .bold]
        case .didot, .georgia: [.regular, .bold]
        case .dinAlternate: [.bold]
        }
    }

    /// Font for the time display. The system family keeps its historical
    /// rounded design; custom families ignore the design parameter.
    func timeFont(size: CGFloat, weight: ClockFontWeight) -> Font {
        font(size: size, weight: weight, design: self == .system ? .rounded : .default)
    }

    /// Font for the date display; the system family keeps its historical
    /// default design so the date's original appearance is preserved.
    func dateFont(size: CGFloat, weight: ClockFontWeight) -> Font {
        font(size: size, weight: weight, design: .default)
    }

    private func font(size: CGFloat, weight: ClockFontWeight, design: Font.Design) -> Font {
        switch self {
        case .system:
            return .system(size: size, weight: weight.swiftUIWeight, design: design)
        case .sfMono:
            // Guaranteed system API — never resolved by font name.
            return .system(size: size, weight: weight.swiftUIWeight, design: .monospaced)
        case .menlo, .avenirNext, .avenirNextCondensed, .helveticaNeue, .futura, .gillSans, .didot, .georgia, .americanTypewriter, .dinAlternate:
            guard let name = nativeFamilyName, isAvailable else {
                // Graceful fallback when the face is missing on this Mac.
                return .system(size: size, weight: weight.swiftUIWeight, design: design)
            }
            // CoreText resolves the requested weight to the closest face
            // the family provides (e.g. Semibold → Bold for Menlo).
            return .custom(name, size: size).weight(weight.swiftUIWeight)
        }
    }
}
