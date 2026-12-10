import SwiftUI
import Game

/// Between a warm-up and the speed run. While words are still to meet, it shows how much of the
/// colla is in the plaça. Once everyone is here, the crowd shouts "Som-hi" and the tower is next.
struct GatherView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let result: RoundResult
    @State private var shown = false
    @State private var cheer = 0

    private var crowd: (here: Int, total: Int) { app.gathered(level: result.level) }
    private var ready: Bool { crowd.here >= crowd.total }

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button { app.gatherClose(result) } label: {
                    Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("End session"))
                .accessibilityIdentifier("gather.close")
                Spacer()
                Text("Level \(result.level)").font(.subheadline.weight(.semibold)).foregroundStyle(Paper.softInk)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            Spacer(minLength: 0)
            WarmUpScene(warmth: Double(crowd.here) / Double(max(1, crowd.total)), arrived: crowd.here, misses: 0,
                        shirt: CosmeticSwatch.shirtColour(app.equipped(.shirt)))
                .frame(height: 240)
                .phaseAnimator([0.0, -10, 0], trigger: cheer) { v, y in v.offset(y: reduceMotion ? 0 : y) }
            VStack(spacing: 10) {
                if ready {
                    Text(verbatim: "Som-hi")
                        .font(.system(size: 56, weight: .heavy, design: .serif))
                        .foregroundStyle(Paper.coral)
                        .accessibilityIdentifier("gather.somhi")
                    Text("Everyone's here. Now we build the tower.")
                        .font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                    Text("30 cards. Each right answer adds a casteller. Miss four and the tower falls.")
                        .font(.callout).foregroundStyle(Paper.softInk).multilineTextAlignment(.center)
                } else {
                    Text("\(crowd.here) of \(crowd.total) here")
                        .font(.system(.largeTitle, design: .serif).weight(.heavy))
                        .accessibilityIdentifier("gather.count")
                    Text("Meet \(crowd.total - crowd.here) more, then we build the tower.")
                        .font(.title3).foregroundStyle(Paper.softInk).multilineTextAlignment(.center)
                }
            }
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 12)
            Spacer(minLength: 0)
            Group {
                if ready {
                    PaperButton(title: "Build the tower") { app.gatherContinue(result) }
                        .accessibilityIdentifier("gather.build")
                } else {
                    PaperButton(title: "Keep going") { app.gatherContinue(result) }
                        .accessibilityIdentifier("gather.continue")
                }
            }
            .opacity(shown ? 1 : 0)
        }
        .foregroundStyle(Paper.ink)
        .padding(24)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .sensoryFeedback(trigger: cheer) { (_: Int, _: Int) -> SensoryFeedback? in
            app.profile.hapticsOn ? (ready ? .impact(weight: .heavy, intensity: 1) : .success) : nil
        }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            withAnimation(reduceMotion ? .easeIn(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.7)) { shown = true }
            cheer += 1
            if ready { Sound.shared.play(.cheer, enabled: app.profile.soundOn) }
        }
    }
}
