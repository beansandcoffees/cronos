import AppKit
import SwiftUI

/// Owns the native Settings window. The window is created lazily and kept
/// alive afterwards so it can be reopened and brought to the front reliably.
///
/// Because the app runs with the `.accessory` activation policy (no Dock
/// icon), opening a window must also activate the application, otherwise the
/// Settings window would appear without ever becoming key.
///
/// Height handling: the SwiftUI content reports its natural height through
/// `SettingsView.onNaturalHeightChange`. The window's maximum height is that
/// natural height clamped to the usable height of the current display, so an
/// enlarged window never shows a tall empty area below the footer. Restored
/// frames taller than the limit are clamped; valid user-resized heights are
/// respected, and the window is never grown automatically when the content
/// expands (only the limit changes).
@MainActor
final class SettingsWindowController {

    private let settings: AppearanceSettings
    private var window: NSWindow?

    /// Keeps the window background in sync with the system appearance,
    /// including changes while the window is open.
    private var appearanceObservation: NSKeyValueObservation?

    /// Observes display changes (moves between screens, resolution) to
    /// reevaluate the height limit. `nonisolated(unsafe)`: observer removal
    /// in `deinit` (thread-safe API) from the nonisolated deinit.
    nonisolated(unsafe) private var screenChangeObserver: (any NSObjectProtocol)?

    /// Reapplies the height limit around live resizes. Verified root cause
    /// of the interactive overflow: once a live resize happened, the
    /// window's `maxSize` is no longer honored by the resize path, so a
    /// bottom-edge drag could grow the window past the content up to the
    /// display boundary. Reapplying the limit on every resize frame keeps
    /// the drag clamped at the content height; the end-of-resize clamp is
    /// the safety net (e.g. content shrunk during the drag).
    nonisolated(unsafe) private var liveResizeObserver: (any NSObjectProtocol)?
    nonisolated(unsafe) private var endResizeObserver: (any NSObjectProtocol)?

    /// Latest natural content height reported by the view.
    private var naturalContentHeight: CGFloat = 0

    /// Whether an autosaved frame existed when the window was created.
    private var hadRestoredFrame = false

    /// Whether the initial window height has already been configured once.
    private var didConfigureInitialHeight = false

    init(settings: AppearanceSettings) {
        self.settings = settings
    }

    deinit {
        if let screenChangeObserver {
            NotificationCenter.default.removeObserver(screenChangeObserver)
        }
        if let liveResizeObserver {
            NotificationCenter.default.removeObserver(liveResizeObserver)
        }
        if let endResizeObserver {
            NotificationCenter.default.removeObserver(endResizeObserver)
        }
    }

    /// Shows the Settings window, creating it on first use, and makes sure it
    /// reaches the front even when the app was not previously active.
    func show() {
        if window == nil {
            makeWindow()
        }
        updateHeightLimit(clampIfNeeded: true)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window?.orderFrontRegardless()
    }

    private func makeWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 700),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        // Hide the visible native title-bar text while keeping the
        // traffic-light buttons, window dragging, and the accessible
        // window title ("Settings" stays the AX title). The transparent
        // title bar paints with the adaptive window background, so the
        // fixed title-bar area matches the Settings surface exactly and
        // the scroll viewport starts below it — nothing scrolls behind
        // the traffic-light buttons.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        // Content minimum: the Settings content requires 460 pt
        // (`SettingsView.frame(minWidth:)`), so the window minimum must
        // match it — at 420 pt the content was wider than the window and
        // the right-hand value column clipped.
        window.minSize = NSSize(width: 460, height: 440)
        // Whether an autosaved frame exists must be read before
        // `setFrameAutosaveName` (which restores it).
        hadRestoredFrame = UserDefaults.standard.string(forKey: "NSWindow Frame SettingsWindow") != nil
        window.setFrameAutosaveName("SettingsWindow")
        // Product Identity v1: adaptive window background behind the branded
        // settings content — it also fills the transparent title-bar area.
        window.backgroundColor = Branding.nsWindowBackground(
            isDarkAppearance: NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        )
        let hostingView = NSHostingView(
            rootView: SettingsView(
                settings: settings,
                onNaturalHeightChange: { [weak self] height in
                    MainActor.assumeIsolated {
                        self?.naturalContentHeightDidChange(height)
                    }
                }
            )
        )
        window.contentView = hostingView
        // Provisional size only when no frame was restored; the natural
        // height callback then applies the generous initial height. A valid
        // restored frame is kept untouched.
        if !hadRestoredFrame {
            window.setContentSize(NSSize(width: 480, height: 700))
            window.center()
        }
        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.initial]) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.window?.backgroundColor = Branding.nsWindowBackground(
                    isDarkAppearance: NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                )
            }
        }
        screenChangeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeScreenNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.updateHeightLimit(clampIfNeeded: true)
            }
        }
        liveResizeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let window = self.window, self.naturalContentHeight > 0 else { return }
                // Reapply the frame limit only (no clamping mid-drag): the
                // freshly set maxSize keeps the ongoing drag at the limit.
                let limit = min(self.naturalContentHeight + self.titleBarHeight, self.usableScreenHeight(of: window))
                window.maxSize = NSSize(width: 10_000, height: limit)
            }
        }
        endResizeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didEndLiveResizeNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.updateHeightLimit(clampIfNeeded: true)
            }
        }
        self.window = window
    }

    // MARK: - Height limit

    /// Fixed title-bar height (frame minus content layout rect), computed
    /// from the live window so the title-bar area is counted exactly once.
    private var titleBarHeight: CGFloat {
        guard let window else { return 0 }
        return window.frame.height - window.contentLayoutRect.height
    }

    /// Applies the current height limit. The limit is the natural content
    /// height plus the title-bar area, clamped to the usable height of the
    /// window's display. Oversized frames are clamped (title bar stays
    /// anchored). The limit caps user resizing via `maxSize`; the window
    /// itself is never grown to match the content.
    private func updateHeightLimit(clampIfNeeded: Bool) {
        guard let window, naturalContentHeight > 0 else { return }
        applyLimit(
            min(naturalContentHeight + titleBarHeight, usableScreenHeight(of: window)),
            to: window,
            clampIfNeeded: clampIfNeeded
        )
    }

    private func usableScreenHeight(of window: NSWindow) -> CGFloat {
        (window.screen ?? NSScreen.main)?.visibleFrame.height ?? 0
    }

    private func applyLimit(_ limit: CGFloat, to window: NSWindow, clampIfNeeded: Bool) {
        guard limit > 0 else { return }
        window.maxSize = NSSize(width: 10_000, height: limit)
        guard clampIfNeeded, window.frame.height > limit + 0.5 else { return }
        var frame = window.frame
        frame.origin.y = frame.maxY - limit
        frame.size.height = limit
        window.setFrame(frame, display: true)
    }

    /// Called by the view whenever the natural content height changes
    /// (initial layout, conditional Cards section, text wrapping).
    private func naturalContentHeightDidChange(_ height: CGFloat) {
        naturalContentHeight = height
        guard let window else { return }
        let limit = min(height + titleBarHeight, usableScreenHeight(of: window))
        applyLimit(limit, to: window, clampIfNeeded: true)

        guard !didConfigureInitialHeight else { return }
        didConfigureInitialHeight = true
        // Generous initial height: show the full content when it fits the
        // display. A valid restored (autosaved) frame is respected; an
        // oversized restored frame is already clamped above.
        if !hadRestoredFrame {
            window.setContentSize(
                NSSize(width: window.contentLayoutRect.width, height: limit - titleBarHeight)
            )
            window.center()
        }
    }
}
