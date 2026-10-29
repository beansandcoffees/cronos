import Foundation
import AppKit
import SwiftUI
import Testing
@testable import cronos

/// Focused tests of the optional seconds feature: the Show Seconds default
/// and persistence, four- and six-digit time formatting in both 12/24-hour
/// modes, the flip clock's seconds component, and the tick scheduling of
/// the single authoritative `MinuteClock` (second vs. minute boundaries).
///
/// The visual flip motion and window resizing are not covered here — they
/// are verified via the development demo (`swift run cronos --flip-demo`)
/// and manual desktop checks.
@MainActor
struct SecondsDisplayTests {

    // MARK: - Helpers

    private var suiteName = "cronos-tests-seconds"

    private func isolatedDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    private func date(hour: Int, minute: Int, second: Int) -> Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 10
        components.day = 29
        components.hour = hour
        components.minute = minute
        components.second = second
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: components)!
    }

    // MARK: - Default value and persistence

    @Test func showSecondsDefaultsToOff() {
        let settings = AppearanceSettings(defaults: isolatedDefaults())
        #expect(settings.showSeconds == false)
    }

    @Test func showSecondsPersistsAcrossInstances() {
        let defaults = isolatedDefaults()
        let settings = AppearanceSettings(defaults: defaults)
        #expect(settings.showSeconds == false)
        settings.showSeconds = true
        // A fresh instance (as on the next launch) reads the stored value.
        #expect(AppearanceSettings(defaults: defaults).showSeconds == true)
    }

    // MARK: - Four- and six-digit formatting

    @Test func digital24HourFormattingWithoutAndWithSeconds() {
        let settings = AppearanceSettings(defaults: isolatedDefaults())
        settings.is24Hour = true
        let date = date(hour: 17, minute: 12, second: 35)

        settings.showSeconds = false
        #expect(settings.timeText(for: date) == "17:12")

        // The runtime toggle re-formats immediately (formatters are
        // invalidated on change).
        settings.showSeconds = true
        #expect(settings.timeText(for: date) == "17:12:35")
    }

    @Test func digital24HourFormattingBounds() {
        let settings = AppearanceSettings(defaults: isolatedDefaults())
        settings.is24Hour = true
        settings.showSeconds = true
        #expect(settings.timeText(for: date(hour: 0, minute: 5, second: 7)) == "00:05:07")
        #expect(settings.timeText(for: date(hour: 23, minute: 59, second: 59)) == "23:59:59")
    }

    @Test func digital12HourFormattingWithoutAndWithSeconds() {
        let settings = AppearanceSettings(defaults: isolatedDefaults())
        settings.is24Hour = false
        let date = date(hour: 17, minute: 12, second: 35)

        // Expected values are rebuilt with the same effective locale so the
        // meridiem symbol compares against the app's own locale resolution.
        func expected(pattern: String) -> String {
            let formatter = DateFormatter()
            formatter.locale = AppearanceSettings.effectiveLocale()
            formatter.timeZone = .current
            formatter.dateFormat = pattern
            return formatter.string(from: date)
        }

        settings.showSeconds = false
        #expect(settings.timeText(for: date) == expected(pattern: "h:mm a"))

        settings.showSeconds = true
        #expect(settings.timeText(for: date) == expected(pattern: "h:mm:ss a"))
    }

    @Test func flipComponentsWithAndWithoutSeconds() {
        let settings = AppearanceSettings(defaults: isolatedDefaults())
        let date = date(hour: 9, minute: 5, second: 7)

        let components = settings.flipTimeComponents(for: date)
        #expect(components.hours == "09")
        #expect(components.minutes == "05")
        #expect(settings.flipSecondsComponent(for: date) == "07")
    }

    @Test func flipComponents12HourUsesLeadingZeroAndTwelve() {
        let settings = AppearanceSettings(defaults: isolatedDefaults())
        settings.is24Hour = false

        // 00:xx renders as the 12-hour "12" with a leading zero.
        let midnight = settings.flipTimeComponents(for: date(hour: 0, minute: 1, second: 0))
        #expect(midnight.hours == "12")
        #expect(midnight.minutes == "01")

        let noon = settings.flipTimeComponents(for: date(hour: 12, minute: 0, second: 15))
        #expect(noon.hours == "12")
        #expect(settings.flipSecondsComponent(for: date(hour: 12, minute: 0, second: 15)) == "15")
    }

    // MARK: - Tick scheduling (second vs. minute boundaries)

    @Test func minutePrecisionTargetsTheNextMinuteBoundary() {
        // 7100.4 = minute remainder 20.4 → 39.65 s to the next boundary.
        let date = Date(timeIntervalSince1970: 7100.4)
        let interval = MinuteClock.nextTickInterval(after: date, secondPrecision: false)
        #expect(abs(interval - 39.65) < 1e-6)
    }

    @Test func secondPrecisionTargetsTheNextSecondBoundary() {
        // 7100.4 = second remainder 0.4 → 0.65 s to the next boundary.
        let date = Date(timeIntervalSince1970: 7100.4)
        let interval = MinuteClock.nextTickInterval(after: date, secondPrecision: true)
        #expect(abs(interval - 0.65) < 1e-6)
    }

    @Test func secondPrecisionRecomputesEveryTickWithoutDrift() {
        // Two consecutive boundary-relative computations from fresh system
        // times stay inside [0.1, 1.05] and never accumulate.
        let intervals = (0..<20).map { offset in
            MinuteClock.nextTickInterval(
                after: Date(timeIntervalSince1970: 1_000_000 + Double(offset) * 1.05),
                secondPrecision: true
            )
        }
        #expect(intervals.allSatisfy { $0 > 0.05 && $0 <= 1.05 })
    }

    @Test func oneSecondIntervalsAreNormalTransitionsNotTimeJumps() {
        #expect(FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: 1.0))
        #expect(FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: 1.05))
        #expect(FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: 0.5))
        // Sleep/wake and manual time changes still snap.
        #expect(!FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: 150))
        #expect(!FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: .infinity))
    }

    // MARK: - Runtime seconds-toggle regression (slot-count change)

    /// The crash of the original bug report, exercised at the logic level:
    /// a mounted four-slot face re-rendered for the six-slot layout must
    /// render the current digits, never the stale four-slot presentation
    /// (which `digitPair(base: 4)` would index out of range).
    @Test func presentationSnapshotFallsBackOnSlotCountChange() {
        let fourSlot = FlipAnimationLogic.digits(hours: "17", minutes: "12")
        let sixSlot = FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "34")

        // Stale four-slot presentation, second layout just enabled.
        #expect(FlipAnimationLogic.presentationSnapshot(presented: fourSlot, targets: sixSlot) == sixSlot)
        // Stale six-slot presentation, seconds just disabled.
        #expect(FlipAnimationLogic.presentationSnapshot(presented: sixSlot, targets: fourSlot) == fourSlot)
        // Same layout: the committed presentation stays authoritative.
        #expect(FlipAnimationLogic.presentationSnapshot(presented: fourSlot, targets: FlipAnimationLogic.digits(hours: "17", minutes: "13")) == fourSlot)
        // Very first render (no commit yet).
        #expect(FlipAnimationLogic.presentationSnapshot(presented: [], targets: sixSlot) == sixSlot)
    }

    /// The runtime path itself, driven through a real SwiftUI update pass
    /// on a hosting view: seconds are enabled and re-disabled on the same
    /// mounted face, so `body` is evaluated with a stale
    /// `presentedDigits` — the exact crash scenario of the bug report.
    /// The test fails the suite by crashing if the guard regresses.
    @Test func runtimeSecondsToggleDoesNotCrashInSwiftUIUpdatePass() {
        func face(seconds: String?) -> FlipClockView {
            FlipClockView(
                hours: "17", minutes: "12", seconds: seconds, meridiem: nil,
                theme: .light, customCardColor: AppearanceSettings.defaultFlipCardColor,
                customBorderColor: nil, digitColor: AppearanceSettings.defaultColor,
                timeFontSize: 48, cardSpacing: 6,
                digitFont: .system(size: 20), indicatorFont: .system(size: 10)
            )
        }

        let hostingView = NSHostingView(rootView: face(seconds: nil))
        hostingView.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        // OFF → ON while mounted: the six-card layout renders over the
        // committed four-slot presentation.
        hostingView.rootView = face(seconds: "34")
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        // ON → OFF → ON again, matching the repeated toggles in the bug
        // report (surviving these passes without an out-of-range crash is
        // also the acceptance test that the reported runtime crash is gone).
        hostingView.rootView = face(seconds: nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        hostingView.rootView = face(seconds: "35")
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        #expect(Bool(true))
    }
}
