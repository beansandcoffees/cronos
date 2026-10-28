import AppKit
import SwiftUI

/// Manages the clock window: shows it, applies the lock and click-through
/// state, persists its position, and reacts to display connections and
/// disconnections.
@MainActor
final class ClockWindowController: NSObject, NSWindowDelegate {

    let window: ClockWindow

    private let clock: MinuteClock
    private let state: ClockState

    var isLocked: Bool { state.isLocked }
    var isClickThrough: Bool { state.isClickThrough }

    init(clock: MinuteClock) {
        self.clock = clock
        self.state = ClockState()

        let hostingController = NSHostingController(rootView: ClockView(clock: clock))
        hostingController.sizingOptions = [.preferredContentSize]

        let initialSize = hostingController.view.fittingSize
        window = ClockWindow(contentRect: NSRect(origin: .zero, size: initialSize))
        window.contentViewController = hostingController

        super.init()

        window.delegate = self

        applyLockState()
        applyClickThroughState()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    /// Restores the saved position (when possible) and shows the window
    /// without activating the application.
    func restoreAndShow() {
        placeWindow()
        window.orderFrontRegardless()
    }

    // MARK: - Menu bar commands

    func setLocked(_ locked: Bool) {
        state.isLocked = locked
        applyLockState()
    }

    func setClickThrough(_ enabled: Bool) {
        state.isClickThrough = enabled
        applyClickThroughState()
    }

    /// Centers the clock on the display it currently sits on.
    func centerOnCurrentDisplay() {
        centerOn(window.screen ?? DisplayManager.primaryScreen)
    }

    // MARK: - State application

    private func applyLockState() {
        window.isMovableByWindowBackground = !state.isLocked
    }

    private func applyClickThroughState() {
        window.ignoresMouseEvents = state.isClickThrough
    }

    // MARK: - Positioning

    private func placeWindow() {
        let savedOrigin = state.savedOriginInDisplay()
        let savedAnchor = state.savedAnchor()

        if let savedOrigin, let savedAnchor,
           let screen = DisplayManager.screen(matching: savedAnchor) {
            let origin = CGPoint(
                x: screen.frame.origin.x + savedOrigin.x,
                y: screen.frame.origin.y + savedOrigin.y
            )
            window.setFrame(
                DisplayManager.clamping(
                    NSRect(origin: origin, size: window.frame.size),
                    to: screen
                ),
                display: true
            )
            return
        }

        // First launch, or the saved display is no longer connected: fall
        // back to the primary display so the clock can never be inaccessible.
        centerOnPrimaryDisplay()
    }

    private func centerOnPrimaryDisplay() {
        centerOn(DisplayManager.primaryScreen)
    }

    private func centerOn(_ screen: NSScreen?) {
        guard let screen else { return }
        let visible = screen.visibleFrame
        var frame = window.frame
        frame.origin = CGPoint(
            x: visible.midX - frame.width / 2,
            y: visible.midY - frame.height / 2
        )
        window.setFrame(DisplayManager.clamping(frame, to: screen), display: true)
    }

    private func savePosition() {
        guard let screen = DisplayManager.screen(containing: window.frame) else { return }
        let originInDisplay = CGPoint(
            x: window.frame.origin.x - screen.frame.origin.x,
            y: window.frame.origin.y - screen.frame.origin.y
        )
        state.save(
            anchor: DisplayAnchor(
                name: screen.localizedName,
                width: screen.frame.width,
                height: screen.frame.height
            ),
            originInDisplay: originInDisplay
        )
    }

    // MARK: - Display changes

    @objc private func screenParametersDidChange() {
        if let screen = DisplayManager.screen(containing: window.frame) {
            // Geometry may have changed (e.g. resolution switch): keep the
            // clock fully visible on its display.
            window.setFrame(DisplayManager.clamping(window.frame, to: screen), display: true)
        } else {
            // The display the clock was on is gone: fall back to the primary
            // display, reusing the saved position when possible.
            placeWindow()
        }
    }

    // MARK: - NSWindowDelegate

    func windowDidMove(_ notification: Notification) {
        savePosition()
    }
}
