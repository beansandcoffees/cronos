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
enum ClockFontFamily: String, CaseIterable, Identifiable {
    case system
    case sfMono
    case menlo
    case avenirNext
    case dinAlternate

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "System (SF Pro)"
        case .sfMono: "SF Mono"
        case .menlo: "Menlo"
        case .avenirNext: "Avenir Next"
        case .dinAlternate: "DIN Alternate"
        }
    }

    /// PostScript family name, or `nil` when the face is produced through a
    /// guaranteed system API instead of a font name.
    private var nativeFamilyName: String? {
        switch self {
        case .system, .sfMono: nil
        case .menlo: "Menlo"
        case .avenirNext: "Avenir Next"
        case .dinAlternate: "DIN Alternate"
        }
    }

    /// Whether the face can actually be resolved on this Mac. System-backed
    /// cases are always available.
    var isAvailable: Bool {
        guard let name = nativeFamilyName else { return true }
        return NSFont(name: name, size: 12) != nil
    }

    /// The families actually installed on this Mac, used to populate the
    /// Settings picker so unavailable faces are never offered.
    static var availableFamilies: [ClockFontFamily] {
        allCases.filter { $0.isAvailable }
    }

    /// Weights the family actually provides on stock macOS. The Settings
    /// weight picker shows only these, and persisted weights are clamped
    /// here when the family changes.
    var supportedWeights: [ClockFontWeight] {
        switch self {
        case .system, .sfMono, .avenirNext: ClockFontWeight.allCases
        case .menlo: [.regular, .bold]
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
        case .menlo, .avenirNext, .dinAlternate:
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
