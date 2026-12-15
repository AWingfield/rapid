import Foundation

/// The castell during one speed run. Each right answer drops a casteller;
/// each wrong answer knocks a casteller into the pinya; the fourth brings the tower down.
public struct SpeedRun: Sendable, Equatable {
    public static let allowedWobbles = 3
    public static let clearShare = 0.85

    public let total: Int
    public let steady: Bool
    public private(set) var right = 0
    public private(set) var wobbles = 0
    public private(set) var answered = 0

    public enum Event: Sendable, Equatable {
        /// A casteller lands; `height` counts castellers on the tower.
        case drop(height: Int)
        /// A casteller falls into the pinya; `count` is misses so far (1 to 3).
        case wobble(count: Int)
        /// The fourth miss. The tower falls softly into the pinya: Caigut.
        case fall
    }

    public init(total: Int = 30, steady: Bool = false) { self.total = total; self.steady = steady }

    public var fallen: Bool { wobbles > Self.allowedWobbles }
    public var finished: Bool { fallen || answered >= total }
    public var score: Int { right }
    /// Cleared: reached the end without falling, at 85% or better.
    public var cleared: Bool {
        answered >= total && !fallen && Double(right) / Double(total) >= Self.clearShare - 1e-9
    }
    public var perfect: Bool { cleared && right == total && !steady }

    /// Record one answer. A missed card coming back (`isRetry`) is an extra: getting it right
    /// adds nothing, but missing it again still wobbles, so every wrong tap shows on the tower.
    public mutating func record(correct: Bool, isRetry: Bool = false) -> Event? {
        guard !finished else { return nil }
        if isRetry {
            guard !correct else { return nil }
            wobbles += 1
            return fallen ? .fall : .wobble(count: wobbles)
        }
        answered += 1
        if correct {
            right += 1
            return .drop(height: right)
        }
        wobbles += 1
        return fallen ? .fall : .wobble(count: wobbles)
    }

    /// Rebobina: take the last miss back for the tower. The card still counts as answered
    /// and wrong, so the score and a perfect run are unchanged; only the wobble goes.
    public mutating func rewindMiss() {
        guard wobbles > 0 else { return }
        wobbles -= 1
    }
}

/// Coin power-ups in a speed run. They change the game, never the learning.
public enum PowerUp: String, Sendable, CaseIterable {
    /// Stop the clock on this card.
    case congela
    /// Take the last miss back for the tower.
    case rebobina

    /// The first price in a session.
    public var basePrice: Int { self == .congela ? 15 : 30 }
    /// Each use in a session doubles the price (up to 32x). Back to base once the player is home.
    public func price(uses: Int) -> Int { basePrice << min(max(uses, 0), 5) }
    /// Seconds Rebobina stays on screen after a miss.
    public static let rewindWindow: Double = 2
}

extension LevelProgress {
    /// After 3 falls on a level that isn't cleared, offer a steady retry with more time.
    public static let fallsBeforeSteady = 3

    public var offerSteadyRetry: Bool { !cleared && falls >= Self.fallsBeforeSteady }

    /// Fold a finished speed run into the level's record.
    public mutating func apply(_ run: SpeedRun, at now: Date) {
        attempts += 1
        if run.fallen { falls += 1 }
        bestScore = max(bestScore, run.score)
        if run.cleared {
            if !cleared { clearedAt = now }
            cleared = true
            if run.steady && !perfect { steadyClear = true }
            if run.perfect { perfect = true; steadyClear = false }
        }
    }
}
