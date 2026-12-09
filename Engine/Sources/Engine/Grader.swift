import Foundation

/// Everything the grader needs to know about one tap.
public struct Answer: Sendable {
    public var correct: Bool
    public var timedOut: Bool
    public var responseMs: Int
    /// Nil when the card had no timer (warm-up, relaxed mode).
    public var timerMs: Int?
    public var state: MemoryState
    public var isFirstSight: Bool
    /// The same card was missed earlier in this round.
    public var missedEarlierInRound: Bool
    public var freshnessBefore: Double
    public var tier: DistractorTier
    public var roundKind: RoundKind

    public init(correct: Bool, timedOut: Bool = false, responseMs: Int, timerMs: Int?, state: MemoryState,
                isFirstSight: Bool = false, missedEarlierInRound: Bool = false, freshnessBefore: Double = 1,
                tier: DistractorTier = .b, roundKind: RoundKind = .speedRun) {
        self.correct = correct; self.timedOut = timedOut; self.responseMs = responseMs; self.timerMs = timerMs
        self.state = state; self.isFirstSight = isFirstSight; self.missedEarlierInRound = missedEarlierInRound
        self.freshnessBefore = freshnessBefore; self.tier = tier; self.roundKind = roundKind
    }
}

public enum Grader {
    /// The grade for one tap, or nil for a first sight (logged, not graded).
    public static func grade(_ a: Answer, tuning: Tuning = .standard) -> Grade? {
        if a.isFirstSight { return nil }
        guard a.correct, !a.timedOut else { return .again }

        var grade: Grade
        if let timer = a.timerMs, timer > 0 {
            let used = Double(a.responseMs) / Double(timer)
            if used > 2.0 / 3.0 { grade = .hard }
            else if used > 1.0 / 3.0 { grade = .good }
            else { grade = a.state == .review ? .easy : .good }
        } else {
            // No timer: speed can't be judged.
            grade = .good
        }

        if a.missedEarlierInRound { grade = min(grade, .hard) }
        if a.freshnessBefore < tuning.weakFreshness && a.tier == .a { grade = min(grade, .good) }
        if a.roundKind == .blitz { grade = min(grade, .good) }
        return grade
    }
}
