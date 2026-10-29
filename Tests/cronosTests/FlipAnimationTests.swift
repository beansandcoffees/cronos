import Testing
@testable import cronos

/// Deterministic unit tests of the flip presentation logic: digit-change
/// detection, stagger ordering, and time-jump (snap) handling. The visual
/// flip motion itself is deliberately not covered here — it is verified
/// manually (see the development demo: `swift run cronos --flip-demo`).
struct FlipAnimationLogicTests {

    // MARK: - Digit change detection

    @Test func digitsSplitIntoFourRenderOrderSlots() {
        #expect(FlipAnimationLogic.digits(hours: "14", minutes: "32") == ["1", "4", "3", "2"])
        #expect(FlipAnimationLogic.digits(hours: "09", minutes: "45") == ["0", "9", "4", "5"])
        #expect(FlipAnimationLogic.digits(hours: "00", minutes: "00") == ["0", "0", "0", "0"])
    }

    @Test func oneDigitMinuteTransitionChangesOnlyTheLastSlot() {
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "14", minutes: "32"),
            current: FlipAnimationLogic.digits(hours: "14", minutes: "33")
        )
        #expect(changed == [3])
    }

    @Test func twoDigitMinuteTransitionChangesBothMinuteSlots() {
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "14", minutes: "39"),
            current: FlipAnimationLogic.digits(hours: "14", minutes: "40")
        )
        #expect(changed == [2, 3])
    }

    @Test func fourDigitHourTransitionChangesEverySlot() {
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "19", minutes: "59"),
            current: FlipAnimationLogic.digits(hours: "20", minutes: "00")
        )
        #expect(changed == [0, 1, 2, 3])
    }

    @Test func midnightTransitionChangesChangedSlotsOnly() {
        // 24-hour mode: every digit differs.
        let midnight24 = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "23", minutes: "59"),
            current: FlipAnimationLogic.digits(hours: "00", minutes: "00")
        )
        #expect(midnight24 == [0, 1, 2, 3])

        // 12-hour mode with leading zero: "11:59" → "12:00" has the hour
        // tens digit unchanged ("1" → "1").
        let noon12 = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "11", minutes: "59"),
            current: FlipAnimationLogic.digits(hours: "12", minutes: "00")
        )
        #expect(noon12 == [1, 2, 3])
    }

    @Test func equalTimesAnimateNothing() {
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "10", minutes: "10"),
            current: FlipAnimationLogic.digits(hours: "10", minutes: "10")
        )
        #expect(changed == [])
    }

    @Test func mismatchedSlotCountsChangeNothingDefensively() {
        #expect(FlipAnimationLogic.changedIndices(previous: ["1", "2"], current: ["1", "2", "3", "4"]) == [])
        #expect(FlipAnimationLogic.changedIndices(previous: [], current: []) == [])
    }

    // MARK: - Stagger ordering

    @Test func staggerStartsAtZeroAndIncreasesLeftToRight() {
        let delay = FlipAnimationTiming.stagger
        #expect(FlipAnimationLogic.staggerDelay(ordinal: 0) == 0)
        // Ordinal-based multiple; compared with a rounding tolerance since
        // the delay is a fractional-second constant.
        #expect(abs(FlipAnimationLogic.staggerDelay(ordinal: 1) - 1 * delay) < 1e-12)
        #expect(abs(FlipAnimationLogic.staggerDelay(ordinal: 2) - 2 * delay) < 1e-12)
        #expect(abs(FlipAnimationLogic.staggerDelay(ordinal: 3) - 3 * delay) < 1e-12)
        #expect(abs(FlipAnimationLogic.staggerDelay(ordinal: 3) - 0.105) < 1e-6)
    }

    @Test func staggerIsMonotonicAcrossTheWorstCase() {
        let delays = (0...3).map { FlipAnimationLogic.staggerDelay(ordinal: $0) }
        #expect(zip(delays, delays.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test func negativeOrdinalIsClampedToZeroDelay() {
        #expect(FlipAnimationLogic.staggerDelay(ordinal: -1) == 0)
    }

    // MARK: - Time-jump handling (snap vs. animate)

    @Test func normalMinuteAndHourTransitionsAnimate() {
        #expect(FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: 60.05))
        #expect(FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: 120))
        #expect(FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: 1))
    }

    @Test func largeTimeJumpsSnap() {
        #expect(!FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: 120.05))
        #expect(!FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: 7200))
        #expect(!FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: .infinity))
    }

    @Test func nonFiniteIntervalsAlwaysSnap() {
        #expect(!FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: .nan))
    }

    // MARK: - Transition burst freezing (from/to consistency)

    @Test func singleDigitTransitionFreezesFromAndTo() {
        // 16:27 -> 16:28: the last card flips 7 -> 8 only.
        let (burst, _) = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "16", minutes: "27"),
            current: FlipAnimationLogic.digits(hours: "16", minutes: "28"),
            tokenSeed: 0
        )
        #expect(burst[0] == nil)
        #expect(burst[1] == nil)
        #expect(burst[2] == nil)
        #expect(burst[3] != nil)
        #expect(burst[3]?.from == "7")
        #expect(burst[3]?.to == "8")
        #expect(burst[3]?.delay == 0)
    }

    @Test func consecutiveSingleDigitTransitionFreezesEightToNine() {
        // 16:28 -> 16:29: 8 -> 9; the frozen values must not leak from the
        // previous burst (the user-reported "8 -> partial 0 -> 9" class).
        let (burst, _) = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "16", minutes: "28"),
            current: FlipAnimationLogic.digits(hours: "16", minutes: "29"),
            tokenSeed: 1
        )
        #expect(burst[3]?.from == "8")
        #expect(burst[3]?.to == "9")
        #expect(burst[3] != nil)
    }

    @Test func midnightBurstFreezesEveryNineToZero() {
        // 23:59 -> 00:00 wraps each changed digit to 0 (9 -> 0 matching).
        let (burst, next) = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "23", minutes: "59"),
            current: FlipAnimationLogic.digits(hours: "00", minutes: "00"),
            tokenSeed: 41
        )
        let expectedFrom = ["2", "3", "5", "9"]
        let expectedDelay = [0, 0.035, 0.070, 0.105]
        for slot in 0..<FlipAnimationLogic.cardCount {
            let t = burst[slot]
            #expect(t != nil)
            #expect(t?.from == expectedFrom[slot])
            #expect(t?.to == "0")
            #expect(t?.token == UInt64(42 + slot))
            #expect(abs((t?.delay ?? -1) - expectedDelay[slot]) < 1e-9)
        }
        #expect(next == 45)
    }

    @Test func unchangedBurstProducesNoTransitions() {
        let (burst, nextToken) = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "10", minutes: "10"),
            current: FlipAnimationLogic.digits(hours: "10", minutes: "10"),
            tokenSeed: 7
        )
        #expect(burst == [nil, nil, nil, nil])
        #expect(nextToken == 7)
    }

    // MARK: - FlipProgress rest state

    @Test func flipProgressStartsAtTheMechanicalRestConfiguration() {
        let rest = FlipProgress()
        #expect(rest.topAngle == 0)
        #expect(rest.bottomAngle == -90)
    }
}
