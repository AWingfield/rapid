import SwiftUI
import Engine
import Game

/// Placeholder breather screen. The six story cards replace it in milestone 3.
struct ResultView: View {
    @Environment(AppModel.self) private var app
    let result: RoundResult

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                headline
                if !result.missed.isEmpty { fixThese }
                if !result.newWords.isEmpty {
                    VStack(spacing: 6) {
                        Text("+\(result.newWords.count)").font(.system(size: 44, weight: .heavy, design: .serif))
                        Text(result.newWords.joined(separator: " · ")).font(.callout).multilineTextAlignment(.center)
                    }
                    .foregroundStyle(Paper.ink)
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .paperCut()
                }
                buttons
            }
            .padding(20)
        }
    }

    @ViewBuilder private var headline: some View {
        VStack(spacing: 8) {
            if result.firstRound {
                Text("Your first words").font(.system(.largeTitle, design: .serif).weight(.bold))
            } else if let run = result.speedRun {
                Text(verbatim: run.cleared ? "Carregat!" : "Caigut")
                    .font(.system(size: 48, weight: .heavy, design: .serif))
                    .foregroundStyle(run.cleared ? Paper.right : Paper.wrong)
                Text("\(run.score) / \(run.total)").font(.title.weight(.semibold).monospacedDigit())
                if run.cleared { Text("Level \(result.level) is on the tower.").font(.body) }
            } else {
                Text(result.stoppedEarly ? "Stopped" : "Round done").font(.system(.largeTitle, design: .serif).weight(.bold))
                if result.answered > 0 { Text("\(result.right) / \(result.answered)").font(.title2.monospacedDigit()) }
            }
        }
        .foregroundStyle(Paper.ink)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .paperCut()
    }

    private var fixThese: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Fix these").font(.headline)
            ForEach(result.missed) { m in
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.english).font(.callout).foregroundStyle(Paper.softInk)
                    HStack {
                        Text(m.catalan).font(.body.weight(.semibold)).foregroundStyle(Paper.right)
                        if let picked = m.picked {
                            Text(picked).strikethrough().font(.callout).foregroundStyle(Paper.wrong)
                                .accessibilityLabel(Text("You picked \(picked)"))
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(Paper.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .paperCut()
    }

    @ViewBuilder private var buttons: some View {
        VStack(spacing: 12) {
            if result.firstRound {
                PaperButton(title: "Keep going") { app.show(.home) }
            } else if let run = result.speedRun {
                let progress = app.progress(level: result.level)
                if run.cleared {
                    if result.level < app.deck.maxLevel {
                        PaperButton(title: "Next level") { app.play(level: result.level + 1) }
                    }
                } else {
                    PaperButton(title: "Try again") { app.startSpeedRun(level: result.level, steady: result.steady) }
                    if progress.offerSteadyRetry && !result.steady {
                        PaperButton(title: "Try with more time", prominent: false) {
                            app.startSpeedRun(level: result.level, steady: true)
                        }
                    }
                }
                if app.dueCount > 0 { PaperButton(title: "Review round", prominent: false) { app.startReview() } }
                PaperButton(title: "Done", prominent: false) { app.show(.home) }
            } else {
                PaperButton(title: "Done") { app.show(.home) }
            }
        }
    }
}
