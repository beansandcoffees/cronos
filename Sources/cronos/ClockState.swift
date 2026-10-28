import CoreGraphics
import Foundation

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
/// The window position is stored as an origin relative to the anchored
/// display's frame origin, which keeps it portable across display
/// arrangement changes.
@MainActor
final class ClockState {

    private let defaults: UserDefaults

    private enum Keys {
        static let anchor = "clock.anchor.display"
        static let originX = "clock.origin.inDisplay.x"
        static let originY = "clock.origin.inDisplay.y"
        static let isLocked = "clock.isLocked"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The interaction mode is stored explicitly so the clock survives relaunch
    /// in the same mode. `false` means unlocked (floating), and the default is
    /// locked (desktop mode), matching `isLockedDefault`.
    ///
    /// Future additions (e.g. appearance settings) should follow the same
    /// pattern: an explicitly stored key plus a well-defined default, so the
    /// persistence layer stays trivially extensible.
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

    /// The saved origin in coordinates relative to the anchored display, or
    /// nil when no position has been persisted yet.
    func savedOriginInDisplay() -> CGPoint? {
        guard defaults.object(forKey: Keys.originX) != nil,
              defaults.object(forKey: Keys.originY) != nil else { return nil }
        return CGPoint(
            x: defaults.double(forKey: Keys.originX),
            y: defaults.double(forKey: Keys.originY)
        )
    }

    func savedAnchor() -> DisplayAnchor? {
        guard let data = defaults.data(forKey: Keys.anchor) else { return nil }
        return try? JSONDecoder().decode(DisplayAnchor.self, from: data)
    }

    func save(anchor: DisplayAnchor, originInDisplay: CGPoint) {
        if let data = try? JSONEncoder().encode(anchor) {
            defaults.set(data, forKey: Keys.anchor)
        }
        defaults.set(Double(originInDisplay.x), forKey: Keys.originX)
        defaults.set(Double(originInDisplay.y), forKey: Keys.originY)
    }
}
