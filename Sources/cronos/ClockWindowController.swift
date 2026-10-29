import AppKit
import SwiftUI
import Combine

/// Manages the clock window: shows it, switches between the floating and
/// desktop modes, persists its position, and reacts to display connections
/// and disconnections. It also keeps the window size in sync with the
/// appearance settings.
///
/// The position anchor is the **visual center of the time display**: every
/// programmatic layout change derives the window frame from this point, so
/// date-related settings (spacing, visibility, format) and time-format
/// changes never move the time, and font-size changes keep it centered.
/// See `ClockState` for how the anchor is persisted.
@MainActor
final class ClockWindowController: NSObject, NSWindowDelegate {

    let window: ClockWindow

    private let clock: MinuteClock
    private let state: ClockState
    private let settings: AppearanceSettings
    private let hostingController: NSHostingController<ClockView>

    private var settingsObserver: AnyCancellable?

    /// Suppresses position persistence while the controller itself moves or
    /// resizes the window, so programmatic intermediate frames can never
    /// overwrite a valid saved anchor. Explicit saves happen only after the
    /// controller computed a final frame (Center action, user drags).
    private var isProgrammaticFrameChange = false

    /// The screen-space position of the time display's visual center. It is
    /// the authoritative layout anchor for every programmatic frame change.
    private var timeAnchorPoint = CGPoint.zero

    /// Monotonic generation counter for resize scheduling: only the latest
    /// requested resize is actually performed (latest-wins), so rapid slider
    /// movements can neither drop frames nor apply them out of order.
    private var resizeGeneration = 0

    var isLocked: Bool { state.isLocked }

    init(clock: MinuteClock, settings: AppearanceSettings) {
        self.clock = clock
        self.state = ClockState()
        self.settings = settings

        let clockView = ClockView(clock: clock, settings: settings)
        hostingController = NSHostingController(rootView: clockView)

        // The window size is fully controller-driven: no preferred-content
        // auto-resizing, which would otherwise resize from the bottom-left
        // and race the anchor-based placement below.
        let initialSize = Self.measure(with: clockView)

        window = ClockWindow(contentRect: NSRect(origin: .zero, size: initialSize))
        window.contentViewController = hostingController

        super.init()

        window.delegate = self

        applyMode()

        // Mirror the seconds display into the clock's scheduling precision:
        // one authoritative time source whose tick period (minute vs. second
        // boundaries) follows the setting. Runtime toggles are mirrored in
        // `scheduleResize`, which already lands on the main queue after the
        // settings value is assigned.
        clock.secondPrecision = settings.showSeconds

        // Mirror appearance changes into the window frame while keeping the
        // time-display anchor fixed.
        settingsObserver = settings.objectWillChange.sink { [weak self] _ in
            // objectWillChange fires before the value is assigned; a single
            // main-queue hop lands after the assignment, and the measurement
            // below is taken from an isolated layout pass — never from a
            // possibly stale view tree.
            self?.scheduleResize()
        }

        // Clock-style switches go through the same path as every other
        // appearance change, above: `$clockStyle` (like `objectWillChange`)
        // emits during `willSet`, BEFORE the new value is stored, so a
        // synchronous resize here would measure the previous style. The
        // main-queue hop in `scheduleResize` guarantees the measurement
        // sees the assigned value instead.

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    /// Restores the saved anchor (when possible) and shows the window without
    /// activating the application.
    ///
    /// No position is persisted here: a first-launch or fallback placement
    /// would otherwise overwrite a valid anchor for a temporarily
    /// disconnected display.
    func restoreAndShow() {
        migrateLegacyPositionIfNeeded()

        isProgrammaticFrameChange = true
        defer { isProgrammaticFrameChange = false }

        placeWindow()
        window.orderFrontRegardless()
    }

    // MARK: - Menu bar commands

    /// Switches between desktop (locked) and floating (unlocked) mode.
    /// The current frame is preserved, so the clock never jumps when the
    /// mode changes.
    func setLocked(_ locked: Bool) {
        guard locked != state.isLocked else { return }
        savePosition()
        state.isLocked = locked
        applyMode()
    }

    /// Centers the **time display itself** on the display it currently sits
    /// on; works in both modes. The date remains below the time. Moving via
    /// this method persists the new anchor.
    func centerOnCurrentDisplay() {
        centerTimeOn(window.screen ?? DisplayManager.primaryScreen, persist: true)
    }

    // MARK: - Mode application

    /// Applies exactly one of the two interaction modes:
    ///
    /// - Locked: desktop layer, not movable, mouse events pass through.
    /// - Unlocked: floating level, draggable, mouse events enabled.
    ///
    /// Changing the window level does not touch the frame, so switching modes
    /// keeps the clock at the exact same position and size.
    private func applyMode() {
        window.isMovableByWindowBackground = !state.isLocked
        window.ignoresMouseEvents = state.isLocked

        if state.isLocked {
            window.applyDesktopLevel()
        } else {
            window.applyFloatingLevel()
        }
    }

    // MARK: - Measurement and anchor geometry

    /// Synchronously measures a clock view in an isolated `NSHostingView`.
    /// This is deterministic: it always reflects the current settings model
    /// and never depends on whether SwiftUI has already committed an update
    /// to the live view tree.
    private static func measure(with rootView: some View) -> NSSize {
        let measureView = NSHostingView(rootView: rootView)
        measureView.layoutSubtreeIfNeeded()
        return measureView.fittingSize
    }

    /// The full clock layout size (time + optional date + padding), served
    /// from the measurement cache when possible.
    private func measuredContentSize() -> NSSize {
        let key = contentSizeKey
        if let entry = contentSizeCache.first(where: { $0.key == key }) {
            return entry.size
        }
        let size = Self.measure(with: ClockView(clock: clock, settings: settings))
        contentSizeCache.append((key, size))
        if contentSizeCache.count > Self.measurementCacheLimit {
            contentSizeCache.removeFirst(contentSizeCache.count - Self.measurementCacheLimit)
        }
        return size
    }

    /// Everything that affects the measured clock layout size. This key
    /// must include **every size-relevant setting**: a missing field would
    /// let the cache return a stale window size after that setting changes.
    /// Colors (time, date, card, border) and the card theme deliberately
    /// have no size effect and are excluded, so color-only changes hit the
    /// cache and skip the measurements entirely. The seconds toggle is
    /// included — it widens the digital time text and adds two flip cards —
    /// as is the locale, because it changes the localized date text and
    /// AM/PM symbol widths.
    private struct ContentSizeKey: Equatable {
        var style: ClockStyle
        var timeFontSize: Double
        var dateFontSize: Double
        var timeFontFamily: ClockFontFamily
        var timeFontWeight: ClockFontWeight
        var dateFontFamily: ClockFontFamily
        var dateFontWeight: ClockFontWeight
        var letterSpacing: Double
        var dateLetterSpacing: Double
        var flipCardSpacing: Double
        var spacing: Double
        var showDate: Bool
        var dateFormat: DateFormatStyle
        var is24Hour: Bool
        var showSeconds: Bool
        var localeIdentifier: String
    }

    private var contentSizeKey: ContentSizeKey {
        ContentSizeKey(
            style: settings.clockStyle,
            timeFontSize: settings.timeFontSize,
            dateFontSize: settings.dateFontSize,
            timeFontFamily: settings.timeFontFamily,
            timeFontWeight: settings.timeFontWeight,
            dateFontFamily: settings.dateFontFamily,
            dateFontWeight: settings.dateFontWeight,
            letterSpacing: settings.letterSpacing,
            dateLetterSpacing: settings.dateLetterSpacing,
            flipCardSpacing: settings.flipCardSpacing,
            spacing: settings.spacing,
            showDate: settings.showDate,
            dateFormat: settings.dateFormat,
            is24Hour: settings.is24Hour,
            showSeconds: settings.showSeconds,
            localeIdentifier: AppearanceSettings.effectiveLocale().identifier
        )
    }

    /// Measurement caches, keyed by the full layout configuration. Keeping
    /// one entry per configuration (not only the latest) is what makes
    /// alternating Digital/Flip switches measurement-free: a style change
    /// itself is a settings change, so an invalidation-based cache would
    /// miss on every switch. The number of entries is bounded by the
    /// settings combinations the user actually explores, and each entry is
    /// tiny.
    private var contentSizeCache: [(key: ContentSizeKey, size: NSSize)] = []
    private var timeOnlyHeightCache: [(key: ContentSizeKey, height: CGFloat)] = []

    /// Upper bound for both measurement caches. The working-set of settings
    /// combinations a user explores in one session is tiny, so the cap is
    /// effectively never hit in practice; it only guarantees the memory
    /// footprint stays constant when keys are explored programmatically.
    private static let measurementCacheLimit = 64

    /// The time-only layout height (padding included), used to relate the
    /// window frame to the time display's visual center. Served from the
    /// measurement cache when possible.
    private func timeOnlyHeight() -> CGFloat {
        let key = contentSizeKey
        if let entry = timeOnlyHeightCache.first(where: { $0.key == key }) {
            return entry.height
        }
        let height = max(
            Self.measure(
                with: ClockView(clock: clock, settings: settings, dateHiddenForMeasurement: true)
            ).height,
            1
        )
        timeOnlyHeightCache.append((key, height))
        if timeOnlyHeightCache.count > Self.measurementCacheLimit {
            timeOnlyHeightCache.removeFirst(timeOnlyHeightCache.count - Self.measurementCacheLimit)
        }
        return height
    }

    // MARK: - Frame helpers

    /// Applies a frame computed by the controller without persisting it.
    /// `windowDidMove` still fires; the suppression flag makes it a no-op.
    private func setFrameProgrammatically(_ frame: NSRect) {
        isProgrammaticFrameChange = true
        window.setFrame(frame, display: true)
        isProgrammaticFrameChange = false
    }

    /// Computes the window frame that places the window's top-center such
    /// that the time display's visual center sits at `anchor`.
    private func frame(alignedTo anchor: CGPoint, size: NSSize) -> NSRect {
        NSRect(
            x: anchor.x - size.width / 2,
            y: anchor.y + timeOnlyHeight() / 2 - size.height,
            width: size.width,
            height: size.height
        )
    }

    /// The time display's visual center for an existing window frame.
    private func anchorTimeCenter(of frame: NSRect) -> CGPoint {
        CGPoint(x: frame.midX, y: frame.maxY - timeOnlyHeight() / 2)
    }

    // MARK: - Appearance-driven resizing

    private func scheduleResize() {
        resizeGeneration += 1
        let generation = resizeGeneration

        DispatchQueue.main.async { [weak self] in
            guard let self, generation == self.resizeGeneration else { return }
            // The hop lands after the settings assignment, so this mirror
            // sees the new value; changing it re-publishes the current time
            // immediately and reschedules the single tick timer (idle no-op
            // when the value did not change).
            self.clock.secondPrecision = self.settings.showSeconds
            self.resizeToFitContent()
        }
    }

    /// Re-computes the window size from a synchronous measurement and keeps
    /// the time-display anchor fixed:
    ///
    /// - Spacing, Show Date, and date-format changes only push the date
    ///   down/up; the time display never moves.
    /// - Time-format changes expand the window symmetrically around the
    ///   anchor (the time is centered in the layout).
    /// - Font-size, style, weight, and letter-spacing changes keep the time
    ///   display's visual center.
    ///
    /// The anchor is authoritative and is **never re-derived from the
    /// applied frame**: if the frame must be clamped at a display edge, the
    /// clock is pulled to the edge for visibility, but the anchor stays at
    /// the user's intended position. Repeated adjustments therefore cannot
    /// accumulate positioning drift, and programmatic resizes never
    /// overwrite a saved position. The anchor changes only through user
    /// actions (dragging, Center Clock).
    private func resizeToFitContent() {
        let size = measuredContentSize()

        var frame = frame(alignedTo: timeAnchorPoint, size: size)
        if let screen = window.screen ?? DisplayManager.primaryScreen {
            frame = DisplayManager.clamping(frame, to: screen)
        }

        guard abs(window.frame.width - frame.width) > 0.5
                || abs(window.frame.height - frame.height) > 0.5
                || window.frame.origin != frame.origin else { return }

        setFrameProgrammatically(frame)
    }

    // MARK: - Positioning

    /// Restores the clock from the saved anchor point, or performs a silent
    /// first-launch / fallback centering when no valid anchor exists.
    private func placeWindow() {
        if let saved = state.savedPosition(),
           let screen = DisplayManager.screen(matching: saved.anchor) {
            // Measure the size synchronously instead of trusting the
            // persisted content size: the persisted size can predate a
            // clock-style change (it is only refreshed on user drags and
            // Center actions), which would restore a wrong frame until the
            // next settings change. The synchronous measurement is
            // deterministic and always reflects the current style.
            var size = measuredContentSize()
            if size.width <= 1 || size.height <= 1 {
                // Defensive fallback to the persisted size.
                size = saved.contentSize
            }

            timeAnchorPoint = saved.anchorPoint
            var frame = frame(alignedTo: saved.anchorPoint, size: size)
            frame = DisplayManager.clamping(frame, to: screen)
            window.setContentSize(size)
            setFrameProgrammatically(frame)
            return
        }

        // First launch, or the saved display is no longer connected: fall
        // back to the primary display so the clock can never be inaccessible,
        // without overwriting a saved anchor for a disconnected display.
        centerTimeOn(DisplayManager.primaryScreen, persist: false)
    }

    /// Centers the time display: the anchor (time center) sits on the display
    /// center; the date hangs below and cannot change the result.
    private func centerTimeOn(_ screen: NSScreen?, persist: Bool) {
        guard let screen else { return }
        let visible = screen.visibleFrame

        var frame = frame(alignedTo: CGPoint(x: visible.midX, y: visible.midY), size: window.frame.size)
        frame = DisplayManager.clamping(frame, to: screen)

        setFrameProgrammatically(frame)
        timeAnchorPoint = anchorTimeCenter(of: window.frame)
        if persist {
            savePosition()
        }
    }

    /// Persists the current anchor point (time-display center) and window
    /// size for the display the clock currently sits on.
    private func savePosition() {
        guard let screen = DisplayManager.screen(containing: window.frame) else { return }
        state.save(
            anchorPoint: anchorTimeCenter(of: window.frame),
            contentSize: window.frame.size,
            on: DisplayAnchor(
                name: screen.localizedName,
                width: screen.frame.width,
                height: screen.frame.height
            )
        )
    }

    // MARK: - Legacy position migration

    /// Converts a legacy bottom-left window origin into the new time-center
    /// anchor point. The legacy layout was produced by the same SwiftUI face
    /// with identical paddings, so the exact legacy window size can be taken
    /// from the synchronous measurement.
    private func migrateLegacyPositionIfNeeded() {
        guard let legacyOrigin = state.legacyOriginInDisplay() else { return }

        let size = measuredContentSize()
        let timeOffset = timeOnlyHeight() / 2
        let anchorPoint = CGPoint(
            x: legacyOrigin.x + size.width / 2,
            y: legacyOrigin.y + size.height - timeOffset
        )

        if let anchor = state.legacyDisplayAnchor() {
            state.save(anchorPoint: anchorPoint, contentSize: size, on: anchor)
        }
        state.clearLegacyPosition()
    }

    // MARK: - Display changes

    @objc private func screenParametersDidChange() {
        if let screen = DisplayManager.screen(containing: window.frame) {
            // Geometry may have changed (e.g. resolution switch): keep the
            // clock fully visible on its display. The anchor stays at the
            // user's intended position, so no drift accumulates across
            // repeated display changes.
            let frame = DisplayManager.clamping(window.frame, to: screen)
            if frame != window.frame {
                setFrameProgrammatically(frame)
            }

            // If the clock was displaced while its own display was missing,
            // pull it back to its saved anchor on a reconnected display.
            restoreSavedAnchorIfOrphaned()
        } else {
            // The display the clock was on is gone: fall back silently so a
            // valid anchor for the disconnected display survives.
            isProgrammaticFrameChange = true
            defer { isProgrammaticFrameChange = false }
            placeWindow()
        }
    }

    /// Moves the clock back onto its saved display if that display is
    /// connected again but the clock currently sits elsewhere (e.g. it was
    /// pushed onto another display while the saved display was detached).
    /// The frame is aligned to the saved anchor and only clamped for
    /// visibility; the anchor itself is not re-derived from the clamped
    /// frame, so the saved position remains authoritative.
    private func restoreSavedAnchorIfOrphaned() {
        guard let saved = state.savedPosition(),
              let savedScreen = DisplayManager.screen(matching: saved.anchor),
              let currentScreen = DisplayManager.screen(containing: window.frame),
              savedScreen !== currentScreen else { return }

        var frame = frame(alignedTo: saved.anchorPoint, size: window.frame.size)
        frame = DisplayManager.clamping(frame, to: savedScreen)
        setFrameProgrammatically(frame)
    }

    // MARK: - NSWindowDelegate

    func windowDidMove(_ notification: Notification) {
        guard !isProgrammaticFrameChange else { return }
        timeAnchorPoint = anchorTimeCenter(of: window.frame)
        savePosition()
    }
}

/// Shared layout constants of the clock face (must match `ClockView`).
enum ClockLayout {
    /// Inner top/bottom padding between the window edge and the time text.
    static let verticalPadding: CGFloat = 10
}
