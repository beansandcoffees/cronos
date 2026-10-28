import AppKit
import SwiftUI

/// Manages the clock window: shows it, switches between the floating and
/// desktop modes, persists its position, and reacts to display connections
/// and disconnections.
@MainActor
final class ClockWindowController: NSObject, NSWindowDelegate {

    let window: ClockWindow

    private let clock: MinuteClock
    private let state: ClockState

    var isLocked: Bool { state.isLocked }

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

        applyMode()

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

    /// Switches between desktop (locked) and floating (unlocked) mode.
    /// The current frame is preserved, so the clock never jumps when the
    /// mode changes.
    func setLocked(_ locked: Bool) {
        guard locked != state.isLocked else { return }
        savePosition()
        state.isLocked = locked
        applyMode()
    }

    /// Centers the clock on the display it currently sits on; works in both
    /// modes. Moving via this method persists the new position.
    func centerOnCurrentDisplay() {
        centerOn(window.screen ?? DisplayManager.primaryScreen)
    }

    // MARK: - Mode application

    /// Applies exactly one of the two interaction modes:
    ///
    /// - Locked: desktop layer, not movable, mouse events pass through.
    /// - Unlocked: floating level, draggable, mouse events enabled.
    ///
    /// Changing the window level does not touch the frame, so switching modes
    /// keeps the clock at the exact same position and size.
    private func applyMode() {
        window.isMovableByWindowBackground = !state.isLocked
        window.ignoresMouseEvents = state.isLocked

        if state.isLocked {
            window.applyDesktopLevel()
        } else {
            window.applyFloatingLevel()
        }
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
