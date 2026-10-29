#if DEBUG
import AppKit
import SwiftUI

// Development-only harness of the flip animation, kept fully separated from
// the production code paths: it never touches `MinuteClock`, the clock
// window ('ClockWindowController'), any settings or persisted state. It
// exists only in DEBUG builds and is only reachable through the launch
// argument `--flip-demo`.
//
// Usage:
//
//     swift run cronos --flip-demo
//
// A small window replays representative digit transitions in sequence —
// one-digit minute flip, two-digit minute flip, four-digit flip, midnight,
// and the seconds cases (one-second flip, two-second rollover, minute and
// hour rollover with seconds) — each start value is shown briefly before
// the flip, so the 35 ms stagger ordering can be observed per case.
// The caption names the current case.

@MainActor
final class FlipDemo: NSObject, NSWindowDelegate {

    /// Representative transitions: caption, start time, and target time as
    /// `HH:MM` (four-digit face) or `HH:MM:SS` (six-digit face) strings.
    private static let cases: [(label: String, from: String, to: String)] = [
        ("01 one-digit minute: 14:32 → 14:33", "14:32", "14:33"),
        ("02 two-digit minute: 14:39 → 14:40", "14:39", "14:40"),
        ("03 four digits: 19:59 → 20:00", "19:59", "20:00"),
        ("04 midnight: 23:59 → 00:00", "23:59", "00:00"),
        ("05 one-digit second: 17:12:34 → 17:12:35", "17:12:34", "17:12:35"),
        ("06 seconds 09 → 10: 17:12:39 → 17:12:40", "17:12:39", "17:12:40"),
        ("07 seconds 59 → 00: 17:12:59 → 17:12:00", "17:12:59", "17:12:00"),
        ("08 minute with seconds: 17:12:34 → 17:13:35", "17:12:34", "17:13:35"),
        ("09 hour with seconds: 17:59:59 → 18:00:00", "17:59:59", "18:00:00"),
        ("10 seconds + midnight: 23:59:59 → 00:00:00", "23:59:59", "00:00:00"),
    ]

    /// `true` when the demo is requested via the `--flip-demo` launch
    /// argument.
    static func isRequested(arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains("--flip-demo")
    }

    /// The sole demo instance, retained while `app.run()` is active.
    private static var shared: FlipDemo?

    private let window: NSWindow

    /// Opens the demo window. The window has no app menu (the demo runs
    /// bare via `swift run`), so closing it terminates the process.
    static func run() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 300),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "crønøs — Flip Animation Demo (development only)"
        window.isReleasedWhenClosed = false
        window.center()
        window.contentView = NSHostingView(rootView: FlipDemoView(cases: cases))

        let demo = FlipDemo(window: window)
        window.delegate = demo
        shared = demo

        // Visible front-most without hiding the status bar app itself.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private init(window: NSWindow) {
        self.window = window
        super.init()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.terminate(nil)
    }
}

/// Cycles through the demo cases: every step shows a start time for a
/// moment, then applies the target time (which starts the actual flips
/// inside `FlipClockView`), then advances to the next case. The demo only
/// passes different digit strings — change detection, stagger computation,
/// and the choreography run in `FlipClockView` exactly as in production.
private struct FlipDemoView: View {

    let cases: [(label: String, from: String, to: String)]

    /// Duration each side of a transition is displayed.
    private static let stepInterval: TimeInterval = 1.6

    /// Presentation timeline: one state per tick, advanced atomically. The
    /// even indices hold a case's start value, the odd indices apply the
    /// case's target value. A single state write per tick guarantees
    /// FlipClockView receives one coherent value per render pass — no
    /// transient intermediate prop values (which would build ghost
    /// transitions with stale `from` digits — verified via --flip-trace).
    @State private var displayIndex = 0

    private var current: (label: String, from: String, to: String) { cases[displayIndex / 2 % cases.count] }

    private var clock: (hours: String, minutes: String, seconds: String?) {
        let value = (displayIndex % 2 == 0) ? current.from : current.to
        // `HH:MM` cases drive the four-card face; `HH:MM:SS` cases the
        // six-card face. Both run through the same FlipClockView path as
        // the production clock.
        let parts = value.components(separatedBy: ":")
        return (parts[0], parts[1], parts.count > 2 ? parts[2] : nil)
    }

    /// Comfortable demo size for observing the flap motion.
    private static let demoFontSize: Double = 72

    var body: some View {
        VStack(spacing: 18) {
            Text(current.label)
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .opacity(0.55)

            FlipClockView(
                hours: clock.hours,
                minutes: clock.minutes,
                seconds: clock.seconds,
                meridiem: nil,
                theme: .light,
                customCardColor: AppearanceSettings.defaultFlipCardColor,
                customBorderColor: nil,
                digitColor: AppearanceSettings.defaultColor,
                timeFontSize: Self.demoFontSize,
                cardSpacing: 8,
                digitFont: ClockFontFamily.system.timeFont(
                    size: FlipClockLayout.digitFontSize(for: Self.demoFontSize),
                    weight: .semibold
                ),
                indicatorFont: ClockFontFamily.system.timeFont(
                    size: FlipClockLayout.indicatorFontSize(for: Self.demoFontSize),
                    weight: .semibold
                )
            )

            Text("next flip every step — close the window (or Ctrl+C) to stop")
                .font(.system(size: 10))
                .opacity(0.35)
        }
        .padding(28)
        #if DEBUG
        .onChange(of: displayIndex) { _, newIndex in
            let stamp = Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 1000)
            print(String(format: "[demo %0.3f] displayIndex=%d clock=%@", stamp, newIndex, [clock.hours, clock.minutes, clock.seconds].compactMap { $0 }.joined(separator: ":")))
            fflush(stdout)
        }
        #endif
        .onReceive(
            Timer.publish(every: Self.stepInterval, on: .main, in: .common).autoconnect()
        ) { _ in
            displayIndex &+= 1
        }
    }
}

#endif
