import SwiftUI

/// Publishes the current date once per minute and immediately after system
/// clock changes (time zone updates, wake from sleep, manual clock edits).
@MainActor
final class MinuteClock: NSObject, ObservableObject {

    @Published private(set) var now: Date = .now

    private var timer: Timer?

    var timeText: String {
        Self.timeFormatter.string(from: now)
    }

    var dateText: String {
        Self.dateFormatter.string(from: now)
    }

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

    // MARK: - Formatters

    /// Fixed 24-hour format without seconds, independent of the user locale.
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    /// Localized date based on the system locale, e.g. "Mi., 28. Okt."
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate("EEEMMMd")
        return formatter
    }()
}

/// The clock face: dark gray 24-hour time plus the localized date on a fully
/// transparent background, sized to fit its content.
struct ClockView: View {

    @ObservedObject var clock: MinuteClock

    var body: some View {
        VStack(spacing: 2) {
            Text(clock.timeText)
                .font(.system(size: 42, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(clock.dateText)
                .font(.system(size: 14, weight: .medium))
        }
        .foregroundStyle(Color(white: 0.22))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.clear)
    }
}
