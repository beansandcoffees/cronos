import Foundation

/// The visual clock face shown in the clock window.
enum ClockStyle: String, CaseIterable, Identifiable {
    case digital
    case flip

    var id: String { rawValue }

    var label: String {
        switch self {
        case .digital: "Digital"
        case .flip: "Flip"
        }
    }
}

/// The card appearance of the flip clock. `auto` follows the effective
/// macOS light/dark appearance; `custom` uses the user-selected card color
/// with automatically derived divider and border shades.
enum FlipCardTheme: String, CaseIterable, Identifiable {
    case light
    case dark
    case auto
    case custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        case .auto: "Auto"
        case .custom: "Custom"
        }
    }
}
