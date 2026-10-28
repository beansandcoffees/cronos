import AppKit
import SwiftUI

/// Borderless, fully transparent, non-activating window that hosts the clock.
///
/// The window supports exactly two modes:
///
/// - **Floating (unlocked):** sits at `.floating` level above regular windows
///   and can be dragged freely.
/// - **Desktop (locked):** sits just below the Finder desktop-icon layer,
///   above the wallpaper, behind every regular application window. Mouse
///   events pass through; mode changes happen only via the menu bar.
///
/// The window never becomes key or main, so interacting with it never steals
/// focus from the active application.
final class ClockWindow: NSWindow {

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        // Fully transparent background so the clock blends into the wallpaper.
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false

        // Show the clock on every Space (including fullscreen Spaces):
        // [canJoinAllSpaces] keeps the window stable when switching Spaces,
        // Mission Control treats desktop-level windows like the wallpaper
        // rather than as regular windows.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false

        applyFloatingLevel()
    }

    // MARK: - Window levels

    /// The desktop-element level: directly below the Finder desktop icons and
    /// above the wallpaper. `kCGDesktopWindowLevel` alone would sit below the
    /// icon layer and can be covered by rendered wallpaper windows; placing
    /// the window at `desktopIconWindow - 1` is the reliable desktop-widget
    /// position used by native desktop utilities.
    private static let desktopLevel = NSWindow.Level(
        rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1
    )

    /// Moves the window into the desktop layer so it appears behind all
    /// regular application windows while staying visible on the desktop.
    func applyDesktopLevel() {
        level = Self.desktopLevel
        orderFrontRegardless()
    }

    /// Restores the floating positioning mode above regular windows.
    func applyFloatingLevel() {
        level = .floating
        orderFrontRegardless()
    }
}
