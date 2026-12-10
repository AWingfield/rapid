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
                Text("Level \(level)")
                    .font(.system(size: 44, weight: .heavy, design: .serif))
                Text(startsStage ? "A new stage: \(stage.name)" : "On the tower")
                    .font(.title3).foregroundStyle(Paper.softInk)
            }
            .opacity(landed ? 1 : 0)
            Spacer()
            PaperButton(title: "Continue") { app.levelUpContinue(result) }
                .accessibilityIdentifier("levelup.continue")
                .opacity(landed ? 1 : 0)
        }
        .foregroundStyle(Paper.ink)
        .padding(24)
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
        .shadow(color: .black.opacity(isNew ? 0.25 : 0.1), radius: isNew ? 10 : 3, y: isNew ? 6 : 2)
        .opacity(isNew ? 1 : 0.9)
    }
}
