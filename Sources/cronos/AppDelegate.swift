import AppKit

/// Owns the status bar menu and forwards its actions to the window controller.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private var statusItem: NSStatusItem?
    private var windowController: ClockWindowController?

    private var lockItem: NSMenuItem?
    private var clickThroughItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let clock = MinuteClock()
        clock.start()

        let controller = ClockWindowController(clock: clock)
        controller.restoreAndShow()
        windowController = controller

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

        let clickThrough = NSMenuItem(
            title: "Enable Click-Through",
            action: #selector(toggleClickThrough),
            keyEquivalent: ""
        )
        clickThrough.target = self
        menu.addItem(clickThrough)
        clickThroughItem = clickThrough

        let center = NSMenuItem(
            title: "Center Clock on Display",
            action: #selector(centerClock),
            keyEquivalent: ""
        )
        center.target = self
        menu.addItem(center)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit crønøs",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quit.target = self
        menu.addItem(quit)

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "crønøs"
        item.menu = menu
        return item
    }

    /// Refreshes the menu titles before the menu is shown so the current lock
    /// and click-through state is always visible. This also guarantees that
    /// the clock can always be unlocked from the menu bar, even while
    /// click-through mode ignores mouse events on the window itself.
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let controller = windowController else { return }
        lockItem?.title = controller.isLocked ? "Unlock Clock" : "Lock Clock"
        clickThroughItem?.title = controller.isClickThrough ? "Disable Click-Through" : "Enable Click-Through"
    }

    // MARK: - Actions

    @objc private func toggleLock() {
        guard let controller = windowController else { return }
        controller.setLocked(!controller.isLocked)
    }

    @objc private func toggleClickThrough() {
        guard let controller = windowController else { return }
        controller.setClickThrough(!controller.isClickThrough)
    }

    @objc private func centerClock() {
        windowController?.centerOnCurrentDisplay()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
