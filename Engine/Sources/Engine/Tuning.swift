import Foundation

/// Every number the learning engine uses, in one place.
/// All values are starting points from the build spec and can be tuned.
public struct Tuning: Sendable, Equatable {
    // Scheduler
    public var desiredRetention: Double = 0.90
    public var freshBand: Double = 0.90          // above = fresh
    public var fadingBand: Double = 0.70         // 70 to 90 = fading, below = stale
    public var confusionPenalty: Double = 0.5
    /// Forgetting-curve decay. Fixed at 0.5 (the FSRS-5 curve) for v1:
    /// R = (1 + 19/81 × t/S)^−0.5.
    public var decay: Double = 0.5

    // Tower blocks (mean freshness of a cleared level's cards)
    public var blockFaded: Double = 0.85     // below = faded
    public var blockCracked: Double = 0.70   // below = cracked
    public var blockLoose: Double = 0.55     // below = loose: the tower above falls
    public var crackingSoonCards: Int = 3    // review slots for blocks about to crack
    public var crackingSoonHours: Double = 24
    public var crackedNewShare: Double = 0.20

    // Timer
    public var baseTimerSeconds: Double = 6
    public var timerDecay: Double = 0.98
    public var timerFloorSeconds: Double = 2.5
    public var readingFactorPerWord: Double = 0.15
    public var readingFactorCap: Double = 1.6
    public var reviewRoundFactor: Double = 1.25
    public var weakReviewRoundFactor: Double = 1.6
    public var weakFreshness: Double = 0.50
    public var hotStreakLength: Int = 5
    public var hotStreakFactor: Double = 0.90   // the first step once on a roll
    public var steadyRetryFactor: Double = 1.15
    /// Speed scale: each right answer moves one step up the scale, each step takes this share off
    /// the clock. A wrong answer drops `missDrop` steps, not all the way back. The climb stops at
    /// `speedCapSteps`, so a long run stays hard without becoming impossible.
    public var speedStep: Double = 0.03
    /// The speed scale stops climbing after this many steps (about two thirds of the starting time).
    public var speedCapSteps: Int = 15
    public var missDrop: Int = 6
    /// The next level in a session starts this many steps below where the last one ended.
    public var levelCarryDrop: Int = 4
    /// Never shorter than this, whatever else applies.
    public var absoluteMinSeconds: Double = 1.8
    public var timerScaleRange: ClosedRange<Double> = 1.0...2.0

    // Picking cards
    public var overdueDaysCap: Double = 30
    public var maxLongOverduePerRound: Int = 10
    public var missReturnGap: ClosedRange<Int> = 3...5
    public var firstSightFollowUpGap: ClosedRange<Int> = 2...3
    public var speedRunLevelCards: Int = 20
    public var speedRunRecentCards: Int = 10
    public var speedRunRecentFreshness: ClosedRange<Double> = 0.60...0.90
    public var speedRunMinFreshness: Double = 0.60
    public var reviewRoundSize: Int = 20
    public var warmUpReviewCount: Int = 4
    public var warmUpMaxCards: Int = 18
    /// New words a warm-up meets, so each gets its first sight, a follow-up and a last check.
    public var warmUpNewCards: Int = 6
    /// Situation pack cards and verb forms that join a warm-up on top of its own new words.
    public var warmUpExtraNew: Int = 2
    public var leechMisses: Int = 6
    public var firstRoundNewCards: Int = 8       // round one teaches 6 to 8 words
    public var firstRoundOpening: Int = 4        // glowing new cards back to back at the very start
    public var extraHookDifficultyGap: Double = 2.0

    // New cards
    public var accuracyWindow: Int = 20
    public var gateResumeMargin: Double = 0.05
    public var baseNewShare: Double = 0.50
    public var newSharePerStale: Int = 4         // 1 point less per this many stale items
    public var minNewShare: Double = 0.20
    public var forecastWarning: Int = 150

    // Wrong answers
    public var optionCount: Int = 4
    public var tierCFromLevel: Int = 11
    public var metCardsBeforeMetOnly: Int = 30
    public var lookAlikeDistance: Int = 2
    public var lookAlikePrefix: Int = 3

    public init() {}
    public static let standard = Tuning()
}
