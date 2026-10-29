import SwiftUI
import Combine

/// Publishes the current date on minute boundaries, or on second boundaries
/// when seconds are displayed, and immediately after system clock changes
/// (time zone updates, wake from sleep, manual clock edits).
/// Formatting is owned by `AppearanceSettings`.
@MainActor
final class MinuteClock: NSObject, ObservableObject {

    @Published private(set) var now: Date = .now

    private var timer: Timer?

    /// Seconds-precision mode of the single authoritative tick scheduler.
    /// `false` (desktop default): ticks on minute boundaries and the timer
    /// stays idle in between. `true`: ticks shortly after every actual
    /// second boundary, always recomputed from the fresh system time, so
    /// repeated fixed delays never accumulate drift.
    ///
    /// Toggling this property re-publishes the current time immediately and
    /// reschedules the timer, so the precision changes promptly in both
    /// directions (already elapsed time within the new period is picked up
    /// on the next boundary).
    var secondPrecision = false {
        didSet {
            guard oldValue != secondPrecision else { return }
            tick()
            scheduleNextTick()
        }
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

    /// The interval until the next tick, scheduled relative to a real
    /// period boundary (minute or second) so the display flips exactly when
    /// the time changes. Pure and static for unit testing; `secondPrecision`
    /// selects the one-second period.
    static func nextTickInterval(after date: Date, secondPrecision: Bool) -> TimeInterval {
        let period: TimeInterval = secondPrecision ? 1 : 60
        let secondsIntoPeriod = date.timeIntervalSince1970.truncatingRemainder(dividingBy: period)
        return max(period - secondsIntoPeriod + 0.05, 0.1)
    }

    private func scheduleNextTick() {
        timer?.invalidate()

        timer = Timer.scheduledTimer(
            timeInterval: Self.nextTickInterval(after: now, secondPrecision: secondPrecision),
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

    /// The clock face style rendered by `timeDisplay`. Temporary DEBUG
    /// override for tracing the flip face inside the real desktop pipeline
    /// (`--flip-trace`): renders the flip style without touching any
    /// persisted settings.
    private var activeClockStyle: ClockStyle {
        #if DEBUG
        if flipTraceEnabled { return .flip }
        #endif
        return settings.clockStyle
    }

    @ViewBuilder
    private var timeDisplay: some View {
        switch activeClockStyle {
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
            flipFace
        }
    }

    @ViewBuilder
    private var flipFace: some View {
        let components = settings.flipTimeComponents(for: clock.now)
        FlipClockView(
            hours: components.hours,
            minutes: components.minutes,
            seconds: settings.showSeconds ? settings.flipSecondsComponent(for: clock.now) : nil,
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
            ),
            digitVerticalOffset: settings.timeFontFamily.flipDigitVerticalOffset(
                for: FlipClockLayout.digitFontSize(for: settings.timeFontSize)
            )
        )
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
