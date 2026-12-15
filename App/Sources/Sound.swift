import AVFoundation

/// Small paper-and-wood sounds, synthesised on the phone so there are no audio files to license.
/// Uses the ambient category, so the silent switch mutes them and other audio keeps playing.
///
/// Each cue is built from three ingredients: a wooden knock (damped sines at a wood block's uneven
/// overtones, with a soft click), a mallet note (like a marimba), and filtered noise for paper and claps.
/// No raw white noise: that was the old hiss. Sounds overlap through a small pool of players instead of
/// cutting each other off, and every sound fades out at its end, so nothing clicks.
@MainActor
final class Sound {
    static let shared = Sound()

    enum Cue: Hashable {
        case right(combo: Int), wrong, drop, fall, punch, cleared, cheer
        /// A paper scrap placed.
        case tick
        /// A golden loaf out of the oven.
        case ding
    }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var started = false
    private var cache: [Cue: AVAudioPCMBuffer] = [:]

    private init() {
        for _ in 0..<4 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        engine.mainMixerNode.outputVolume = 0.45
    }

    func play(_ cue: Cue, enabled: Bool) {
        guard enabled else { return }
        if !started {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            do { try engine.start(); players.forEach { $0.play() }; started = true } catch { return }
        }
        var key = cue
        if case .right(let c) = cue { key = .right(combo: max(1, min(c, 5))) }
        guard let buffer = buffer(for: key) else { return }
        let p = players[next]
        next = (next + 1) % players.count
        p.scheduleBuffer(buffer, at: nil, options: [.interrupts])
        if !p.isPlaying { p.play() }
    }

    private func buffer(for cue: Cue) -> AVAudioPCMBuffer? {
        if let b = cache[cue] { return b }
        var s = Synth(sampleRate: format.sampleRate)
        let samples = s.render(cue)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return nil }
        buf.frameLength = AVAudioFrameCount(samples.count)
        let data = buf.floatChannelData![0]
        for i in samples.indices { data[i] = Float(samples[i]) }
        cache[cue] = buf
        return buf
    }
}

/// The recipes. A Python copy of these formulas (to listen to on a computer) sits with the project files.
private struct Synth {
    let sampleRate: Double
    private var b: [Double] = []

    init(sampleRate: Double) { self.sampleRate = sampleRate }

    /// A pentatonic step per combo: C, D, E, G, A, never sour.
    static let scale = [523.25, 587.33, 659.25, 783.99, 880.0]

    mutating func render(_ cue: Sound.Cue) -> [Double] {
        switch cue {
        case .right(let combo):
            let f = Self.scale[max(0, min(combo, 5) - 1)]
            start(0.55); mallet(0, f, 1); mallet(0.075, f * 1.5, 0.8); return finish(0.55)
        case .wrong:
            start(0.45); knock(0, 196, 1, 0.07, click: 0.1); knock(0.11, 155, 0.9, 0.09, click: 0.1); return finish(0.45)
        case .drop:
            // A casteller lands: a wooden knock, a low thump and a soft paper pat.
            start(0.3)
            knock(0, 240, 1, 0.045, seed: 11)
            knock(0, 95, 0.7, 0.06, ratios: [1], decays: [1], click: 0)
            noise(0.004, 0.05, 0.35, lowpass: 0.18, seed: 5, decay: 0.012)
            return finish(0.5)
        case .fall:
            // The tower comes down: a tumble of thuds, then a low landing.
            start(1.1)
            let hits: [(Double, Double)] = [(0, 170), (0.09, 140), (0.2, 185), (0.31, 120), (0.45, 150)]
            for (k, hit) in hits.enumerated() {
                knock(hit.0, hit.1, 1 - Double(k) * 0.12, 0.06, seed: UInt32(20 + k))
                noise(hit.0, 0.06, 0.3, lowpass: 0.12, seed: UInt32(40 + k), decay: 0.02)
            }
            knock(0.5, 70, 0.8, 0.18, ratios: [1, 1.5], decays: [1, 0.5], click: 0)
            return finish(0.6)
        case .punch:
            // A rubber stamp: a low body and a short slap of paper.
            start(0.3)
            knock(0, 110, 1, 0.05, ratios: [1, 2.1], decays: [1, 0.4], click: 0.4, seed: 9)
            noise(0, 0.04, 0.8, lowpass: 0.35, seed: 13, decay: 0.008, band: 0.05)
            return finish(0.6)
        case .cleared:
            start(1.0)
            for (k, f) in [523.25, 659.25, 783.99, 1046.5].enumerated() {
                mallet(Double(k) * 0.09, f, k < 3 ? 1 : 1.2, length: k < 3 ? 0.5 : 0.75)
            }
            return finish(0.55)
        case .cheer:
            // Som-hi: a short three-note fanfare and hand claps.
            start(1.1)
            for (t, f, d) in [(0.0, 392.0, 0.13), (0.15, 392.0, 0.13), (0.3, 523.25, 0.55)] { horn(t, f, 1, d) }
            for (k, t) in [0.32, 0.41, 0.47, 0.55, 0.6, 0.68, 0.74, 0.83, 0.9].enumerated() {
                noise(t, 0.03, 0.5, lowpass: 0.6, seed: UInt32(60 + k), decay: 0.007, band: 0.08)
            }
            return finish(0.5)
        case .tick:
            start(0.06)
            noise(0, 0.03, 1, lowpass: 0.5, seed: 17, decay: 0.004, band: 0.15)
            knock(0, 1400, 0.3, 0.006, ratios: [1], decays: [1], click: 0)
            return finish(0.25)
        case .ding:
            start(1.0)
            for i in b.indices {
                let t = Double(i) / sampleRate
                let bell = sin(2 * .pi * 1318.5 * t) + 0.4 * sin(2 * .pi * 1318.5 * 2.76 * t) * exp(-t / 0.08)
                b[i] = bell * exp(-t / 0.28) * min(1, t / 0.002)
            }
            return finish(0.35)
        }
    }

    // MARK: Ingredients

    private mutating func start(_ seconds: Double) { b = Array(repeating: 0, count: Int(seconds * sampleRate)) }

    /// A wooden knock: damped sines at a wood block's uneven overtones, plus a soft noise click.
    private mutating func knock(_ at: Double, _ f: Double, _ amp: Double, _ decay: Double,
                                ratios: [Double] = [1, 2.76, 5.4], decays: [Double] = [1, 0.45, 0.25],
                                click: Double = 0.25, seed: UInt32 = 7) {
        let st = Int(at * sampleRate)
        var rng = XorShift(seed)
        var y = 0.0
        for i in 0..<Int(decay * 6 * sampleRate) {
            let j = st + i
            if j >= b.count { break }
            let t = Double(i) / sampleRate
            var v = 0.0
            for k in ratios.indices {
                v += sin(2 * .pi * f * ratios[k] * t) * exp(-t / (decay * decays[k])) / Double(k + 1)
            }
            if t < 0.006 {
                y += 0.25 * (rng.next() - y)
                v += y * click * (1 - t / 0.006) * 4
            }
            b[j] += v * amp * min(1, t / 0.0015)
        }
    }

    /// A mallet note, like a marimba: the fundamental, plus a bright overtone that dies fast.
    private mutating func mallet(_ at: Double, _ f: Double, _ amp: Double, length: Double = 0.45) {
        let st = Int(at * sampleRate)
        for i in 0..<Int(length * sampleRate) {
            let j = st + i
            if j >= b.count { break }
            let t = Double(i) / sampleRate
            let v = sin(2 * .pi * f * t) * exp(-t / (length * 0.32))
                + 0.35 * sin(2 * .pi * f * 3.9 * t) * exp(-t / 0.03)
                + 0.12 * sin(2 * .pi * f * 2 * t) * exp(-t / (length * 0.15))
            b[j] += v * amp * min(1, t / 0.002)
        }
    }

    /// Filtered noise: a one-pole lowpass (0...1, lower is duller), optionally with the lows taken out
    /// too (`band`), for paper and claps.
    private mutating func noise(_ at: Double, _ length: Double, _ amp: Double, lowpass: Double, seed: UInt32,
                                decay: Double? = nil, band: Double? = nil) {
        let st = Int(at * sampleRate)
        var rng = XorShift(seed)
        var y = 0.0, z = 0.0
        for i in 0..<Int(length * sampleRate) {
            let j = st + i
            if j >= b.count { break }
            let t = Double(i) / sampleRate
            y += lowpass * (rng.next() - y)
            var v = y
            if let band { z += band * (y - z); v = y - z }
            let e = decay.map { exp(-t / $0) } ?? 1
            b[j] += v * amp * e * min(1, t / 0.001)
        }
    }

    /// A soft horn: a few harmonics, a gentle attack and release.
    private mutating func horn(_ at: Double, _ f: Double, _ amp: Double, _ length: Double) {
        let st = Int(at * sampleRate)
        for i in 0..<Int(length * sampleRate) {
            let j = st + i
            if j >= b.count { break }
            let t = Double(i) / sampleRate
            let env = min(1, t / 0.018) * (t < length * 0.6 ? 1 : max(0, 1 - (t - length * 0.6) / (length * 0.4)))
            var v = 0.0
            for h in 1...5 { v += sin(2 * .pi * f * Double(h) * t) / pow(Double(h), 1.3) }
            b[j] += v * amp * env * 0.5
        }
    }

    /// Scale to a set peak and fade the last 8 ms, so the sound never ends on a click.
    private func finish(_ gain: Double) -> [Double] {
        let peak = max(1e-9, b.map(abs).max() ?? 0)
        let g = gain / peak
        let fade = Int(0.008 * sampleRate)
        return b.enumerated().map { i, x in
            let e = i < b.count - fade ? 1 : Double(b.count - i) / Double(fade)
            return x * g * e
        }
    }
}

/// A small, fast noise source with a fixed seed, so every sound is the same each time.
private struct XorShift {
    var x: UInt32
    init(_ seed: UInt32) { x = seed == 0 ? 1 : seed }
    /// The next value in -1..<1.
    mutating func next() -> Double {
        x ^= x << 13; x ^= x >> 17; x ^= x << 5
        return Double(x) / 2_147_483_648 - 1
    }
}
