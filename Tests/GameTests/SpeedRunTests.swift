import Testing
import Foundation
@testable import Game

@Suite struct SpeedRunTests {
    @Test func rightAnswersDropCastellers() {
        var r = SpeedRun()
        #expect(r.record(correct: true) == .drop(height: 1))
        #expect(r.record(correct: true) == .drop(height: 2))
    }

    @Test func threeMissesAllowedTheFourthFalls() {
        var r = SpeedRun()
        for n in 1...3 { #expect(r.record(correct: false) == .wobble(count: n)) }
        #expect(!r.fallen)
        #expect(r.record(correct: false) == .fall)
        #expect(r.fallen && r.finished && !r.cleared)
        #expect(r.record(correct: true) == nil)  // nothing after a fall
    }

    @Test func threeMissesStillClears() {
        var r = SpeedRun()
        for _ in 0..<3 { _ = r.record(correct: false) }
        for _ in 0..<27 { _ = r.record(correct: true) }
        #expect(r.finished && r.cleared && r.score == 27 && !r.perfect)
    }

    @Test func extrasAddNoScoreButMissesStillWobble() {
        var r = SpeedRun()
        let right = r.record(correct: true, isRetry: true)
        #expect(right == nil)
        #expect(r.score == 0 && r.answered == 0)
        let wrong = r.record(correct: false, isRetry: true)
        #expect(wrong == .wobble(count: 1))
        #expect(r.wobbles == 1 && r.answered == 0)
    }

    @Test func perfectRun() {
        var r = SpeedRun()
        for _ in 0..<30 { _ = r.record(correct: true) }
        #expect(r.perfect)
        var s = SpeedRun(steady: true)
        for _ in 0..<30 { _ = s.record(correct: true) }
        #expect(s.cleared && !s.perfect)
    }

    @Test func levelProgressAndSteadyRetry() {
        let now = Date(timeIntervalSinceReferenceDate: 0)
        var p = LevelProgress(level: 3)
        for _ in 0..<3 {
            var r = SpeedRun()
            for _ in 0..<5 { _ = r.record(correct: false) }
            p.apply(r, at: now)
        }
        #expect(p.falls == 3 && p.attempts == 3 && p.offerSteadyRetry)
        var steady = SpeedRun(steady: true)
        for _ in 0..<30 { _ = steady.record(correct: true) }
        p.apply(steady, at: now)
        #expect(p.cleared && p.steadyClear && !p.perfect && !p.offerSteadyRetry)
        #expect(p.bestScore == 30 && p.clearedAt == now)
    }
}
