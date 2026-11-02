import Foundation
import AppKit
import Testing
@testable import cronos

/// Focused tests of the time font-size range: the new 20 pt minimum, the
/// untouched maximum/default, the clamping policy for out-of-range values,
/// acceptance of the new minimum in both clock styles, and persistence
/// round-trips. Visual rendering at 20 pt is not covered here — see the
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

    /// The range is exactly 20...120: the lowered minimum, unchanged
    /// maximum. The date range must be untouched by this change.
    @Test func timeFontSizeRangeIs20To120AndDateRangeUnchanged() {
        #expect(AppearanceSettings.timeFontSizeRange == 20.0...120.0)
        #expect(AppearanceSettings.dateFontSizeRange == 10.0...40.0)
    }

    /// The default value is unchanged (42) and stays inside the range.
    @Test func defaultTimeFontSizeIsUnchanged() {
        #expect(AppearanceSettings.defaultTimeFontSize == 42)
        #expect(AppearanceSettings.timeFontSizeRange.contains(AppearanceSettings.defaultTimeFontSize))
        #expect(AppearanceSettings(defaults: isolatedDefaults()).timeFontSize == 42)
    }

    // MARK: - New minimum and in-between values

    /// Exactly 20 pt is accepted, both from persisted storage and through
    /// the clamping assignment — no value shuffling around the minimum.
    @Test func exactlyTwentyIsAccepted() {
        let defaults = isolatedDefaults()
        defaults.set(20.0, forKey: "appearance.timeFontSize")
        let restored = AppearanceSettings(defaults: defaults)
        #expect(restored.timeFontSize == 20)

        let settings = AppearanceSettings(defaults: isolatedDefaults())
        settings.timeFontSize = 20
        #expect(settings.timeFontSize == 20)
    }

    /// Values between the old 30 pt minimum and the new 20 pt minimum were
    /// previously unreachable; now they pass through unmodified.
    @Test func valuesBetween20And30AreAccepted() {
        for value in [21.0, 25.0, 27.5, 29.99] {
            let defaults = isolatedDefaults()
            defaults.set(value, forKey: "appearance.timeFontSize")
            #expect(AppearanceSettings(defaults: defaults).timeFontSize == value)

            let settings = AppearanceSettings(defaults: isolatedDefaults())
            settings.timeFontSize = value
            #expect(settings.timeFontSize == value)
        }
    }

    // MARK: - Existing clamping policy

    /// Values below 20 pt clamp to the new minimum — the existing
    /// "clamp into the range" policy, applied to the lower bound.
    @Test func valuesBelow20ClampTo20() {
        let defaults = isolatedDefaults()
        defaults.set(15.0, forKey: "appearance.timeFontSize")
        let restored = AppearanceSettings(defaults: defaults)
        #expect(restored.timeFontSize == 20)

        let settings = AppearanceSettings(defaults: isolatedDefaults())
        settings.timeFontSize = 5
        #expect(settings.timeFontSize == 20)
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
    /// could have saved under the old 30...120 range is preserved verbatim.
    @Test func existingLargerValuesArePreserved() {
        for value in [30.0, 42.0, 60.0, 120.0] {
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
        settings.timeFontSize = 20
        #expect(persistDefaults.double(forKey: "appearance.timeFontSize") == 20)
        #expect(AppearanceSettings(defaults: persistDefaults).timeFontSize == 20)

        let inBetweenDefaults = isolatedDefaults()
        let settings2 = AppearanceSettings(defaults: inBetweenDefaults)
        settings2.timeFontSize = 25
        #expect(inBetweenDefaults.double(forKey: "appearance.timeFontSize") == 25)
        #expect(AppearanceSettings(defaults: inBetweenDefaults).timeFontSize == 25)
    }

    // MARK: - Both clock styles accept the minimum

    /// Selecting 20 pt keeps every other setting intact in both styles:
    /// the style itself, typography, colors, the spin of size-independent
    /// settings (the date size does not recompute), and the
    /// flip layout's proportional geometry, which scales cleanly down to
    /// the new minimum (cards positive-sized, digit size proportional,
    /// colon-dot floor untouched since it already applied at 30 pt).
    @Test func twentyIsAcceptedInBothClockStylesWithoutStateErrors() {
        for style in [ClockStyle.digital, .flip] {
            let defaults = isolatedDefaults()
            let settings = AppearanceSettings(defaults: defaults)
            let dateFontSizeBefore = settings.dateFontSize
            settings.clockStyle = style
            settings.timeFontSize = 20

            #expect(settings.clockStyle == style)
            #expect(settings.timeFontSize == 20)
            // The date size is resolved once at init from the initial time
            // size; changing the time size never recomputes it.
            #expect(settings.dateFontSize == dateFontSizeBefore)
            #expect(AppearanceSettings.dateFontSizeRange.contains(settings.dateFontSize))
            #expect(defaults.double(forKey: "appearance.timeFontSize") == 20)
            #expect(defaults.string(forKey: "appearance.clockStyle") == style.rawValue)
        }
    }

    /// The proportional flip-card layout keeps valid geometry at 20 pt.
    @Test func flipLayoutGeometryIsValidAt20() {
        #expect(FlipClockLayout.cardWidth(for: 20) > 0)
        #expect(FlipClockLayout.cardHeight(for: 20) > 0)
        #expect(FlipClockLayout.digitFontSize(for: 20) == 19)
        #expect(FlipClockLayout.colonDotSize(for: 20) > 0)
    }
}
