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

    // MARK: - Seconds display (six-slot face)

    @Test func digitsAppendSecondsSlotsInRenderOrder() {
        #expect(FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "34") == ["1", "7", "1", "2", "3", "4"])
        #expect(FlipAnimationLogic.digits(hours: "09", minutes: "05", seconds: "00") == ["0", "9", "0", "5", "0", "0"])
        // The four-digit call stays unchanged (seconds default to off).
        #expect(FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: nil) == ["1", "7", "1", "2"])
    }

    @Test func oneSecondTransitionChangesOnlyTheLastSlot() {
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "34"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "35")
        )
        #expect(changed == [5])
    }

    @Test func secondsRolloverNineToTenChangesBothSecondSlots() {
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "39"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "40")
        )
        #expect(changed == [4, 5])
    }

    @Test func secondsRolloverFiftyNineToZeroChangesBothSecondSlots() {
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "59"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "00")
        )
        #expect(changed == [4, 5])
    }

    @Test func minuteTransitionWithSecondsChangesMinuteAndSecondSlots() {
        // 17:12:59 -> 17:13:00: the minute—ones digit and both seconds
        // cards change (slot 3, 4, 5); minute—tens and hours are static.
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "59"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "13", seconds: "00")
        )
        #expect(changed == [3, 4, 5])
    }

    @Test func hourTransitionWithSecondsChangesEverySlot() {
        // 19:59:59 -> 20:00:00: every digit differs, including the hour tens.
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "19", minutes: "59", seconds: "59"),
            current: FlipAnimationLogic.digits(hours: "20", minutes: "00", seconds: "00")
        )
        #expect(changed == [0, 1, 2, 3, 4, 5])
    }

    @Test func midnightWithSecondsChangesEverySlot() {
        let changed = FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "23", minutes: "59", seconds: "59"),
            current: FlipAnimationLogic.digits(hours: "00", minutes: "00", seconds: "00")
        )
        #expect(changed == [0, 1, 2, 3, 4, 5])
    }

    @Test func mismatchedFourAndSixSlotCountsChangeNothingDefensively() {
        // Toggling seconds at runtime must snap, never animate across the
        // layout change.
        #expect(FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "34")
        ) == [])
        #expect(FlipAnimationLogic.changedIndices(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "34"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "12")
        ) == [])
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

    @Test func staggerCoversAllSixWorstCaseSlots() {
        let delays = (0...5).map { FlipAnimationLogic.staggerDelay(ordinal: $0) }
        #expect(zip(delays, delays.dropFirst()).allSatisfy { $0 < $1 })
        // Left-to-right ordinal over the changed cards only; the last
        // ordinal in a six-digit midnight burst is 5.
        #expect(abs(FlipAnimationLogic.staggerDelay(ordinal: 5) - 0.175) < 1e-6)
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

    @Test func oneSecondTransitionFreezesFromAndTo() {
        // 17:12:34 -> 17:12:35: the seconds-ones card flips 4 -> 5 only.
        let (burst, next) = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "34"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "35"),
            tokenSeed: 9
        )
        #expect(burst.count == 6)
        #expect(burst[0] == nil)
        #expect(burst[1] == nil)
        #expect(burst[2] == nil)
        #expect(burst[3] == nil)
        #expect(burst[4] == nil)
        #expect(burst[5]?.from == "4")
        #expect(burst[5]?.to == "5")
        #expect(burst[5]?.delay == 0)
        #expect(burst[5]?.token == 10)
        #expect(next == 10)
    }

    @Test func secondsRolloverBurstStaggersBothSecondSlots() {
        // 17:12:39 -> 17:12:40: both seconds cards flip, 35 ms apart.
        let (burst, _) = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "39"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "40"),
            tokenSeed: 0
        )
        #expect(burst[4]?.from == "3")
        #expect(burst[4]?.to == "4")
        #expect(abs((burst[4]?.delay ?? -1)) < 1e-9)
        #expect(burst[5]?.from == "9")
        #expect(burst[5]?.to == "0")
        #expect(abs((burst[5]?.delay ?? -1) - 0.035) < 1e-9)
        #expect(burst[0] == nil && burst[1] == nil && burst[2] == nil && burst[3] == nil)
    }

    @Test func minuteTransitionWithSecondsFreezesAllChangedPairs() {
        // 17:12:34 -> 17:13:35: minute ones (slot 3) and both seconds
        // cards change; hours and minute tens are static.
        let (burst, _) = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "34"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "13", seconds: "35"),
            tokenSeed: 2
        )
        let changed = [3, 5]
        let expectedFrom = ["2", "4"]
        let expectedTo = ["3", "5"]
        for (ordinal, slot) in changed.enumerated() {
            let t = burst[slot]
            #expect(t != nil)
            #expect(t?.from == expectedFrom[ordinal])
            #expect(t?.to == expectedTo[ordinal])
            #expect(abs((t?.delay ?? -1) - Double(ordinal) * 0.035) < 1e-9)
        }
        // Unchanged slots stay static.
        #expect(burst[0] == nil)
        #expect(burst[1] == nil)
        #expect(burst[2] == nil)
        #expect(burst[4] == nil)
    }

    @Test func hourTransitionWithSecondsStaggersLeftToRight() {
        // 19:59:59 -> 20:00:00: all six cards change, staggered in render order.
        let (burst, next) = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "19", minutes: "59", seconds: "59"),
            current: FlipAnimationLogic.digits(hours: "20", minutes: "00", seconds: "00"),
            tokenSeed: 0
        )
        let expectedFrom = ["1", "9", "5", "9", "5", "9"]
        let expectedTo = ["2", "0", "0", "0", "0", "0"]
        let expectedDelays = (0...5).map { Double($0) * 0.035 }
        for slot in 0..<6 {
            let t = burst[slot]
            #expect(t != nil)
            #expect(t?.from == expectedFrom[slot])
            #expect(t?.to == expectedTo[slot])
            #expect(abs((t?.delay ?? -1) - expectedDelays[slot]) < 1e-9)
            #expect(t?.token == UInt64(slot + 1))
        }
        #expect(next == 6)
    }

    @Test func midnightWithSecondsBurstFreezesEveryNineToZero() {
        // 23:59:59 -> 00:00:00 wraps each changed digit to 0 (9 -> 0 matching).
        let (burst, next) = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "23", minutes: "59", seconds: "59"),
            current: FlipAnimationLogic.digits(hours: "00", minutes: "00", seconds: "00"),
            tokenSeed: 41
        )
        let expectedFrom = ["2", "3", "5", "9", "5", "9"]
        let expectedDelay = [0, 0.035, 0.070, 0.105, 0.140, 0.175]
        for slot in 0..<6 {
            let t = burst[slot]
            #expect(t != nil)
            #expect(t?.from == expectedFrom[slot])
            #expect(t?.to == "0")
            #expect(t?.token == UInt64(42 + slot))
            #expect(abs((t?.delay ?? -1) - expectedDelay[slot]) < 1e-9)
        }
        #expect(next == 47)
    }

    @Test func consecutiveSecondTransitionsKeepFrozenValues() {
        // 17:12:34 -> 17:12:35 -> 17:12:36: each burst freezes its own
        // from/to pair; the running 5 must not leak a stale "4" into the
        // next transition (the ghost-intermediate class).
        let first = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "34"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "35"),
            tokenSeed: 0
        ).transitions
        #expect(first[5]?.from == "4")
        #expect(first[5]?.to == "5")

        let second = FlipAnimationLogic.transitionsFor(
            previous: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "35"),
            current: FlipAnimationLogic.digits(hours: "17", minutes: "12", seconds: "36"),
            tokenSeed: 1
        ).transitions
        #expect(second[5]?.from == "5")
        #expect(second[5]?.to == "6")
    }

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
        for slot in 0..<4 {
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
