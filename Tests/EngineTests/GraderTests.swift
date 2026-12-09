import Testing
@testable import Engine

@Suite struct GraderTests {
    func grade(_ correct: Bool = true, ms: Int, timer: Int? = 3000, state: MemoryState = .review,
               missed: Bool = false, fresh: Double = 0.95, tier: DistractorTier = .b,
               kind: RoundKind = .speedRun, timedOut: Bool = false, firstSight: Bool = false) -> Grade? {
        Grader.grade(Answer(correct: correct, timedOut: timedOut, responseMs: ms, timerMs: timer, state: state,
                            isFirstSight: firstSight, missedEarlierInRound: missed, freshnessBefore: fresh,
                            tier: tier, roundKind: kind))
    }

    @Test func wrongIsAgain() { #expect(grade(false, ms: 500) == .again) }
    @Test func timeoutIsAgain() { #expect(grade(true, ms: 3000, timedOut: true) == .again) }
    @Test func slowestThirdIsHard() { #expect(grade(ms: 2500) == .hard) }
    @Test func middleThirdIsGood() { #expect(grade(ms: 1500) == .good) }
    @Test func fastestThirdInReviewIsEasy() { #expect(grade(ms: 500, state: .review) == .easy) }
    @Test func fastestThirdNotYetInReviewIsGood() {
        #expect(grade(ms: 500, state: .learning) == .good)
        #expect(grade(ms: 500, state: .new) == .good)
        #expect(grade(ms: 500, state: .relearning) == .good)
    }
    @Test func rightAfterMissInRoundIsHardAtMost() {
        #expect(grade(ms: 500, missed: true) == .hard)
        #expect(grade(ms: 1500, missed: true) == .hard)
    }
    @Test func weakItemAgainstTierAIsGoodAtMost() {
        #expect(grade(ms: 500, fresh: 0.4, tier: .a) == .good)
        #expect(grade(ms: 500, fresh: 0.4, tier: .b) == .easy)
        #expect(grade(ms: 500, fresh: 0.6, tier: .a) == .easy)
    }
    @Test func blitzIsGoodAtMost() { #expect(grade(ms: 500, kind: .blitz) == .good) }
    @Test func firstSightIsNotGraded() {
        #expect(grade(ms: 500, firstSight: true) == nil)
        #expect(grade(false, ms: 500, firstSight: true) == nil)
    }
    @Test func untimedRightIsGood() { #expect(grade(ms: 200, timer: nil) == .good) }
}
