import Foundation
import Engine

/// Results per level.
public struct LevelProgress: Codable, Sendable, Hashable {
    public var level: Int
    public var cleared: Bool
    public var bestScore: Int
    public var attempts: Int
    public var falls: Int
    public var perfect: Bool
    /// Cleared with the after-3-falls extra time.
    public var steadyClear: Bool
    public var clearedAt: Date?

    public init(level: Int, cleared: Bool = false, bestScore: Int = 0, attempts: Int = 0, falls: Int = 0,
                perfect: Bool = false, steadyClear: Bool = false, clearedAt: Date? = nil) {
        self.level = level; self.cleared = cleared; self.bestScore = bestScore; self.attempts = attempts
        self.falls = falls; self.perfect = perfect; self.steadyClear = steadyClear; self.clearedAt = clearedAt
    }
}

/// The Timer setting.
public enum TimerMode: String, Codable, Sendable, CaseIterable {
    /// Half as much time again on every card.
    case relaxed
    case normal
    /// No clock at all, speed runs too.
    case off

    public static let relaxedScale = 1.5
}

/// Player settings and wallet. One row.
public struct Profile: Codable, Sendable, Hashable {
    public var pace: Pace
    public var timerScale: Double
    public var relaxedMode: Bool
    public var soundOn: Bool
    public var hapticsOn: Bool
    public var coins: Int
    /// Slot name (for example "shirt", "finish") to cosmetic id.
    public var equippedCosmetics: [String: String]
    public var createdAt: Date
    /// Speed runs that fell one after another, any level. A clear resets it.
    public var fallsInARow: Int
    /// The one-tap Relaxed offer was answered (yes or no), so it never shows again.
    public var relaxedOfferAnswered: Bool

    public init(pace: Pace = .normal, timerScale: Double = 1, relaxedMode: Bool = false, soundOn: Bool = true,
                hapticsOn: Bool = true, coins: Int = 0, equippedCosmetics: [String: String] = [:], createdAt: Date,
                fallsInARow: Int = 0, relaxedOfferAnswered: Bool = false) {
        self.pace = pace; self.timerScale = timerScale; self.relaxedMode = relaxedMode; self.soundOn = soundOn
        self.hapticsOn = hapticsOn; self.coins = coins; self.equippedCosmetics = equippedCosmetics; self.createdAt = createdAt
        self.fallsInARow = fallsInARow; self.relaxedOfferAnswered = relaxedOfferAnswered
    }

    private enum CodingKeys: String, CodingKey {
        case pace, timerScale, relaxedMode, soundOn, hapticsOn, coins, equippedCosmetics, createdAt
        case fallsInARow, relaxedOfferAnswered
    }

    /// Older saves have no fallsInARow or relaxedOfferAnswered.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pace = try c.decode(Pace.self, forKey: .pace)
        timerScale = try c.decode(Double.self, forKey: .timerScale)
        relaxedMode = try c.decode(Bool.self, forKey: .relaxedMode)
        soundOn = try c.decode(Bool.self, forKey: .soundOn)
        hapticsOn = try c.decode(Bool.self, forKey: .hapticsOn)
        coins = try c.decode(Int.self, forKey: .coins)
        equippedCosmetics = try c.decode([String: String].self, forKey: .equippedCosmetics)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        fallsInARow = try c.decodeIfPresent(Int.self, forKey: .fallsInARow) ?? 0
        relaxedOfferAnswered = try c.decodeIfPresent(Bool.self, forKey: .relaxedOfferAnswered) ?? false
    }

    /// Relaxed, Normal or No timer. Any old "More time" above 1x reads as Relaxed.
    public var timerMode: TimerMode {
        get { relaxedMode ? .off : (timerScale > 1.001 ? .relaxed : .normal) }
        set {
            relaxedMode = newValue == .off
            timerScale = newValue == .relaxed ? TimerMode.relaxedScale : 1
        }
    }

    /// Count a finished speed run toward the Relaxed offer.
    public mutating func noteSpeedRun(fell: Bool) {
        fallsInARow = fell ? fallsInARow + 1 : 0
    }

    /// Two falls in a row on Normal, and never asked before.
    public var offerRelaxed: Bool { !relaxedOfferAnswered && timerMode == .normal && fallsInARow >= 2 }
}

/// One punch card track.
public struct Milestone: Codable, Sendable, Hashable {
    public var track: String
    public var count: Int
    public var holesPunched: Int
    public var stampsEarned: Int

    public init(track: String, count: Int = 0, holesPunched: Int = 0, stampsEarned: Int = 0) {
        self.track = track; self.count = count; self.holesPunched = holesPunched; self.stampsEarned = stampsEarned
    }
}

/// An earned cosmetic or trophy.
public struct Unlock: Codable, Sendable, Hashable {
    public var cosmeticId: String
    public var unlockedAt: Date
    public var source: String

    public init(cosmeticId: String, unlockedAt: Date, source: String) {
        self.cosmeticId = cosmeticId; self.unlockedAt = unlockedAt; self.source = source
    }
}

/// One of the three goals for a local day.
public struct DailyGoal: Codable, Sendable, Hashable {
    /// Local day as yyyy-MM-dd.
    public var date: String
    public var goalId: String
    public var target: Int
    public var progress: Int
    public var claimed: Bool

    public init(date: String, goalId: String, target: Int, progress: Int = 0, claimed: Bool = false) {
        self.date = date; self.goalId = goalId; self.target = target; self.progress = progress; self.claimed = claimed
    }
}
