import Foundation

/// Decides when new cards may enter.
public struct NewCardGate: Codable, Sendable, Equatable {
    public var pace: Pace
    public private(set) var paused: Bool

    public init(pace: Pace, paused: Bool = false) { self.pace = pace; self.paused = paused }

    /// Accuracy over the last `window` answers (1 when there are none).
    public static func accuracy(_ recent: [Bool], window: Int = Tuning.standard.accuracyWindow) -> Double {
        let last = recent.suffix(window)
        guard !last.isEmpty else { return 1 }
        return Double(last.filter { $0 }.count) / Double(last.count)
    }

    /// Update from the recent answers. Pauses below the pace's threshold and
    /// resumes only once accuracy is 5 points above it.
    public mutating func update(recent: [Bool], tuning: Tuning = .standard) {
        let acc = Self.accuracy(recent, window: tuning.accuracyWindow)
        let threshold = pace.accuracyGate
        if paused {
            if acc >= threshold + tuning.gateResumeMargin - 1e-9 { paused = false }
        } else if acc < threshold - 1e-9 {
            paused = true
        }
    }

    /// True when the learning pool has room for one more card.
    public func poolHasRoom(poolCount: Int) -> Bool { poolCount < pace.learningPool }

    /// Share of new cards in a round: 50% minus 1 point per 4 stale items, never below 20%.
    public static func newShare(staleCount: Int, tuning: Tuning = .standard) -> Double {
        let drop = Double(staleCount / tuning.newSharePerStale) / 100
        return max(tuning.minNewShare, tuning.baseNewShare - drop)
    }
}
