import Foundation

/// A small, fast, seedable generator (SplitMix64) so every round and test is repeatable.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Injected time source. The app uses `SystemClock`; tests use `FixedClock`.
public protocol EngineClock: Sendable {
    var now: Date { get }
}

public struct SystemClock: EngineClock {
    public init() {}
    public var now: Date { Date() }
}

public struct FixedClock: EngineClock {
    public var now: Date
    public init(_ now: Date) { self.now = now }
}
