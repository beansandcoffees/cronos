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
    private var meridiemFormatter: DateFormatter?
    private enum Keys {
        /// Legacy shared text color from before time and date colors were
        /// split. Read once for migration; never written by this version.
        static let textColor = "appearance.textColor"
        static let fontSize = "appearance.fontSize"
        static let spacing = "appearance.spacing"
        static let showDate = "appearance.showDate"
        static let dateFormat = "appearance.dateFormat"
        static let is24Hour = "appearance.is24Hour"
        static let clockStyle = "appearance.clockStyle"
        static let timeFontFamily = "appearance.timeFontFamily"
        static let timeFontWeight = "appearance.timeFontWeight"
        static let dateFontFamily = "appearance.dateFontFamily"
        static let dateFontWeight = "appearance.dateFontWeight"
        static let flipCardTheme = "appearance.flipCardTheme"
        static let timeFontSize = "appearance.timeFontSize"
        static let dateFontSize = "appearance.dateFontSize"
        static let letterSpacing = "appearance.letterSpacing"
        static let timeColor = "appearance.timeColor"
        static let dateColor = "appearance.dateColor"
        static let flipCustomCardColor = "appearance.flipCustomCardColor"
        static let dateLetterSpacing = "appearance.dateLetterSpacing"
        static let flipCardSpacing = "appearance.flipCardSpacing"
        static let flipCardBorderColor = "appearance.flipCardBorderColor"
        static let showSeconds = "appearance.showSeconds"
    }

    /// Legacy font-size key from before time and date sizes were split.
    /// Read once for migration; never written by this version.
    private static let legacyFontSizeKey = Keys.fontSize

    /// Legacy shared text color key. Read once for migration; never
    /// written by this version.
    private static let legacyTextColorKey = Keys.textColor

    // MARK: - Defaults

    /// The original clock appearance, used as the migration fallback for
    /// both the time and the date color.
    static let defaultColor = Color(white: 0.22, opacity: 1)
    /// Default custom flip card color, matching the Light theme background.
    static let defaultFlipCardColor = Color(white: 0.96)
    static let defaultTimeFontSize: Double = 42
    static let defaultSpacing: Double = 2

    /// Sensible bounds mirroring the Settings sliders.
    static let timeFontSizeRange: ClosedRange<Double> = 20...120
    static let dateFontSizeRange: ClosedRange<Double> = 10...40
    static let letterSpacingRange: ClosedRange<Double> = -2...12
    static let dateLetterSpacingRange: ClosedRange<Double> = -2...12
    static let flipCardSpacingRange: ClosedRange<Double> = 0...32
    static let spacingRange: ClosedRange<Double> = 0...100

    /// The card spacing the pre-setting proportional layout produced for a
    /// given time size (`timeSize * 0.10`, rounded to the 1 pt slider step).
    /// Used to initialize the setting for existing users without changing
    /// their appearance noticeably.
    static func defaultFlipCardSpacing(for timeFontSize: Double) -> Double {
        min(max((timeFontSize * 0.10).rounded(), Self.flipCardSpacingRange.lowerBound), Self.flipCardSpacingRange.upperBound)
    }

    /// The date size the pre-split proportional rule produced for a given
    /// time size (`max(timeSize * 0.29, 11)`), clamped into the new range.
    /// Used to migrate existing users without changing their appearance.
    static func legacyDateFontSize(for timeFontSize: Double) -> Double {
        min(max(max(timeFontSize * 0.29, 11), Self.dateFontSizeRange.lowerBound), Self.dateFontSizeRange.upperBound)
    }

    private static func clamped(_ value: Double, to range: ClosedRange<Double>) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        // Colors: new keys → legacy shared text color → original default.
        // The legacy key stays in place (never written) as a downgrade
        // fallback, mirroring the font-size migration.
        let legacyColor = Self.readColor(defaults, key: Self.legacyTextColorKey) ?? Self.defaultColor
        timeColor = Self.readColor(defaults, key: Keys.timeColor) ?? legacyColor
        dateColor = Self.readColor(defaults, key: Keys.dateColor) ?? legacyColor
        flipCustomCardColor = Self.readColor(defaults, key: Keys.flipCustomCardColor) ?? Self.defaultFlipCardColor
        // Time size: new key → legacy pre-split key → default. The legacy
        // key is kept in place (never written) so it remains a valid
        // fallback for downgrades.
        var resolvedTimeFontSize = Self.defaultTimeFontSize
        if defaults.object(forKey: Keys.timeFontSize) != nil {
            resolvedTimeFontSize = Self.clamped(defaults.double(forKey: Keys.timeFontSize), to: Self.timeFontSizeRange)
        } else if defaults.object(forKey: Self.legacyFontSizeKey) != nil {
            resolvedTimeFontSize = Self.clamped(defaults.double(forKey: Self.legacyFontSizeKey), to: Self.timeFontSizeRange)
        }
        timeFontSize = resolvedTimeFontSize
        // Date size: new key → the size the old proportional rule produced
        // for the (migrated) time size, preserving the current appearance.
        if defaults.object(forKey: Keys.dateFontSize) != nil {
            dateFontSize = Self.clamped(defaults.double(forKey: Keys.dateFontSize), to: Self.dateFontSizeRange)
        } else {
            dateFontSize = Self.legacyDateFontSize(for: resolvedTimeFontSize)
        }
        letterSpacing = defaults.object(forKey: Keys.letterSpacing) == nil
            ? 0
            : Self.clamped(defaults.double(forKey: Keys.letterSpacing), to: Self.letterSpacingRange)
        dateLetterSpacing = defaults.object(forKey: Keys.dateLetterSpacing) == nil
            ? 0
            : Self.clamped(defaults.double(forKey: Keys.dateLetterSpacing), to: Self.dateLetterSpacingRange)
        flipCardSpacing = defaults.object(forKey: Keys.flipCardSpacing) == nil
            ? Self.defaultFlipCardSpacing(for: resolvedTimeFontSize)
            : Self.clamped(defaults.double(forKey: Keys.flipCardSpacing), to: Self.flipCardSpacingRange)
        flipCardBorderColor = Self.readColor(defaults, key: Keys.flipCardBorderColor)
        spacing = defaults.object(forKey: Keys.spacing) == nil
            ? Self.defaultSpacing
            : min(max(defaults.double(forKey: Keys.spacing), Self.spacingRange.lowerBound), Self.spacingRange.upperBound)
        showDate = defaults.object(forKey: Keys.showDate) == nil
            ? true
            : defaults.bool(forKey: Keys.showDate)
        // Seconds display: off by default so existing installations keep
        // their current appearance and minute-based behavior.
        showSeconds = defaults.object(forKey: Keys.showSeconds) == nil
            ? false
            : defaults.bool(forKey: Keys.showSeconds)
        dateFormat = DateFormatStyle(rawValue: defaults.string(forKey: Keys.dateFormat) ?? "") ?? .short
        is24Hour = defaults.object(forKey: Keys.is24Hour) == nil
            ? true
            : defaults.bool(forKey: Keys.is24Hour)
        clockStyle = ClockStyle(rawValue: defaults.string(forKey: Keys.clockStyle) ?? "") ?? .digital

        // Typography defaults preserve the original appearance: the time
        // uses the system family (rounded, semibold) and the date the
        // system family (default design, medium).
        timeFontFamily = ClockFontFamily(rawValue: defaults.string(forKey: Keys.timeFontFamily) ?? "") ?? .system
        timeFontWeight = ClockFontWeight(rawValue: defaults.string(forKey: Keys.timeFontWeight) ?? "") ?? .semibold
        dateFontFamily = ClockFontFamily(rawValue: defaults.string(forKey: Keys.dateFontFamily) ?? "") ?? .system
        dateFontWeight = ClockFontWeight(rawValue: defaults.string(forKey: Keys.dateFontWeight) ?? "") ?? .medium
        flipCardTheme = FlipCardTheme(rawValue: defaults.string(forKey: Keys.flipCardTheme) ?? "") ?? .auto

        // Graceful fallbacks for fonts missing on this Mac: drop to the
        // system family and clamp weights to what the family provides.
        // These assignments run in init, so they do not re-persist.
        if !timeFontFamily.isAvailable { timeFontFamily = .system }
        if !dateFontFamily.isAvailable { dateFontFamily = .system }
        timeFontWeight = timeFontWeight.nearest(in: timeFontFamily.supportedWeights)
        dateFontWeight = dateFontWeight.nearest(in: dateFontFamily.supportedWeights)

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

    @Published var timeColor: Color { didSet { defaults.set(Self.data(from: timeColor), forKey: Keys.timeColor) } }

    @Published var dateColor: Color { didSet { defaults.set(Self.data(from: dateColor), forKey: Keys.dateColor) } }

    @Published var flipCustomCardColor: Color {
        didSet { defaults.set(Self.data(from: flipCustomCardColor), forKey: Keys.flipCustomCardColor) }
    }

    @Published var timeFontSize: Double {
        didSet {
            let clamped = Self.clamped(timeFontSize, to: Self.timeFontSizeRange)
            if clamped != timeFontSize { timeFontSize = clamped }
            defaults.set(timeFontSize, forKey: Keys.timeFontSize)
        }
    }

    @Published var dateFontSize: Double {
        didSet {
            let clamped = Self.clamped(dateFontSize, to: Self.dateFontSizeRange)
            if clamped != dateFontSize { dateFontSize = clamped }
            defaults.set(dateFontSize, forKey: Keys.dateFontSize)
        }
    }

    @Published var letterSpacing: Double {
        didSet {
            let clamped = Self.clamped(letterSpacing, to: Self.letterSpacingRange)
            if clamped != letterSpacing { letterSpacing = clamped }
            defaults.set(letterSpacing, forKey: Keys.letterSpacing)
        }
    }

    @Published var dateLetterSpacing: Double {
        didSet {
            let clamped = Self.clamped(dateLetterSpacing, to: Self.dateLetterSpacingRange)
            if clamped != dateLetterSpacing { dateLetterSpacing = clamped }
            defaults.set(dateLetterSpacing, forKey: Keys.dateLetterSpacing)
        }
    }

    @Published var flipCardSpacing: Double {
        didSet {
            let clamped = Self.clamped(flipCardSpacing, to: Self.flipCardSpacingRange)
            if clamped != flipCardSpacing { flipCardSpacing = clamped }
            defaults.set(flipCardSpacing, forKey: Keys.flipCardSpacing)
        }
    }

    /// Optional custom border color for the flip cards. `nil` means "no
    /// custom border selected" — the theme-derived border is used. Once a
    /// color is picked it persists; switching themes never clears it.
    @Published var flipCardBorderColor: Color? {
        didSet {
            if let color = flipCardBorderColor, let data = Self.data(from: color) {
                defaults.set(data, forKey: Keys.flipCardBorderColor)
            }
        }
    }

    @Published var spacing: Double { didSet { defaults.set(spacing, forKey: Keys.spacing) } }

    @Published var showDate: Bool { didSet { defaults.set(showDate, forKey: Keys.showDate) } }

    /// Optional seconds display for both clock styles. Toggling changes the
    /// time format pattern, so the cached formatters are dropped for an
    /// immediate re-format.
    @Published var showSeconds: Bool {
        didSet {
            guard oldValue != showSeconds else { return }
            defaults.set(showSeconds, forKey: Keys.showSeconds)
            invalidateFormatters()
        }
    }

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

    @Published var clockStyle: ClockStyle {
        didSet { defaults.set(clockStyle.rawValue, forKey: Keys.clockStyle) }
    }

    @Published var timeFontFamily: ClockFontFamily {
        didSet {
            guard oldValue != timeFontFamily else { return }
            defaults.set(timeFontFamily.rawValue, forKey: Keys.timeFontFamily)
            // Keep the weight within what the new family actually provides.
            timeFontWeight = timeFontWeight.nearest(in: timeFontFamily.supportedWeights)
        }
    }

    @Published var timeFontWeight: ClockFontWeight {
        didSet { defaults.set(timeFontWeight.rawValue, forKey: Keys.timeFontWeight) }
    }

    @Published var dateFontFamily: ClockFontFamily {
        didSet {
            guard oldValue != dateFontFamily else { return }
            defaults.set(dateFontFamily.rawValue, forKey: Keys.dateFontFamily)
            dateFontWeight = dateFontWeight.nearest(in: dateFontFamily.supportedWeights)
        }
    }

    @Published var dateFontWeight: ClockFontWeight {
        didSet { defaults.set(dateFontWeight.rawValue, forKey: Keys.dateFontWeight) }
    }

    @Published var flipCardTheme: FlipCardTheme {
        didSet { defaults.set(flipCardTheme.rawValue, forKey: Keys.flipCardTheme) }
    }

    // MARK: - One-time copy actions

    /// Copies the time typography to the date. A one-time action — the two
    /// settings remain independent afterwards.
    func applyTimeFontToDate() {
        let family = timeFontFamily
        let weight = timeFontWeight
        dateFontFamily = family
        dateFontWeight = weight.nearest(in: family.supportedWeights)
    }

    /// Copies the date typography to the time. A one-time action — the two
    /// settings remain independent afterwards.
    func applyDateFontToTime() {
        let family = dateFontFamily
        let weight = dateFontWeight
        timeFontFamily = family
        timeFontWeight = weight.nearest(in: family.supportedWeights)
    }

    /// The border color currently in effect for the active card theme —
    /// the custom color when one was picked, otherwise the theme-derived
    /// border. Used as the starting value of the Border Color picker.
    func effectiveCardBorderColor(colorScheme: ColorScheme) -> Color {
        FlipCardPalette.resolve(
            theme: flipCardTheme,
            customCardColor: flipCustomCardColor,
            customBorderColor: flipCardBorderColor,
            colorScheme: colorScheme
        ).border
    }

    // MARK: - Color (de)serialization

    /// Archival round-trip in the sRGB color space keeps colors portable
    /// across wide-gamut display configurations.
    private static func data(from color: Color) -> Data? {
        guard let nsColor = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        return try? NSKeyedArchiver.archivedData(withRootObject: nsColor, requiringSecureCoding: true)
    }

    private static func readColor(_ defaults: UserDefaults, key: String) -> Color? {
        guard let data = defaults.data(forKey: key),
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
    /// language) and regional digit rendering. The optional seconds display
    /// extends the same pattern (no separate typography): `HH:mm` /
    /// `HH:mm:ss` in 24-hour mode, `h:mm a` / `h:mm:ss a` in 12-hour mode.
    private func rebuildTimeFormatter() {
        let formatter = DateFormatter()
        formatter.locale = Self.effectiveLocale()
        formatter.timeZone = .current
        formatter.isLenient = true
        switch (is24Hour, showSeconds) {
        case (true, false):  formatter.dateFormat = "HH:mm"
        case (true, true):   formatter.dateFormat = "HH:mm:ss"
        case (false, false): formatter.dateFormat = "h:mm a"
        case (false, true):  formatter.dateFormat = "h:mm:ss a"
        }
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

    /// The localized AM/PM symbol for the flip clock's indicator, or `nil`
    /// in 24-hour mode (where no indicator is shown). Uses the effective
    /// system locale so the symbol appears in the user's language.
    func meridiemText(for date: Date) -> String? {
        guard !is24Hour else { return nil }
        if meridiemFormatter == nil { rebuildMeridiemFormatter() }
        return meridiemFormatter!.string(from: date)
    }

    /// Standalone `a` pattern so the symbol comes from the same effective
    /// locale as the time text ("AM/PM", or the localized equivalent).
    private func rebuildMeridiemFormatter() {
        let formatter = DateFormatter()
        formatter.locale = Self.effectiveLocale()
        formatter.timeZone = .current
        formatter.isLenient = true
        formatter.dateFormat = "a"
        meridiemFormatter = formatter
    }

    /// Fixed two-digit hour/minute components for the flip clock. The flip
    /// face always shows four digits, including a leading zero for
    /// single-digit hours in 12-hour mode ("03:45"), so the card layout
    /// never changes with the time. Components are read from the calendar
    /// in the current time zone; hour/minute numbers are locale-independent.
    func flipTimeComponents(for date: Date) -> (hours: String, minutes: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        var hour = calendar.component(.hour, from: date)
        if !is24Hour {
            hour = hour % 12
            if hour == 0 { hour = 12 }
        }
        let minute = calendar.component(.minute, from: date)
        return (String(format: "%02d", hour), String(format: "%02d", minute))
    }

    /// Fixed two-digit seconds component for the flip clock's optional
    /// second card group ("07"), read from the calendar in the current time
    /// zone. The seconds digits are locale-independent, like hours/minutes.
    func flipSecondsComponent(for date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return String(format: "%02d", calendar.component(.second, from: date))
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
        meridiemFormatter = nil
    }

    /// Reacts to macOS locale/region/calendar changes while running: forces
    /// immediate re-formatting of the displayed date. Registered in `init`.
    @objc private func currentLocaleDidChange() {
        invalidateFormatters()
        objectWillChange.send()
    }
}
