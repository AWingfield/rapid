import SwiftUI
import Game

/// The pause between levels: the new block drops onto the tower with a thud.
/// Continue goes straight into the next level; the cross ends the session with the round's summary.
struct LevelUpView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let result: RoundResult
    @State private var landed = false

    private var level: Int { result.level }
    private var stage: TowerStage { TowerStage.allCases.first { $0.levels.contains(level) } ?? .pinya }
    private var startsStage: Bool { stage.levels.lowerBound == level && level > 1 }

    var body: some View {
        VStack(spacing: 28) {
            HStack {
                Button { app.levelUpClose(result) } label: {
                    Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("End session"))
                .accessibilityIdentifier("levelup.close")
                Spacer()
            }
            Spacer()
            tower
                .frame(height: 300)
            VStack(spacing: 8) {
                Text("Level \(level) complete")
                    .font(.system(.largeTitle, design: .serif).weight(.heavy))
                    .multilineTextAlignment(.center)
                Text(startsStage ? "A new stage: \(stage.name)" : "Take a breath")
                    .font(.title3).foregroundStyle(Paper.softInk)
                // Only when a new crossword size opens, not every level.
                if let line = Self.motsLine(level) {
                    Text(verbatim: line)
                        .font(.callout.weight(.semibold)).foregroundStyle(Paper.coral)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("levelup.crossword")
                }
            }
            .opacity(landed ? 1 : 0)
            Spacer()
            PaperButton(title: "Continue") { app.levelUpContinue(result) }
                .accessibilityIdentifier("levelup.continue")
                .opacity(landed ? 1 : 0)
        }
        .foregroundStyle(Paper.ink)
        .padding(24)
        .overlay {
            if landed && !reduceMotion { Confetti().allowsHitTesting(false).ignoresSafeArea() }
        }
        .sensoryFeedback(trigger: landed) { (_: Bool, new: Bool) -> SensoryFeedback? in
            new && app.profile.hapticsOn ? .impact(weight: .heavy, intensity: 1) : nil
        }
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(reduceMotion ? .easeIn(duration: 0.25) : .spring(response: 0.45, dampingFraction: 0.62)) { landed = true }
            Sound.shared.play(.cleared, enabled: app.profile.soundOn)
        }
    }

    /// The four levels below, then the new block falling into place.
    private var tower: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)
            block(level, isNew: true)
                .offset(y: landed || reduceMotion ? 0 : -420)
                .rotationEffect(.degrees(landed || reduceMotion ? 0 : -6))
                .opacity(landed || !reduceMotion ? 1 : 0)
            ForEach((max(1, level - 4)..<level).reversed(), id: \.self) { l in
                block(l, isNew: false)
            }
        }
        // The tower takes the hit as the block lands.
        .keyframeAnimator(initialValue: CGFloat(0), trigger: landed) { view, y in
            view.offset(y: reduceMotion ? 0 : y)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(CGFloat(0), duration: 0.32)
                SpringKeyframe(CGFloat(6), duration: 0.07)
                SpringKeyframe(CGFloat(0), duration: 0.35)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Level \(level) is on the tower"))
    }

    private func block(_ l: Int, isNew: Bool) -> some View {
        let s = TowerStage.allCases.first { $0.levels.contains(l) } ?? .pinya
        return HStack {
            Text("\(l)").font(.headline.monospacedDigit())
            Spacer()
            if isNew { Image(systemName: "sparkles").font(.headline) }
        }
        .foregroundStyle(s.lightBlock ? Paper.ink : .white)
        .padding(.horizontal, 16)
        .frame(height: isNew ? 54 : 40)
        .frame(maxWidth: 240 * s.widthShare + (isNew ? 20 : 0))
        .background(RoundedRectangle(cornerRadius: 10).fill(s.colour))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white, lineWidth: 3))
        .compositingGroup()
        .shadow(color: .black.opacity(isNew ? 0.25 : 0.1), radius: isNew ? 10 : 3, y: isNew ? 6 : 2)
        .opacity(isNew ? 1 : 0.9)
    }
}

/// Paper confetti that bursts up from the bottom and flutters down, once.
struct Confetti: View {
    private struct Bit { let x, vx, vy, spin, size: Double; let colour: Color; let wide: Bool }
    private static let colours = [Paper.coral, Paper.gold, Paper.sky, Color.white, Paper.ink.opacity(0.7)]
    @State private var start = Date()
    private let bits: [Bit] = (0..<90).map { i in
        var g = SystemRandomNumberGenerator()
        return Bit(x: .random(in: 0.05...0.95, using: &g), vx: .random(in: -0.25...0.25, using: &g),
                   vy: .random(in: 0.9...1.5, using: &g), spin: .random(in: 2...9, using: &g),
                   size: .random(in: 6...11, using: &g), colour: Confetti.colours[i % Confetti.colours.count], wide: i % 3 == 0)
    }

    var body: some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSince(start)
            Canvas { ctx, size in
                guard t < 3.5 else { return }
                for b in bits {
                    // Shot up, then gravity, with a little air drag on the sideways drift.
                    let x = (b.x + b.vx * t * 0.6) * size.width
                    let y = size.height * (1.02 - b.vy * t + 0.55 * t * t)
                    var c = ctx
                    c.opacity = t > 2.6 ? max(0, 1 - (t - 2.6) / 0.9) : 1
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(b.spin * t))
                    let w = b.wide ? b.size * 1.6 : b.size * 0.7
                    let h = b.wide ? b.size * 0.5 : b.size
                    // Squash the width with the spin so the paper flips.
                    let flip = abs(cos(b.spin * t * 1.3))
                    c.fill(Path(CGRect(x: -w * flip / 2, y: -h / 2, width: w * flip, height: h)), with: .color(b.colour))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

extension LevelUpView {
    /// What opens in Mots at this level, if anything: a crossword size, El diari, or both.
    static func motsLine(_ level: Int) -> String? {
        if level == Fornada.opensAtLevel { return String(localized: "New: the forn, left of the tower. Spell your words, accents and all.") }
        let size = CrosswordSize.allCases.first { $0.unlockLevel == level }
        let band = DailyBand.allCases.first { $0.opensAtLevel == level }
        switch (size, band) {
        case (.mini?, _): return String(localized: "New: crosswords in Mots, starting with Mini")
        case (let s?, .one?): return String(localized: "New in Mots: \(s.name) \(s.side) × \(s.side) and El diari, a puzzle a day")
        case (let s?, let b?): return String(localized: "New in Mots: \(s.name) \(s.side) × \(s.side), and El diari with words from \(b.name.lowercased())")
        case (let s?, nil): return String(localized: "New in Mots: \(s.name) \(s.side) × \(s.side)")
        case (nil, let b?): return String(localized: "New in El diari: words from \(b.name.lowercased())")
        case (nil, nil): return level == AppModel.expertLevel ? String(localized: "New in Mots: all clues in Catalan") : nil
        }
    }
}
