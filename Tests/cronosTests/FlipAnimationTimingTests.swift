import Testing
@testable import cronos

/// Focused tests of the flip animation timing (continuum choreography).
/// `FlipAnimationTiming` is pure data, so the whole schedule is verified
/// without any window, animator, or rendering. The visual motion itself is
/// verified manually in the development demo (`--flip-demo`).
struct FlipAnimationTimingTests {

    // MARK: - Continuum schedule

    /// The flip spans one continuous timeline: the upper flap folds away
    /// over the first 55 % (ease-in), the lower flap starts at 45 % and
    /// runs with ease-out to the end — producing the ~10 % overlap in
    /// which both flaps move simultaneously, so the card never rests
    /// mid-flip.
    @Test func scheduleOverlapIsPositiveAndWithinApprovedWindow() {
        let total = FlipAnimationTiming.totalDuration
        let topStart = 0.0

        #expect(topStart == 0)
        #expect(FlipAnimationTiming.topDuration == total * 0.55)
        #expect(FlipAnimationTiming.bottomStart == total * 0.45)
        #expect(FlipAnimationTiming.topDuration + FlipAnimationTiming.topTailDuration == total)

        // Overlap: both flaps rotate between bottomStart and topEnd.
        let overlap = FlipAnimationTiming.topDuration - FlipAnimationTiming.bottomStart
        #expect(overlap > 0)
        #expect(overlap <= total * 0.15)
    }

    /// Concrete frozen values of the approved final parameters.
    @Test func frozenTimingConstants() {
        #expect(FlipAnimationTiming.totalDuration == 0.32)
        #expect(approx(FlipAnimationTiming.topDuration, 0.176))
        #expect(approx(FlipAnimationTiming.bottomStart, 0.144))
        #expect(approx(FlipAnimationTiming.bottomDuration, 0.176))
        // Both halves travel exactly the same ±90° angle range.
        #expect(approx(FlipAnimationTiming.topDuration, FlipAnimationTiming.bottomDuration))
        #expect(FlipAnimationTiming.topEndAngle == 90)
        #expect(FlipAnimationTiming.bottomEndAngle == 0)
    }

    /// The 35 ms left-to-right stagger of production transitions is
    /// unchanged (asserted against `FlipAnimationLogic.staggerDelay`, which
    /// consumes the constant).
    @Test func staggerConstantIsUnchanged() {
        #expect(FlipAnimationTiming.stagger == 0.035)
        #expect(FlipAnimationLogic.staggerDelay(ordinal: 0) == 0)
        #expect(FlipAnimationLogic.staggerDelay(ordinal: 1) == 0.035)
        #expect(approx(FlipAnimationLogic.staggerDelay(ordinal: 3), 0.105))
    }

    /// The rendering perspective and the resting start state must match
    /// the pre-continuum values, so containment and the settled fallback
    /// face behave as before.
    @Test func perspectiveAndRestingStateAreUnchanged() {
        #expect(FlipAnimationTiming.perspective == 0.7)
        let start = FlipProgress()
        #expect(start.topAngle == 0)
        #expect(start.bottomAngle == -90)
    }

    /// Sub-millisecond tolerance for derived timing values; the tiny float
    /// drift of `total × fraction` products (≈5 ulp) is irrelevant to a
    /// ~320 ms animation but forbids exact `==` assertions.
    private func approx(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) < 1e-9
    }
}
