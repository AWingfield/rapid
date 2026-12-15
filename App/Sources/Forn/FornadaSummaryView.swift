import SwiftUI
import Game

/// After a batch: the shelf of 8 loaves, golden count, accents, time, coins, any punch, and Share.
struct FornadaSummaryView: View {
    @Environment(AppModel.self) private var app
    let result: FornadaResult
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var b: FornadaBatch { result.batch }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(verbatim: b.perfect ? "Fornada perfecta" : "Fornada")
                    .font(.system(size: b.perfect ? 44 : 60, weight: .heavy, design: .serif))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("forndone.title")

                LoafShelf(loaves: b.results.map { Optional($0) }, loafWidth: 38)
                    .padding(.horizontal, 4)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(b.cleanCount) golden of \(b.results.count)"))

                HStack(spacing: 10) {
                    stat("\(b.cleanCount)/\(b.results.count)", "golden")
                    stat("\(b.accentsClean)", "accents")
                    stat("\(result.seconds)", "seconds")
                }

                VStack(alignment: .leading, spacing: 12) {
                    row("circle.fill", Paper.gold, "+\(result.rewards?.totalCoins ?? b.coins) coins")
                    if result.stronger > 0 {
                        row("arrow.up.circle.fill", Paper.sky, "^[\(result.stronger) word](inflect: true) made stronger")
                    }
                    if !result.again.isEmpty {
                        row("arrow.uturn.backward.circle.fill", Paper.coral,
                            "Back in your next warm-up: \(result.again.joined(separator: ", "))")
                    }
                    if let goals = result.rewards?.goalsDone, !goals.isEmpty {
                        ForEach(goals, id: \.self) { g in row("star.circle.fill", Paper.gold, "Goal done: \(g.title)") }
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .paperCut()
                .opacity(shown ? 1 : 0)
                .offset(y: shown || reduceMotion ? 0 : 20)

                if let p = result.rewards.flatMap({ r in r.punches.first { $0.track == .jocs } ?? r.headlinePunch }) {
                    PunchCardView(track: p.track, punched: p.hole, highlight: p.hole)
                }

                ShareButton(subject: .fornada(results: b.results, golden: b.cleanCount))

                VStack(spacing: 10) {
                    PaperButton(title: "Una altra") { app.fornadaSummaryDone(again: true) }
                        .accessibilityIdentifier("forndone.again")
                    PaperButton(title: "Done", prominent: false) { app.fornadaSummaryDone(again: false) }
                        .accessibilityIdentifier("forndone.done")
                }
                .padding(.top, 6)
            }
            .padding(24)
        }
        .foregroundStyle(Paper.ink)
        .background(Paper.background.ignoresSafeArea())
        .onAppear {
            if reduceMotion { shown = true } else { withAnimation(.spring(duration: 0.5).delay(0.2)) { shown = true } }
        }
    }

    private func stat(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).font(.title2.weight(.heavy).monospacedDigit())
            Text(label).font(.caption.weight(.semibold)).foregroundStyle(Paper.softInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Paper.card))
        .accessibilityElement(children: .combine)
    }

    private func row(_ icon: String, _ colour: Color, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon).foregroundStyle(colour)
            Text(text).font(.headline)
        }
        .accessibilityElement(children: .combine)
    }
}
