import AppKit
import SwiftUI

/// Owns the native Settings window. The window is created lazily and kept
/// alive afterwards so it can be reopened and brought to the front reliably.
///
/// Because the app runs with the `.accessory` activation policy (no Dock
/// icon), opening a window must also activate the application, otherwise the
/// Settings window would appear without ever becoming key.
@MainActor
final class SettingsWindowController {

    private let settings: AppearanceSettings
    private var window: NSWindow?

    init(settings: AppearanceSettings) {
        self.settings = settings
    }

    /// Shows the Settings window, creating it on first use, and makes sure it
    /// reaches the front even when the app was not previously active.
    func show() {
        if window == nil {
            makeWindow()
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window?.orderFrontRegardless()
    }

    private func makeWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 640),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 420, height: 440)
        window.setFrameAutosaveName("SettingsWindow")
        // Branding v0.1: pure white window background behind the branded
        // settings content (the SwiftUI stack paints white anyway; this also
        // covers the area behind the title bar inset).
        window.backgroundColor = .white
        // The branding header (wordmark + SETTINGS) adds ~110 pt above the
        // form; raise the default height so the form keeps its useful height.
        window.contentView = NSHostingView(rootView: SettingsView(settings: settings))
        window.setContentSize(NSSize(width: 480, height: 700))
        window.center()
        self.window = window
    }
}
