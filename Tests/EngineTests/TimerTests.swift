import Testing
import Foundation
@testable import Engine

@Suite struct TimerTests {
    @Test func levelTimer() {
        #expect(CardTimer.levelSeconds(1) == 10)
        #expect(abs(CardTimer.levelSeconds(2) - 9.7) < 1e-9)
        #expect(CardTimer.levelSeconds(40) > 3)
        for level in 41...57 { #expect(CardTimer.levelSeconds(level) == 3) }
    }

    @Test func readingFactor() {
        #expect(CardTimer.readingFactor("Hello") == 1)
        #expect(abs(CardTimer.readingFactor("Thank you") - 1.15) < 1e-9)
        #expect(abs(CardTimer.readingFactor("Excuse me (to get attention)") - 1.6) < 1e-9)
        #expect(CardTimer.readingFactor("one two three four five six seven eight nine") == 1.6)
    }

    @Test func roundFactors() {
        #expect(CardTimer.roundFactor(.speedRun, freshness: 0.9) == 1)
        #expect(CardTimer.roundFactor(.review, freshness: 0.9) == 1.5)
        #expect(CardTimer.roundFactor(.review, freshness: 0.4) == 1.875)
        #expect(CardTimer.roundFactor(.warmUp, freshness: 0.9) == nil)
    }

    @Test func reviewRoundUsesHighestClearedLevel() {
        let t = RoundTimer(kind: .review, level: 41)
        #expect(t.seconds(prompt: "Hello", freshness: 0.8) == 4.5)
    }

    @Test func relaxedHasNoTimer() {
        #expect(RoundTimer(kind: .speedRun, level: 1, relaxed: true).seconds(prompt: "Hello", freshness: 1) == nil)
    }

    @Test func timerScaleIsClamped() {
        #expect(RoundTimer(kind: .speedRun, level: 1, timerScale: 3).seconds(prompt: "Hello", freshness: 1) == 20)
        #expect(RoundTimer(kind: .speedRun, level: 1, timerScale: 0.5).seconds(prompt: "Hello", freshness: 1) == 10)
    }

    @Test func steadyRetryAdds15Percent() {
        let s = RoundTimer(kind: .speedRun, level: 1, steady: true).seconds(prompt: "Hello", freshness: 1)!
        #expect(abs(s - 11.5) < 1e-9)
    }

    @Test func fiveInARowSpeedsUpForTheRestOfTheRound() {
        var t = RoundTimer(kind: .speedRun, level: 1)
        for _ in 0..<4 { t.record(correct: true) }
        #expect(t.seconds(prompt: "Hello", freshness: 1) == 10)
        t.record(correct: true)
        #expect(abs(t.seconds(prompt: "Hello", freshness: 1)! - 9) < 1e-9)
        t.record(correct: false)
        #expect(abs(t.seconds(prompt: "Hello", freshness: 1)! - 9) < 1e-9)
    }
}
