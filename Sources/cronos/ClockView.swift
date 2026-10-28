import SwiftUI
import Combine

/// Publishes the current date once per minute and immediately after system
/// clock changes (time zone updates, wake from sleep, manual clock edits).
/// Formatting is owned by `AppearanceSettings`.
@MainActor
final class MinuteClock: NSObject, ObservableObject {

    @Published private(set) var now: Date = .now

    private var timer: Timer?

    func start() {
        tick()
        scheduleNextTick()

        // Resynchronize when the system clock changes so the displayed time
        // is correct even after large time jumps.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(systemClockDidChange),
            name: NSNotification.Name.NSSystemClockDidChange,
            object: nil
        )
    }

    // MARK: - Timer

    private func scheduleNextTick() {
        timer?.invalidate()

        // Fire shortly after the next full minute boundary so the displayed
        // time flips exactly when the minute changes.
        let secondsIntoMinute = now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
        let interval = max(60 - secondsIntoMinute + 0.05, 0.1)

        timer = Timer.scheduledTimer(
            timeInterval: interval,
            target: self,
            selector: #selector(timerFired),
            userInfo: nil,
            repeats: false
        )
    }

    @objc private func timerFired() {
        tick()
        scheduleNextTick()
    }

    @objc private func systemClockDidChange() {
        tick()
        scheduleNextTick()
    }

    private func tick() {
        now = .now
    }
}

/// The clock face: user-colored time plus the localized date on a fully
/// transparent background, sized to fit its content. All sizing, spacing,
/// and format values come from `AppearanceSettings`.
///
/// The time display is always the topmost element with a constant inner top
/// padding, which makes it the stable positioning anchor of the window.
struct ClockView: View {

    @ObservedObject var clock: MinuteClock
    @ObservedObject var settings: AppearanceSettings

    /// Measurement-only override: hides the date to measure the time-only
    /// layout height without touching the real settings. Always `false` for
    /// the visible clock.
    var dateHiddenForMeasurement = false

    /// Keeps the date visually consistent with the time size.
    private var dateFontSize: CGFloat {
        max(settings.fontSize * 0.29, 11)
    }

    private var showsDate: Bool {
        settings.showDate && !dateHiddenForMeasurement
    }

    var body: some View {
        Group {
            if showsDate {
                VStack(spacing: settings.spacing) {
                    timeText
                    dateText
                }
            } else {
                timeText
            }
        }
        .foregroundStyle(settings.textColor)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.clear)
    }

    private var timeText: some View {
        Text(settings.timeText(for: clock.now))
            .font(.system(size: settings.fontSize, weight: .semibold, design: .rounded))
            .monospacedDigit()
    }

    private var dateText: some View {
        Text(settings.dateText(for: clock.now))
            .font(.system(size: dateFontSize, weight: .medium))
    }
}
