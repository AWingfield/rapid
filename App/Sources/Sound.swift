import AVFoundation

/// Small paper-and-wood sounds, synthesised on the phone so there are no audio files to license.
/// Uses the ambient category, so the silent switch mutes them and other audio keeps playing.
@MainActor
final class Sound {
    static let shared = Sound()

    enum Cue { case right(combo: Int), wrong, drop, fall, punch, cleared, cheer }

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var started = false
    private var cache: [String: AVAudioPCMBuffer] = [:]

    private init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.6
    }

    func play(_ cue: Cue, enabled: Bool) {
        guard enabled else { return }
        if !started {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            do { try engine.start(); player.play(); started = true } catch { return }
        }
        guard let buffer = buffer(for: cue) else { return }
        player.scheduleBuffer(buffer, at: nil, options: [.interrupts])
    }

    private func key(_ cue: Cue) -> String {
        switch cue {
        case .right(let c): "right\(min(c, 5))"
        case .wrong: "wrong"; case .drop: "drop"; case .fall: "fall"; case .punch: "punch"; case .cleared: "cleared"; case .cheer: "cheer"
        }
    }

    private func buffer(for cue: Cue) -> AVAudioPCMBuffer? {
        let k = key(cue)
        if let b = cache[k] { return b }
        let notes: [(freq: Double, dur: Double)]
        var noise = 0.0
        switch cue {
        case .right(let c):
            // A rising pitch per combo step: C, D, E, G, A (pentatonic, never sour).
            let scale = [523.25, 587.33, 659.25, 783.99, 880.0]
            notes = [(scale[max(0, min(c, 5) - 1)], 0.09), (scale[max(0, min(c, 5) - 1)] * 1.5, 0.12)]
        case .wrong: notes = [(196, 0.16), (174.6, 0.2)]
        case .drop: notes = [(140, 0.07)]; noise = 0.5
        case .fall: notes = [(110, 0.25), (82, 0.35)]; noise = 0.35
        case .punch: notes = [(900, 0.03)]; noise = 0.8
        case .cleared: notes = [(523.25, 0.1), (659.25, 0.1), (783.99, 0.1), (1046.5, 0.3)]
        case .cheer: notes = [(392, 0.12), (392, 0.12), (523.25, 0.35)]; noise = 0.25
        }
        let sr = format.sampleRate
        let frames = AVAudioFrameCount(notes.reduce(0) { $0 + $1.dur } * sr)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
        buf.frameLength = frames
        let data = buf.floatChannelData![0]
        var i = 0
        var seed: UInt32 = 12345
        for n in notes {
            let count = Int(n.dur * sr)
            for j in 0..<count {
                let t = Double(j) / sr
                let env = min(1, t / 0.005) * exp(-t / (n.dur * 0.45))
                var v = sin(2 * .pi * n.freq * t) * 0.6 + sin(4 * .pi * n.freq * t) * 0.15
                if noise > 0 {
                    seed = seed &* 1_103_515_245 &+ 12345
                    v = v * (1 - noise) + (Double(seed >> 16 & 0x7FFF) / 16384 - 1) * noise
                }
                data[i] = Float(v * env * 0.5)
                i += 1
            }
        }
        cache[k] = buf
        return buf
    }
}
