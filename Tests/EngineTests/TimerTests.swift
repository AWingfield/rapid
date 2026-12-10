import Testing
import Foundation
@testable import Engine

@Suite struct TimerTests {
    @Test func levelTimer() {
        #expect(CardTimer.levelSeconds(1) == 6)
        #expect(abs(CardTimer.levelSeconds(2) - 5.82) < 1e-9)
        #expect(CardTimer.levelSeconds(25) > 2.5)
        for level in 31...57 { #expect(CardTimer.levelSeconds(level) == 2.5) }
    }

    @Test func readingFactor() {
        #expect(CardTimer.readingFactor("Hello") == 1)
        #expect(abs(CardTimer.readingFactor("Thank you") - 1.15) < 1e-9)
        #expect(abs(CardTimer.readingFactor("Excuse me (to get attention)") - 1.6) < 1e-9)
        #expect(CardTimer.readingFactor("one two three four five six seven eight nine") == 1.6)
    }

    @Test func roundFactors() {
        #expect(CardTimer.roundFactor(.speedRun, freshness: 0.9) == 1)
        #expect(CardTimer.roundFactor(.review, freshness: 0.9) == 1.25)
        #expect(CardTimer.roundFactor(.review, freshness: 0.4) == 1.6)
        #expect(CardTimer.roundFactor(.warmUp, freshness: 0.9) == nil)
    }

    @Test func reviewRoundUsesHighestClearedLevel() {
        let t = RoundTimer(kind: .review, level: 41)
        #expect(abs(t.seconds(prompt: "Hello", freshness: 0.8)! - 3.125) < 1e-9)
    }

    @Test func relaxedHasNoTimer() {
        #expect(RoundTimer(kind: .speedRun, level: 1, relaxed: true).seconds(prompt: "Hello", freshness: 1) == nil)
    }

    @Test func timerScaleIsClamped() {
        #expect(RoundTimer(kind: .speedRun, level: 1, timerScale: 3).seconds(prompt: "Hello", freshness: 1) == 12)
        #expect(RoundTimer(kind: .speedRun, level: 1, timerScale: 0.5).seconds(prompt: "Hello", freshness: 1) == 6)
    }

    @Test func steadyRetryAdds15Percent() {
        let s = RoundTimer(kind: .speedRun, level: 1, steady: true).seconds(prompt: "Hello", freshness: 1)!
        #expect(abs(s - 6.9) < 1e-9)
    }

    @Test func speedScaleClimbsWithRightAnswersAndAMissDropsFourSteps() {
        var t = RoundTimer(kind: .speedRun, level: 1)
        #expect(t.seconds(prompt: "Hello", freshness: 1) == 6)
        t.record(correct: true)
        #expect(abs(t.seconds(prompt: "Hello", freshness: 1)! - 6 * 0.95) < 1e-9)
        for _ in 0..<9 { t.record(correct: true) }   // 10 steps up
        #expect(abs(t.seconds(prompt: "Hello", freshness: 1)! - 6 * pow(0.95, 10)) < 1e-9)
        t.record(correct: false)                      // back to step 6, not to the start
        #expect(t.speedLevel == 6)
        #expect(abs(t.seconds(prompt: "Hello", freshness: 1)! - 6 * pow(0.95, 6)) < 1e-9)
        for _ in 0..<3 { t.record(correct: false) }
        #expect(t.speedLevel == 0)
    }

    @Test func nextLevelPicksUpTheSpeedFourStepsEasier() {
        var t = RoundTimer(kind: .speedRun, level: 5)
        for _ in 0..<12 { t.record(correct: true) }
        #expect(t.carriedSpeed == 8)
        let next = RoundTimer(kind: .warmUp, level: 6, speedLevel: t.carriedSpeed)
        #expect(next.speedLevel == 8)
        #expect(abs(next.rollFactor - pow(0.95, 8)) < 1e-9)
        #expect(RoundTimer(kind: .speedRun, level: 1).carriedSpeed == 0)
    }

    @Test func neverBelowTheAbsoluteMinimum() {
        var t = RoundTimer(kind: .speedRun, level: 57)
        for _ in 0..<30 { t.record(correct: true) }
        #expect(t.seconds(prompt: "Hi", freshness: 1) == 1.2)
    }
}
