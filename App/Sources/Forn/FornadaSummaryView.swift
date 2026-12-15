import SwiftUI
import Game

/// After a shift: the stars, the loaves served, customers, coins, any punch, and Share.
struct FornadaSummaryView: View {
    @Environment(AppModel.self) private var app
    let result: FornadaResult
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(verbatim: "Tancat!")
                    .font(.system(size: 56, weight: .heavy, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("forndone.title")

                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: "star.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(i < result.stars ? Paper.gold : Paper.softInk.opacity(0.2))
                            .scaleEffect(shown || reduceMotion || i >= result.stars ? 1 : 0.3)
                            .animation(.spring(duration: 0.4).delay(0.2 + Double(i) * 0.15), value: shown)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(result.stars) of 3 stars"))

                if !result.loaves.isEmpty {
                    LoafShelf(loaves: Array(result.loaves.suffix(10)).map { Optional($0) }, loafWidth: 30)
                        .padding(.horizontal, 4)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("\(result.golden) golden of \(result.loaves.count)"))
                }

                HStack(spacing: 10) {
                    stat("\(result.served)", "served")
                    stat("\(result.golden)", "golden")
                    stat("\(result.walkedOut)", "walked out")
                }

                VStack(alignment: .leading, spacing: 12) {
                    row("circle.fill", Paper.gold, "+\(result.rewards?.totalCoins ?? result.coins) coins")
                    if result.stronger > 0 {
                        row("arrow.up.circle.fill", Paper.sky, "^[\(result.stronger) word](inflect: true) made stronger")
                    }
                    if result.burnt > 0 {
                        row("flame.fill", Paper.coral, "^[\(result.burnt) loaf](inflect: true) burnt")
                    }
                    if !result.again.isEmpty {
                        row("arrow.uturn.backward.circle.fill", Paper.coral,
                            "Back next time: \(result.again.joined(separator: ", "))")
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

                ShareButton(subject: .fornada(results: Array(result.loaves.suffix(8)), golden: result.loaves.suffix(8).filter { $0 == .golden }.count))

                VStack(spacing: 10) {
                    PaperButton(title: "Another shift") { app.fornadaSummaryDone(again: true) }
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
