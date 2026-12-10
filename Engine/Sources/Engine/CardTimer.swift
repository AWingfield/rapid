import Foundation

public enum CardTimer {
    /// Level timer in seconds: max(2.5, 6 × 0.97^(n − 1)).
    public static func levelSeconds(_ level: Int, tuning: Tuning = .standard) -> Double {
        max(tuning.timerFloorSeconds, tuning.baseTimerSeconds * pow(tuning.timerDecay, Double(max(level, 1) - 1)))
    }

    /// 1 + 0.15 per word after the first in the English prompt, capped at 1.6.
    public static func readingFactor(_ prompt: String, tuning: Tuning = .standard) -> Double {
        let words = prompt.split(whereSeparator: { $0.isWhitespace }).count
        return min(tuning.readingFactorCap, 1 + tuning.readingFactorPerWord * Double(max(words - 1, 0)))
    }

    /// Nil means no limit (warm-up).
    public static func roundFactor(_ kind: RoundKind, freshness: Double, tuning: Tuning = .standard) -> Double? {
        switch kind {
        case .warmUp: return nil
        case .speedRun, .blitz: return 1.0
        case .review: return freshness < tuning.weakFreshness ? tuning.weakReviewRoundFactor : tuning.reviewRoundFactor
        }
    }
}

/// The timer through one round, including the 5-in-a-row speed-up.
public struct RoundTimer: Sendable {
    public let kind: RoundKind
    /// The level whose timer applies. Review rounds pass the highest cleared level.
    public let level: Int
    public let timerScale: Double
    public let relaxed: Bool
    public let steady: Bool
    public private(set) var rightInARow = 0
    public private(set) var hot = false
    let tuning: Tuning

    public init(kind: RoundKind, level: Int, timerScale: Double = 1, relaxed: Bool = false,
                steady: Bool = false, tuning: Tuning = .standard) {
        self.kind = kind; self.level = max(level, 1); self.relaxed = relaxed; self.steady = steady; self.tuning = tuning
        self.timerScale = min(max(timerScale, tuning.timerScaleRange.lowerBound), tuning.timerScaleRange.upperBound)
    }

    /// Seconds for this card, or nil for no limit.
    public func seconds(prompt: String, freshness: Double) -> Double? {
        if relaxed { return nil }
        guard let roundFactor = CardTimer.roundFactor(kind, freshness: freshness, tuning: tuning) else { return nil }
        var s = CardTimer.levelSeconds(level, tuning: tuning)
            * CardTimer.readingFactor(prompt, tuning: tuning) * roundFactor * timerScale
        if steady { s *= tuning.steadyRetryFactor }
        s *= rollFactor
        return max(s, tuning.absoluteMinSeconds)
    }

    public mutating func record(correct: Bool) {
        rightInARow = correct ? rightInARow + 1 : 0
        hot = rightInARow >= tuning.hotStreakLength  // a wrong answer ends the roll
    }

    /// 1 until 5 right in a row, then 0.90, 0.87, 0.84 … down to 0.60. Resets on a miss.
    public var rollFactor: Double {
        guard rightInARow >= tuning.hotStreakLength else { return 1 }
        let extra = Double(rightInARow - tuning.hotStreakLength) * tuning.rollStep
        return max(tuning.rollFloor, tuning.hotStreakFactor - extra)
    }
}
