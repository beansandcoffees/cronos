import AppKit

/// Helpers for working with connected displays: locating the display that
/// contains the clock, matching saved display anchors, clamping frames into
/// visible areas, and providing a reliable fallback to the primary display.
@MainActor
enum DisplayManager {

    /// The primary screen (the one with the menu bar); `NSScreen.screens`
    /// always lists it first.
    static var primaryScreen: NSScreen? {
        NSScreen.screens.first
    }

    /// The screen with the largest overlap with the given frame, if any.
    static func screen(containing frame: NSRect) -> NSScreen? {
        var bestScreen: NSScreen?
        var bestArea: CGFloat = 0

        for screen in NSScreen.screens {
            let intersection = screen.frame.intersection(frame)
            let area = max(intersection.width, 0) * max(intersection.height, 0)
            if area > bestArea {
                bestArea = area
                bestScreen = screen
            }
        }

        return bestScreen
    }

    /// Finds the currently connected screen matching a saved display anchor.
    static func screen(matching anchor: DisplayAnchor) -> NSScreen? {
        NSScreen.screens.first {
            $0.localizedName == anchor.name
                && abs($0.frame.width - anchor.width) < 1
                && abs($0.frame.height - anchor.height) < 1
        }
    }

    /// Clamps a window frame so it stays fully inside the visible area of the
    /// given screen. This guarantees the clock can never end up permanently
    /// inaccessible outside of any display.
    static func clamping(_ frame: NSRect, to screen: NSScreen) -> NSRect {
        let visible = screen.visibleFrame
        var origin = frame.origin

        // The max() guards handle windows that are larger than the visible
        // area (e.g. very small screens).
        origin.x = min(max(origin.x, visible.minX), max(visible.minX, visible.maxX - frame.width))
        origin.y = min(max(origin.y, visible.minY), max(visible.minY, visible.maxY - frame.height))

        return NSRect(origin: origin, size: frame.size)
    }
}
