import SwiftUI
import Game

/// After a crossword: words solved, words made stronger, coins, any punch, and Share.
struct CrosswordSummaryView: View {
    @Environment(AppModel.self) private var app
    let result: CrosswordResult
    @State private var shown = false
    @State private var counted = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(verbatim: "Fet")
                    .font(.system(size: 64, weight: .heavy, design: .serif))
                    .foregroundStyle(Paper.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("xwdone.title")
                Text(verbatim: result.daily.map { "El diari, \(DiariView.longDate($0))" }
                     ?? "\(result.size.name) \(result.size.side) × \(result.size.side)")
                    .font(.headline).foregroundStyle(Paper.softInk)
                    .accessibilityIdentifier("xwdone.subtitle")

                VStack(alignment: .leading, spacing: 12) {
                    row("checkmark.circle.fill", Paper.right, "\(result.solved) of \(result.total) words solved")
                    if result.stronger > 0 {
                        row("arrow.up.circle.fill", Paper.sky, "^[\(result.stronger) word](inflect: true) made stronger")
                    }
                    if let secs = result.seconds {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Image(systemName: result.pace == .steady ? "stopwatch" : "bolt.fill")
                                .foregroundStyle(result.pace == .steady ? Paper.softInk : Paper.coral)
                            Text(verbatim: CrosswordPace.clock(secs)).font(.headline.monospacedDigit())
                            Text("target \(CrosswordPace.clock(Double(result.target)))")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.softInk)
                            Spacer(minLength: 0)
                            if result.newBest {
                                Text("New best")
                                    .font(.caption.weight(.heavy)).foregroundStyle(.white)
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(Capsule().fill(Paper.right))
                                    .accessibilityIdentifier("xwdone.best")
                            } else if let best = result.bestBefore {
                                Text("Best \(CrosswordPace.clock(Double(best)))")
                                    .font(.caption.weight(.bold)).foregroundStyle(Paper.softInk)
                            }
                        }
                        .foregroundStyle(Paper.ink)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("xwdone.time")
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Image(systemName: "circle.fill").foregroundStyle(Paper.gold)
                            Text(verbatim: "+\(counted)").font(.headline.monospacedDigit()).contentTransition(.numericText())
                            Text("coins").font(.headline)
                        }
                        .foregroundStyle(Paper.ink)
                        if result.doubled {
                            Text("Doubled for no hints").font(.subheadline.weight(.semibold)).foregroundStyle(Paper.softInk)
                                .padding(.leading, 30)
                        }
                        if result.speedCoins > 0 {
                            Text("\(result.pace.name): +\(result.speedCoins)")
                                .font(.subheadline.weight(.heavy)).foregroundStyle(Paper.coral)
                                .padding(.leading, 30)
                                .accessibilityIdentifier("xwdone.speed")
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("\(result.coins) coins"))
                    if !result.shown.isEmpty {
                        row("arrow.uturn.backward.circle.fill", Paper.coral,
                            "Back in your next warm-up: \(result.shown.joined(separator: ", "))")
                    }
                    if let goals = result.rewards?.goalsDone, !goals.isEmpty {
                        ForEach(goals, id: \.self) { g in
                            row("star.circle.fill", Paper.gold, "Goal done: \(g.title)")
                        }
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .paperCut()
                .opacity(shown ? 1 : 0)
                .offset(y: shown || reduceMotion ? 0 : 20)

                // A crossword's own card first: it's what this puzzle punched.
                if let p = result.rewards.flatMap({ r in r.punches.filter { $0.track == .dailies || $0.track == .crosswords }
                        .max { ($0.track == .dailies ? 1 : 0, $0.hole) < ($1.track == .dailies ? 1 : 0, $1.hole) } ?? r.headlinePunch }) {
                    PunchCardView(track: p.track, punched: p.hole, highlight: p.hole)
                }

                ShareButton(subject: .crossword(size: result.size, cells: Array(result.puzzle.solution.keys),
                                                words: result.solved, hints: result.hintsUsed, day: result.daily))

                VStack(spacing: 10) {
                    PaperButton(title: "Done") { app.crosswordSummaryDone(toTower: false, daily: result.daily != nil) }
                        .accessibilityIdentifier("xwdone.done")
                    PaperButton(title: "Back to the tower", prominent: false) { app.crosswordSummaryDone(toTower: true) }
                        .accessibilityIdentifier("xwdone.tower")
                }
                .padding(.top, 6)
            }
            .padding(24)
        }
        .background(Paper.background.ignoresSafeArea())
        .onAppear {
            if reduceMotion {
                shown = true
                counted = result.coins
            } else {
                withAnimation(.spring(duration: 0.5).delay(0.2)) { shown = true }
                countUp()
            }
        }
    }

    /// The coins tick up, a few steps a second, so the reward lands.
    private func countUp() {
        let total = result.coins
        guard total > 0 else { return }
        let steps = min(total, 24)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            for i in 1...steps {
                withAnimation(.snappy(duration: 0.08)) { counted = total * i / steps }
                try? await Task.sleep(for: .milliseconds(45))
            }
        }
    }

    private func row(_ icon: String, _ colour: Color, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon).foregroundStyle(colour)
            Text(text).font(.headline).foregroundStyle(Paper.ink)
        }
        .accessibilityElement(children: .combine)
    }
}
