import CoreGraphics
import Foundation

/// Temporary flip-animation tracing switch (development-only diagnostic),
/// enabled by launching the app or the demo with `--flip-trace`.
#if DEBUG
let flipTraceEnabled = CommandLine.arguments.contains("--flip-trace")
#endif

/// Timing constants of the flip animation (continuum choreography).
/// Internal so UX refinements can adjust them without touching any
/// user-facing setting.
///
/// The choreography is one continuous downward-unfolding timeline, not two
/// sequential phases: both flaps pivot at the seam and rotate away from
/// the viewer, and the movements overlap so the card never rests mid-flip
/// (see `FlipDigitFlap` for the full rationale).
enum FlipAnimationTiming {

    /// Total per-card duration of one flip: a single continuous run
    /// (~320 ms), not two sequential 300 ms phases.
    static let totalDuration: Double = 0.32

    /// Upper flap folds away over the first 55 % of the timeline
    /// (ease-in: gravity accelerates it into the seam, no abrupt brake at
    /// 90°).
    static let topEndFraction: Double = 0.55

    /// Lower flap begins unfolding at 45 %, overlapping the upper flap's
    /// final stretch (~10 % of the timeline), and runs with ease-out
    /// (fast start, soft landing).
    static let bottomStartFraction: Double = 0.45

    /// Upper flap duration (`0.32 × 0.55 ≈ 0.176 s`).
    static var topDuration: Double { totalDuration * topEndFraction }

    /// Lower flap start offset from the stagger delay
    /// (`0.32 × 0.45 ≈ 0.144 s`).
    static var bottomStart: Double { totalDuration * bottomStartFraction }

    /// Lower flap duration (from `bottomStart` to `totalDuration`; equal to
    /// `topDuration` here by construction — both travel the same ±90°).
    static var bottomDuration: Double { totalDuration - bottomStart }

    /// Upper flap holds edge-on for this long while the lower flap finishes
    /// (its motion is invisible there, so the hold is only for a well-formed
    /// track that spans the full timeline).
    static var topTailDuration: Double { totalDuration - topDuration }

    /// Upper flap's reached angle at the end of its run: edge-on. Rotating
    /// never goes past +90°, so no mirrored back face is needed and the
    /// projection stays inside the card.
    static let topEndAngle: Double = 90

    /// Lower flap's reached angle at the end of its run: resting face.
    static let bottomEndAngle: Double = 0

    /// Delay between the animation starts of affected digits, progressing
    /// left to right. Only digits that actually change participate; all of
    /// them animate to the same target time.
    static let stagger: Double = 0.035

    /// Perspective depth for `rotation3DEffect` (1.0 = no perspective).
    /// A value below 1 tilts the near edges of the rotating flaps slightly
    /// toward the viewer.
    static let perspective: Double = 0.7
}

/// Presentation state of one flipping card, driven by `KeyframeAnimator`.
/// The two flaps pivot around the horizontal center seam of the card
/// (`rotation3DEffect` + axis X). Angles are signed so both flaps rotate
/// **away from the viewer**: the projected silhouette then shrinks *into*
/// the card instead of being magnified beyond it, which keeps the whole
/// animation contained in the existing card geometry (no out-of-card spill,
/// no perspective distortion of the found digits). Neither flap ever
/// rotates past 90°, which keeps the fold contained, and the two
/// movements overlap so there is no resting moment mid-flip.
struct FlipProgress: Equatable {

    /// Upper-flap rotation. 0° = flat resting face, +90° = folded away
    /// onto the seam (edge-on, invisible).
    var topAngle: CGFloat = 0

    /// Lower-flap rotation. -90° = edge-on (standing beyond the card
    /// plane at the seam), 0° = flat resting face, fully unfolded.
    var bottomAngle: CGFloat = -90
}

/// Per-card flip instruction: which digits appear on the static halves and
/// the flaps, how long the card waits before its flip starts (the stagger
/// delay), and a monotonic token identifying this animation. A card always
/// animates to its newest instruction ("latest wins"): a mid-flight
/// retarget replaces the running flip instead of stacking a second one.
struct FlipTransition: Equatable, Sendable {
    let from: String
    let to: String
    let delay: Double
    let token: UInt64
}

/// Pure logic for the flip presentation: digit change detection, stagger
/// computation, and time-jump handling. Deliberately free of any view or
/// AppKit dependency so it is fully unit-testable (see `FlipAnimationTests`).
///
/// Slot counts are dynamic: the face renders either four digits (hours +
/// minutes) or six digits (with seconds). Everything else — the immutable
/// (from, to) per burst, the left-to-right stagger, and the token-based
/// "latest wins" replacement — is shared by both layouts; no separate
/// four-digit and six-digit logic exists.
enum FlipAnimationLogic {

    /// Valid slot counts: hours/minutes only, or including seconds.
    static let validCounts: Set<Int> = [4, 6]

    /// The presentation snapshot the face may render for `targets`: the
    /// committed presentation when its slot count matches the current
    /// layout, otherwise `targets` itself.
    ///
    /// This is the runtime-seconds-toggle guard. When seconds are enabled
    /// on a mounted face, `FlipClockView.body` is re-evaluated *before*
    /// any `onChange` action can snap `presentedDigits` to the six-slot
    /// layout — rendering the stale four-slot array with `digitPair(base: 4)`
    /// would index out of range (crash report: `Swift runtime failure:
    /// Index out of range` inside `FlipClockView.digitPair`). Falling back
    /// to `targets` makes the count change a pure snap at first render;
    /// the following `onChange` actions then re-commit the same digits.
    static func presentationSnapshot(presented: [String], targets: [String]) -> [String] {
        presented.isEmpty || presented.count != targets.count ? targets : presented
    }

    /// Updates at most this many seconds apart still animate. Anything
    /// larger — the first appearance, wake from sleep, a significant manual
    /// time change — snaps straight to the current time. Time accuracy has
    /// priority over animation, so missed minutes are never replayed.
    /// Normal one-second updates (seconds display) are far below the
    /// threshold and animate normally.
    static let snapThreshold: TimeInterval = 120

    /// The card digits of a flip face, in render order: hour tens, hour
    /// ones, minute tens, minute ones, and — when seconds are displayed —
    /// second tens and second ones. The split is positional (first and last
    /// character of the two-digit components), matching how `FlipClockView`
    /// maps its components onto the cards and keeping leading zeros intact.
    static func digits(hours: String, minutes: String, seconds: String? = nil) -> [String] {
        var out = [String(hours.prefix(1)), String(hours.suffix(1)),
                   String(minutes.prefix(1)), String(minutes.suffix(1))]
        if let seconds {
            out += [String(seconds.prefix(1)), String(seconds.suffix(1))]
        }
        return out
    }

    /// Indices of the digit positions whose value differs between the
    /// previous and the current time, sorted left to right (render order).
    /// Defensive: only equal, valid slot counts animate anything at all.
    static func changedIndices(previous: [String], current: [String]) -> [Int] {
        guard previous.count == current.count,
              validCounts.contains(previous.count) else { return [] }
        return previous.indices.filter { previous[$0] != current[$0] }
    }

    /// Start delay of the digit at `ordinal` (0-based) inside the set of
    /// changed digits, progressing left to right. Unchanged digits never
    /// receive a transition and therefore never animate.
    static func staggerDelay(ordinal: Int) -> Double {
        Double(max(ordinal, 0)) * FlipAnimationTiming.stagger
    }

    /// `true` when the presentation should animate the digit change,
    /// `false` when it must snap to the current time. Normal minute and
    /// hour transitions animate; large jumps (sleep, manual clock edits,
    /// style switches) do not, and the very first update (infinite age)
    /// never animates either.
    static func shouldAnimate(secondsBetweenUpdates: TimeInterval) -> Bool {
        secondsBetweenUpdates.isFinite && secondsBetweenUpdates <= snapThreshold
    }

    /// Builds the complete per-slot transition burst for one presentation
    /// update, atomically and purely: the `from` values are frozen from
    /// `previous`, the `to` values from `current`, and the stagger delays
    /// follow the left-to-right ordinal among the changed digits. Every
    /// transition of one time change is therefore derived from exactly
    /// one (previous, current) pair — value consistency for the entire
    /// card burst cannot leak between two partial updates (unit-tested,
    /// including the user-reported `7→8`, `8→9`, and wrap `9→0` cases).
    /// The output is sized to the current slot count; a count mismatch
    /// (e.g. toggling seconds at runtime) yields an all-`nil` burst, so the
    /// presentation snaps instead of animating across the layout change.
    static func transitionsFor(
        previous: [String],
        current: [String],
        tokenSeed: UInt64
    ) -> (transitions: [FlipTransition?], nextTokenSeed: UInt64) {
        var out: [FlipTransition?] = .init(repeating: nil, count: current.count)
        guard previous.count == current.count,
              validCounts.contains(current.count),
              previous != current else { return (out, tokenSeed) }

        var token = tokenSeed
        for (ordinal, index) in changedIndices(previous: previous, current: current).enumerated() {
            token &+= 1
            out[index] = FlipTransition(
                from: previous[index],
                to: current[index],
                delay: staggerDelay(ordinal: ordinal),
                token: token
            )
        }
        return (out, token)
    }
}
