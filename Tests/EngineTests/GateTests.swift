import Testing
@testable import Engine

@Suite struct GateTests {
    @Test func poolSizesAndThresholds() {
        #expect(Pace.chill.learningPool == 5 && Pace.chill.accuracyGate == 0.85)
        #expect(Pace.normal.learningPool == 8 && Pace.normal.accuracyGate == 0.80)
        #expect(Pace.intense.learningPool == 12 && Pace.intense.accuracyGate == 0.70)
        let g = NewCardGate(pace: .normal)
        #expect(g.poolHasRoom(poolCount: 7))
        #expect(!g.poolHasRoom(poolCount: 8))
    }

    func answers(right: Int, of total: Int) -> [Bool] {
        Array(repeating: true, count: right) + Array(repeating: false, count: total - right)
    }

    @Test(arguments: [Pace.chill, .normal, .intense])
    func pausesBelowAndResumesFivePointsAbove(pace: Pace) {
        var g = NewCardGate(pace: pace)
        let threshold = pace.accuracyGate
        let below = Int((threshold * 20).rounded()) - 1
        g.update(recent: answers(right: below, of: 20))
        #expect(g.paused)
        g.update(recent: answers(right: Int((threshold * 20).rounded()), of: 20))  // at the threshold: still paused
        #expect(g.paused)
        g.update(recent: answers(right: Int(((threshold + 0.05) * 20).rounded()), of: 20))
        #expect(!g.paused)
    }

    @Test func onlyTheLast20Count() {
        var g = NewCardGate(pace: .normal)
        g.update(recent: Array(repeating: false, count: 30) + Array(repeating: true, count: 20))
        #expect(!g.paused)
    }

    @Test func newShareNeverUnder20Percent() {
        #expect(NewCardGate.newShare(staleCount: 0) == 0.5)
        #expect(NewCardGate.newShare(staleCount: 3) == 0.5)
        #expect(abs(NewCardGate.newShare(staleCount: 4) - 0.49) < 1e-9)
        #expect(abs(NewCardGate.newShare(staleCount: 40) - 0.40) < 1e-9)
        #expect(NewCardGate.newShare(staleCount: 10_000) == 0.2)
    }
}
