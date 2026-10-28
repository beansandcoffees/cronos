import SwiftUI

/// The available localized date display styles.
enum DateFormatStyle: String, CaseIterable, Identifiable {
    case short
    case long
    case numeric

    var id: String { rawValue }

    var label: String {
        switch self {
        case .short: "Short"
        case .long: "Long"
        case .numeric: "Numeric"
        }
    }
}

/// All user-visible appearance settings, published for SwiftUI and persisted
/// in UserDefaults under the `appearance.*` namespace. Persistence is kept
/// separate from `ClockState`, which owns window position and lock state.
///
/// Every mutation is stored immediately, so settings survive a relaunch even
/// when the app is terminated without notice.
@MainActor
final class AppearanceSettings: ObservableObject {

    private let defaults: UserDefaults

    private var timeFormatter: DateFormatter?
    private var dateFormatter: DateFormatter?

    private enum Keys {
        static let textColor = "appearance.textColor"
        static let fontSize = "appearance.fontSize"
        static let spacing = "appearance.spacing"
        static let showDate = "appearance.showDate"
        static let dateFormat = "appearance.dateFormat"
        static let is24Hour = "appearance.is24Hour"
    }

    // MARK: - Defaults

    /// The original clock appearance.
    static let defaultColor = Color(white: 0.22, opacity: 1)
    static let defaultFontSize: Double = 42
    static let defaultSpacing: Double = 2

    /// Sensible bounds mirroring the Settings sliders.
    static let fontSizeRange: ClosedRange<Double> = 30...120
    static let spacingRange: ClosedRange<Double> = 0...100

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        textColor = Self.readColor(defaults) ?? Self.defaultColor
        fontSize = defaults.object(forKey: Keys.fontSize) == nil
            ? Self.defaultFontSize
            : min(max(defaults.double(forKey: Keys.fontSize), Self.fontSizeRange.lowerBound), Self.fontSizeRange.upperBound)
        spacing = defaults.object(forKey: Keys.spacing) == nil
            ? Self.defaultSpacing
            : min(max(defaults.double(forKey: Keys.spacing), Self.spacingRange.lowerBound), Self.spacingRange.upperBound)
        showDate = defaults.object(forKey: Keys.showDate) == nil
            ? true
            : defaults.bool(forKey: Keys.showDate)
        dateFormat = DateFormatStyle(rawValue: defaults.string(forKey: Keys.dateFormat) ?? "") ?? .short
        is24Hour = defaults.object(forKey: Keys.is24Hour) == nil
            ? true
            : defaults.bool(forKey: Keys.is24Hour)

        // Live localization: macOS posts this when the region, calendar, or
        // locale-relevant preferences change. Language switches of the app
        // itself require a relaunch (documented limitation).
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(currentLocaleDidChange),
            name: NSLocale.currentLocaleDidChangeNotification,
            object: nil
        )
    }

    // MARK: - Published settings

    @Published var textColor: Color { didSet { defaults.set(Self.data(from: textColor), forKey: Keys.textColor) } }

    @Published var fontSize: Double { didSet { defaults.set(fontSize, forKey: Keys.fontSize) } }

    @Published var spacing: Double { didSet { defaults.set(spacing, forKey: Keys.spacing) } }

    @Published var showDate: Bool { didSet { defaults.set(showDate, forKey: Keys.showDate) } }

    @Published var dateFormat: DateFormatStyle {
        didSet {
            guard oldValue != dateFormat else { return }
            defaults.set(dateFormat.rawValue, forKey: Keys.dateFormat)
            invalidateFormatters()
        }
    }

    @Published var is24Hour: Bool {
        didSet {
            guard oldValue != is24Hour else { return }
            defaults.set(is24Hour, forKey: Keys.is24Hour)
            invalidateFormatters()
        }
    }

    // MARK: - Color (de)serialization

    /// Archival round-trip in the sRGB color space keeps colors portable
    /// across wide-gamut display configurations.
    private static func data(from color: Color) -> Data? {
        guard let nsColor = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        return try? NSKeyedArchiver.archivedData(withRootObject: nsColor, requiringSecureCoding: true)
    }

    private static func readColor(_ defaults: UserDefaults) -> Color? {
        guard let data = defaults.data(forKey: Keys.textColor),
              let nsColor = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data),
              let srgb = nsColor.usingColorSpace(.sRGB) else { return nil }
        return Color(nsColor: srgb)
    }

    // MARK: - Locale resolution

    /// The locale used for all user-visible formatting.
    ///
    /// `CFBundleAllowMixedLocalizations` (Info.plist) already makes the
    /// bundle resolve `Locale.current` against the user's macOS language —
    /// verified empirically (bundle: `de_DE`, sample "Mi. 28. Okt."). This
    /// helper adds a safety net for bundles without that key: when the
    /// process language differs from the user's first macOS language
    /// preference, the locale is composed from the raw preference.
    ///
    /// Centralizing this here keeps a future explicit "Date Language"
    /// override (System Default / English / German / …) a small change.
    static func effectiveLocale() -> Locale {
        let current = Locale.current
        let currentLanguage = current.language.languageCode?.identifier
        guard let preferredTag = Locale.preferredLanguages.first,
              let preferredLanguage = Locale(identifier: preferredTag).language.languageCode?.identifier,
              preferredLanguage != currentLanguage else {
            return current
        }
        return Locale(identifier: preferredTag)
    }

    // MARK: - Formatters

    /// The time uses an explicit, deterministic 12/24-hour layout so digits
    /// and layout never depend on system preferences, but keeps the effective
    /// system locale for the `a` meridiem symbols ("AM/PM" in the user's
    /// language) and regional digit rendering.
    private func rebuildTimeFormatter() {
        let formatter = DateFormatter()
        formatter.locale = Self.effectiveLocale()
        formatter.timeZone = .current
        formatter.isLenient = true
        formatter.dateFormat = is24Hour ? "HH:mm" : "h:mm a"
        timeFormatter = formatter
    }

    /// Formats through the effective system locale so weekday and month
    /// names follow macOS language settings; `short` keeps the existing
    /// weekday-style appearance, `long` spells the full date, and `numeric`
    /// uses an all-digit format via localized date templates.
    private func rebuildDateFormatter() {
        let formatter = DateFormatter()
        formatter.locale = Self.effectiveLocale()
        formatter.timeZone = .current
        formatter.doesRelativeDateFormatting = false
        switch dateFormat {
        case .short:
            formatter.setLocalizedDateFormatFromTemplate("EEEMMMd")
        case .long:
            formatter.dateStyle = .full
        case .numeric:
            formatter.setLocalizedDateFormatFromTemplate("yMd")
        }
        dateFormatter = formatter
    }

    func timeText(for date: Date) -> String {
        if timeFormatter == nil { rebuildTimeFormatter() }
        return timeFormatter!.string(from: date)
    }

    func dateText(for date: Date) -> String {
        if dateFormatter == nil { rebuildDateFormatter() }
        return dateFormatter!.string(from: date)
    }

    /// Drops the cached formatters so the next formatted read rebuilds them
    /// with the current style. Called on format changes (immediate update),
    /// when the Settings window opens, and on system locale changes.
    func invalidateFormatters() {
        timeFormatter = nil
        dateFormatter = nil
    }

    /// Reacts to macOS locale/region/calendar changes while running: forces
    /// immediate re-formatting of the displayed date. Registered in `init`.
    @objc private func currentLocaleDidChange() {
        invalidateFormatters()
        objectWillChange.send()
    }
}
