import AppKit

/// Owns the status bar menu and forwards its actions to the window controller.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private var statusItem: NSStatusItem?
    private var windowController: ClockWindowController?
    private var settingsController: SettingsWindowController?
    private let settings = AppearanceSettings()

    private var lockItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if flipTraceEnabled {
            print("[app] didFinishLaunching"); fflush(stdout)
        }
        #endif
        // Product Identity v1: register the bundled IBM Plex Mono faces
        // (process-scoped) before any UI is created, so the Settings window
        // renders in the product typeface even on Macs where the font is
        // not installed.
        Branding.registerBundledFonts()

        let clock = MinuteClock()
        clock.start()

        let controller = ClockWindowController(clock: clock, settings: settings)
        controller.restoreAndShow()
        windowController = controller

        settingsController = SettingsWindowController(settings: settings)

        statusItem = makeStatusItem()
    }

    // MARK: - Status bar

    private func makeStatusItem() -> NSStatusItem {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        let lock = NSMenuItem(
            title: "Lock Clock",
            action: #selector(toggleLock),
            keyEquivalent: ""
        )
        lock.target = self
        menu.addItem(lock)
        lockItem = lock

        let center = NSMenuItem(
            title: "Center Clock on Display",
            action: #selector(centerClock),
            keyEquivalent: ""
        )
        center.target = self
        menu.addItem(center)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit crønøs",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quit.target = self
        menu.addItem(quit)

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // Branding v0.1: the bundled vector symbol replaces the text title.
        // It is a template image (see Branding.menuBarImage), so macOS adapts
        // it to light and dark menu bars; dark mode keeps the clock readable
        // but must not tint the icon gold.
        if let menuBarImage = Branding.menuBarImage {
            item.button?.image = menuBarImage
        } else {
            item.button?.title = "crønøs"
        }
        item.menu = menu
        return item
    }

    /// Refreshes the menu titles before the menu is shown so the current
    /// mode is always visible. This also guarantees that the clock can always
    /// be recovered from the menu bar, even while the locked mode passes all
    /// mouse events through the window itself.
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let controller = windowController else { return }
        lockItem?.title = controller.isLocked ? "Unlock Clock" : "Lock Clock"
    }

    // MARK: - Actions

    @objc private func toggleLock() {
        guard let controller = windowController else { return }
        controller.setLocked(!controller.isLocked)
    }

    @objc private func centerClock() {
        windowController?.centerOnCurrentDisplay()
    }

    @objc private func openSettings() {
        settingsController?.show()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
