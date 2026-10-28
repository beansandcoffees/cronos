import CoreGraphics
import Foundation
import AppKit

/// Matches a saved position to one of the currently connected displays.
///
/// `CGDirectDisplayID` values are not stable across reboots, so a display is
/// identified by its localized name combined with its dimensions instead.
struct DisplayAnchor: Codable, Equatable {
    var name: String
    var width: CGFloat
    var height: CGFloat
}

/// Reads and writes the clock preferences using UserDefaults.
///
/// The clock position is stored as an **anchor point**: the top-center of
/// the clock window, expressed relative to the anchored display's frame
/// origin. Because the time display is always the topmost element of the
/// window layout (separated from the window edge by fixed padding), this
/// anchor keeps the time display stable across appearance changes, display
/// rearrangements, and relaunches.
///
/// The window size is persisted alongside the anchor, so a relaunch can
/// reconstruct the exact frame during restore — before SwiftUI commits its
/// first layout pass, when intrinsic sizing is not yet available.
///
/// Appearance settings live in `AppearanceSettings` under a separate
/// `appearance.*` namespace; nothing in this class depends on them.
@MainActor
final class ClockState {

    private let defaults: UserDefaults

    private enum Keys {
        static let displayAnchor = "clock.anchor.display"
        static let anchorPointX = "clock.timeAnchor.x"
        static let anchorPointY = "clock.timeAnchor.y"
        static let contentWidth = "clock.contentSize.width"
        static let contentHeight = "clock.contentSize.height"
        static let isLocked = "clock.isLocked"

        // Legacy keys from before the anchor-point scheme. Read once for
        // migration, then removed.
        static let legacyOriginX = "clock.origin.inDisplay.x"
        static let legacyOriginY = "clock.origin.inDisplay.y"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Interaction mode

    /// The interaction mode is stored explicitly so the clock survives relaunch
    /// in the same mode. `false` means unlocked (floating), and the default is
    /// locked (desktop mode).
    var isLocked: Bool {
        get {
            defaults.object(forKey: Keys.isLocked) == nil
                ? isLockedDefault
                : defaults.bool(forKey: Keys.isLocked)
        }
        set { defaults.set(newValue, forKey: Keys.isLocked) }
    }

    /// The clock starts in locked (desktop) mode on first launch.
    private let isLockedDefault = true

    // MARK: - Anchor point

    struct SavedPosition: Equatable {
        var anchor: DisplayAnchor
        /// Window top-center, relative to the display's frame origin.
        var anchorPoint: CGPoint
        /// Window content size when the position was saved.
        var contentSize: CGSize
    }

    /// Returns the saved anchor point, content size, and display, or nil when
    /// no valid anchor exists.
    func savedPosition() -> SavedPosition? {
        guard defaults.object(forKey: Keys.anchorPointX) != nil,
              defaults.object(forKey: Keys.anchorPointY) != nil,
              let data = defaults.data(forKey: Keys.displayAnchor),
              let anchor = try? JSONDecoder().decode(DisplayAnchor.self, from: data) else { return nil }
        return SavedPosition(
            anchor: anchor,
            anchorPoint: CGPoint(
                x: defaults.double(forKey: Keys.anchorPointX),
                y: defaults.double(forKey: Keys.anchorPointY)
            ),
            contentSize: CGSize(
                width: defaults.double(forKey: Keys.contentWidth),
                height: defaults.double(forKey: Keys.contentHeight)
            )
        )
    }

    /// Persists the anchor point (window top-center) and window size relative
    /// to the frame origin of the given display.
    func save(anchorPoint: CGPoint, contentSize: CGSize, on anchor: DisplayAnchor) {
        if let data = try? JSONEncoder().encode(anchor) {
            defaults.set(data, forKey: Keys.displayAnchor)
        }
        defaults.set(Double(anchorPoint.x), forKey: Keys.anchorPointX)
        defaults.set(Double(anchorPoint.y), forKey: Keys.anchorPointY)
        defaults.set(Double(contentSize.width), forKey: Keys.contentWidth)
        defaults.set(Double(contentSize.height), forKey: Keys.contentHeight)
    }

    // MARK: - Legacy migration

    /// The bottom-left window origin stored by the pre-anchor scheme, or nil.
    /// Used only by the one-time migration in `ClockWindowController`.
    func legacyOriginInDisplay() -> CGPoint? {
        guard defaults.object(forKey: Keys.legacyOriginX) != nil,
              defaults.object(forKey: Keys.legacyOriginY) != nil else { return nil }
        return CGPoint(
            x: defaults.double(forKey: Keys.legacyOriginX),
            y: defaults.double(forKey: Keys.legacyOriginY)
        )
    }

    /// Legacy display anchor of the pre-anchor scheme, or nil.
    func legacyDisplayAnchor() -> DisplayAnchor? {
        guard let data = defaults.data(forKey: Keys.displayAnchor) else { return nil }
        return try? JSONDecoder().decode(DisplayAnchor.self, from: data)
    }

    /// Removes the legacy origin keys after a successful migration.
    func clearLegacyPosition() {
        defaults.removeObject(forKey: Keys.legacyOriginX)
        defaults.removeObject(forKey: Keys.legacyOriginY)
    }
}
