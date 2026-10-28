import AppKit
import SwiftUI

/// Borderless, fully transparent, non-activating window that hosts the clock.
///
/// The window never becomes key or main, so interacting with it never steals
/// focus from the active application. Dragging works through
/// `isMovableByWindowBackground` and is disabled while the clock is locked.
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

        // Float above regular windows and show the clock on every Space
        // (including fullscreen Spaces).
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }
}
