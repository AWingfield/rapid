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

    @Test func rebobinaTakesTheWobbleBack() {
        var r = SpeedRun()
        for _ in 0..<3 { _ = r.record(correct: false) }
        r.rewindMiss()
        #expect(r.record(correct: false) == .wobble(count: 3))   // the fall waits one more miss
        #expect(!r.fallen)
        #expect(PowerUp.congela.price(uses: 0) == 15 && PowerUp.rebobina.price(uses: 0) == 30)
        #expect(PowerUp.congela.price(uses: 1) == 30 && PowerUp.congela.price(uses: 2) == 60)
        #expect(PowerUp.rebobina.price(uses: 2) == 120)
        #expect(PowerUp.congela.price(uses: 99) == 15 * 32)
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

    @Test func relaxedIsOfferedOnceAfterTwoFallsInARow() throws {
        var p = Profile(createdAt: Date(timeIntervalSince1970: 0))
        p.noteSpeedRun(fell: true)
        #expect(!p.offerRelaxed)
        p.noteSpeedRun(fell: false)
        p.noteSpeedRun(fell: true)
        #expect(!p.offerRelaxed)
        p.noteSpeedRun(fell: true)
        #expect(p.offerRelaxed)
        p.relaxedOfferAnswered = true          // "Not now"
        #expect(!p.offerRelaxed)
        var q = Profile(createdAt: Date(timeIntervalSince1970: 0), fallsInARow: 2)
        q.timerMode = .relaxed
        #expect(q.timerScale == 1.5 && !q.relaxedMode && !q.offerRelaxed)
        q.timerMode = .off
        #expect(q.relaxedMode && q.timerMode == .off)
        q.timerMode = .normal
        #expect(q.timerScale == 1 && !q.relaxedMode)
    }

    @Test func oldProfilesStillLoad() throws {
        let old = #"{"pace":"normal","timerScale":1.3,"relaxedMode":false,"soundOn":true,"hapticsOn":true,"coins":5,"equippedCosmetics":{},"createdAt":0}"#
        let p = try JSONDecoder().decode(Profile.self, from: Data(old.utf8))
        #expect(p.fallsInARow == 0 && !p.relaxedOfferAnswered && p.timerMode == .relaxed)
    }

    @Test func castellNarrowsFromFourteenToOne() {
        #expect(CastellShape.rowCount(level: 1) == 14)
        #expect(CastellShape.rowCount(level: 57) == 1)
        #expect(CastellShape.rowCount(level: 29) == 8)
        for l in 2...57 { #expect(CastellShape.rowCount(level: l) <= CastellShape.rowCount(level: l - 1)) }
    }
}
