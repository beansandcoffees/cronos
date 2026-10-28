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

/// The clock face: dispatches between the digital and the flip style. All
/// sizing, spacing, and format values come from `AppearanceSettings`.
///
/// Every style keeps the same layout contract: the time display is the
/// topmost element with a constant inner top padding, which makes it the
/// stable positioning anchor of the window, and the optional date sits
/// horizontally centered below it.
struct ClockView: View {

    @ObservedObject var clock: MinuteClock
    @ObservedObject var settings: AppearanceSettings

    /// Measurement-only override: hides the date to measure the time-only
    /// layout height without touching the real settings. Always `false` for
    /// the visible clock.
    var dateHiddenForMeasurement = false

    private var showsDate: Bool {
        settings.showDate && !dateHiddenForMeasurement
    }

    var body: some View {
        Group {
            if showsDate {
                VStack(spacing: settings.spacing) {
                    timeDisplay
                    dateText
                }
            } else {
                timeDisplay
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, ClockLayout.verticalPadding)
        .background(Color.clear)
    }

    @ViewBuilder
    private var timeDisplay: some View {
        switch settings.clockStyle {
        case .digital:
            DigitalClockView(
                text: settings.timeText(for: clock.now),
                fontSize: settings.timeFontSize,
                family: settings.timeFontFamily,
                weight: settings.timeFontWeight,
                letterSpacing: settings.letterSpacing
            )
            .foregroundStyle(settings.timeColor)
        case .flip:
            // The flip digits use the time font family and the user-selected
            // time font weight, so both styles respond to the same weight
            // setting. Digits, colon, and the AM/PM indicator all use the
            // independent Time Color; card backgrounds come from the card
            // theme. The fonts are composed here so a future version can
            // make flip typography configurable without touching the flip
            // components.
            let components = settings.flipTimeComponents(for: clock.now)
            FlipClockView(
                hours: components.hours,
                minutes: components.minutes,
                meridiem: settings.meridiemText(for: clock.now),
                theme: settings.flipCardTheme,
                customCardColor: settings.flipCustomCardColor,
                customBorderColor: settings.flipCardBorderColor,
                digitColor: settings.timeColor,
                timeFontSize: settings.timeFontSize,
                cardSpacing: settings.flipCardSpacing,
                digitFont: settings.timeFontFamily.timeFont(
                    size: FlipClockLayout.digitFontSize(for: settings.timeFontSize),
                    weight: settings.timeFontWeight
                ),
                indicatorFont: settings.timeFontFamily.timeFont(
                    size: FlipClockLayout.indicatorFontSize(for: settings.timeFontSize),
                    weight: .semibold
                )
            )
        }
    }

    /// The date uses the same tracking compensation as the digital time
    /// (SwiftUI adds the spacing after the last glyph as well), so the date
    /// expands and contracts symmetrically around its center and the time
    /// display never moves.
    private var dateText: some View {
        Text(settings.dateText(for: clock.now))
            .font(settings.dateFontFamily.dateFont(size: settings.dateFontSize, weight: settings.dateFontWeight))
            .tracking(settings.dateLetterSpacing)
            .padding(.trailing, -settings.dateLetterSpacing)
            .foregroundStyle(settings.dateColor)
    }
}

/// The classic text clock: a single time string in the user-selected time
/// typography. With the default settings (system family, semibold, zero
/// tracking) it renders exactly like the original implementation.
///
/// Tracking note: SwiftUI applies `.tracking()` after the last glyph as
/// well (verified empirically), which shifts the visual center left by
/// half the tracking value. The negative trailing padding compensates that
/// extra advance, so the text stays optically centered and the measured
/// width equals the ink width.
struct DigitalClockView: View {

    let text: String
    let fontSize: CGFloat
    let family: ClockFontFamily
    let weight: ClockFontWeight
    let letterSpacing: Double

    var body: some View {
        Text(text)
            .font(family.timeFont(size: fontSize, weight: weight))
            .tracking(letterSpacing)
            .padding(.trailing, -letterSpacing)
            .monospacedDigit()
    }
}
