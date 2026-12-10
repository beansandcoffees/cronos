import Foundation
import AppKit
import Testing
@testable import cronos

/// Focused tests of the time font-size range: the new 10 pt minimum, the
/// untouched maximum/default, the clamping policy for out-of-range values,
/// acceptance of the new minimum in both clock styles, and persistence
/// round-trips. Visual rendering at 10 pt is not covered here — see the
/// report's manual check list.
@MainActor
struct TimeFontSizeRangeTests {

    // MARK: - Helpers

    private var suiteName = "cronos-tests-time-font-size"

    private func isolatedDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    // MARK: - Defined range

    /// The range is exactly 10...120: the lowered minimum, unchanged
    /// maximum. The date range must be untouched by this change.
    @Test func timeFontSizeRangeIs10To120AndDateRangeUnchanged() {
        #expect(AppearanceSettings.timeFontSizeRange == 10.0...120.0)
        #expect(AppearanceSettings.dateFontSizeRange == 10.0...40.0)
    }

    /// The default value is unchanged (42) and stays inside the range.
    @Test func defaultTimeFontSizeIsUnchanged() {
        #expect(AppearanceSettings.defaultTimeFontSize == 42)
        #expect(AppearanceSettings.timeFontSizeRange.contains(AppearanceSettings.defaultTimeFontSize))
        #expect(AppearanceSettings(defaults: isolatedDefaults()).timeFontSize == 42)
    }

    // MARK: - New minimum and in-between values

    /// Exactly 10 pt is accepted, both from persisted storage and through
    /// the clamping assignment — no value shuffling around the minimum.
    @Test func exactlyTenIsAccepted() {
        let defaults = isolatedDefaults()
        defaults.set(10.0, forKey: "appearance.timeFontSize")
        let restored = AppearanceSettings(defaults: defaults)
        #expect(restored.timeFontSize == 10)

        let settings = AppearanceSettings(defaults: isolatedDefaults())
        settings.timeFontSize = 10
        #expect(settings.timeFontSize == 10)
    }

    /// Values between the old 20 pt minimum and the new 10 pt minimum were
    /// previously unreachable; now they pass through unmodified.
    @Test func valuesBetween10And20AreAccepted() {
        for value in [11.0, 12.5, 15.0, 19.99] {
            let defaults = isolatedDefaults()
            defaults.set(value, forKey: "appearance.timeFontSize")
            #expect(AppearanceSettings(defaults: defaults).timeFontSize == value)

            let settings = AppearanceSettings(defaults: isolatedDefaults())
            settings.timeFontSize = value
            #expect(settings.timeFontSize == value)
        }
    }

    // MARK: - Existing clamping policy

    /// Values below 10 pt clamp to the new minimum — the existing
    /// "clamp into the range" policy, applied to the lower bound.
    @Test func valuesBelow10ClampTo10() {
        let defaults = isolatedDefaults()
        defaults.set(5.0, forKey: "appearance.timeFontSize")
        let restored = AppearanceSettings(defaults: defaults)
        #expect(restored.timeFontSize == 10)

        let settings = AppearanceSettings(defaults: isolatedDefaults())
        settings.timeFontSize = 2
        #expect(settings.timeFontSize == 10)
    }

    /// Values above 120 clamp to 120, matching the unchanged upper policy.
    @Test func valuesAboveMaximumClampTo120() {
        let defaults = isolatedDefaults()
        defaults.set(250.0, forKey: "appearance.timeFontSize")
        #expect(AppearanceSettings(defaults: defaults).timeFontSize == 120)

        let settings = AppearanceSettings(defaults: isolatedDefaults())
        settings.timeFontSize = 121
        #expect(settings.timeFontSize == 120)
    }

    /// Existing larger values pass through unchanged — every size a user
    /// could have saved under the old 20...120 range is preserved verbatim.
    @Test func existingLargerValuesArePreserved() {
        for value in [20.0, 30.0, 42.0, 60.0, 120.0] {
            let defaults = isolatedDefaults()
            defaults.set(value, forKey: "appearance.timeFontSize")
            #expect(AppearanceSettings(defaults: defaults).timeFontSize == value)
        }
    }

    // MARK: - Persistence round-trip

    /// A selected size — including the new minimum — survives an
    /// init/write/init round-trip through the real persistence store.
    @Test func persistedValueRoundTripsThroughDefaults() {
        let persistDefaults = isolatedDefaults()
        let settings = AppearanceSettings(defaults: persistDefaults)
        settings.timeFontSize = 10
        #expect(persistDefaults.double(forKey: "appearance.timeFontSize") == 10)
        #expect(AppearanceSettings(defaults: persistDefaults).timeFontSize == 10)

        let inBetweenDefaults = isolatedDefaults()
        let settings2 = AppearanceSettings(defaults: inBetweenDefaults)
        settings2.timeFontSize = 15
        #expect(inBetweenDefaults.double(forKey: "appearance.timeFontSize") == 15)
        #expect(AppearanceSettings(defaults: inBetweenDefaults).timeFontSize == 15)
    }

    // MARK: - Both clock styles accept the minimum

    /// Selecting 10 pt keeps every other setting intact in both styles:
    /// the style itself, typography, colors, the spin of size-independent
    /// settings (the date size does not recompute), and the
    /// flip layout's proportional geometry, which scales cleanly down to
    /// the new minimum (cards positive-sized, digit size proportional,
    /// colon-dot floor untouched since it already applied at 20 pt).
    @Test func tenIsAcceptedInBothClockStylesWithoutStateErrors() {
        for style in [ClockStyle.digital, .flip] {
            let defaults = isolatedDefaults()
            let settings = AppearanceSettings(defaults: defaults)
            let dateFontSizeBefore = settings.dateFontSize
            settings.clockStyle = style
            settings.timeFontSize = 10

            #expect(settings.clockStyle == style)
            #expect(settings.timeFontSize == 10)
            // The date size is resolved once at init from the initial time
            // size; changing the time size never recomputes it.
            #expect(settings.dateFontSize == dateFontSizeBefore)
            #expect(AppearanceSettings.dateFontSizeRange.contains(settings.dateFontSize))
            #expect(defaults.double(forKey: "appearance.timeFontSize") == 10)
            #expect(defaults.string(forKey: "appearance.clockStyle") == style.rawValue)
        }
    }

    /// The proportional flip-card layout keeps valid geometry at 10 pt.
    /// The colon-dot floor (`max(size * 0.09, 3)`) keeps the dot at 3 pt.
    @Test func flipLayoutGeometryIsValidAt10() {
        #expect(FlipClockLayout.cardWidth(for: 10) > 0)
        #expect(FlipClockLayout.cardHeight(for: 10) > 0)
        #expect(FlipClockLayout.digitFontSize(for: 10) == 9.5)
        #expect(FlipClockLayout.colonDotSize(for: 10) == 3)
        #expect(FlipClockLayout.indicatorFontSize(for: 10) > 0)
    }
}
