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
        window.title = "crønøs Settings"
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 420, height: 440)
        window.setFrameAutosaveName("SettingsWindow")
        window.contentView = NSHostingView(rootView: SettingsView(settings: settings))
        window.center()
        self.window = window
    }
}
