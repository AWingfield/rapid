import SwiftUI
import Engine
import Game

/// The Verbs book in the library: a card per verb with 18 slots (6 people × present, past, future).
/// A slot shows its form once met and gets a stamp once it's well known. A full card earns a gold stamp.
struct VerbsBookSection: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let search: String

    var body: some View {
        let now = Date()
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        let verbs = VerbBook.verbs(deck: app.deck).filter { v in
            q.isEmpty || v.verb.contains(q) || v.slots.values.contains { $0.catalan.lowercased().contains(q) || $0.english.lowercased().contains(q) }
        }
        let full = verbs.filter { v in v.slots.values.allSatisfy { stamped($0, now: now) } }.count
        Section {
            Text("Fill each verb's 18 slots by getting its forms right. \(full) of \(verbs.count) complete.")
                .font(.callout).foregroundStyle(Paper.softInk)
                .listRowBackground(Color.clear)
        }
        ForEach(verbs, id: \.verb) { v in
            let open = v.slots.values.filter { $0.level <= app.currentLevel }.map(\.id)
            Section {
                VerbCard(verb: v.verb, slots: v.slots, now: now, stamped: { stamped($0, now: now) })
                    .listRowBackground(Paper.card)
            } header: {
                GroupHeader(title: v.verb, subtitle: meaning(v.slots), canPractise: !open.isEmpty) {
                    dismiss()
                    app.practise(open, title: v.verb)
                }
                .accessibilityIdentifier("verbs.\(v.verb)")
            }
        }
    }

    private func stamped(_ card: Card, now: Date) -> Bool {
        guard let item = app.items[card.id], item.isMet else { return false }
        return app.scheduler.retrievability(item, at: now) >= VerbBook.stampFreshness && item.rightCount >= 2
    }

    /// "to speak", from the infinitive's card if the deck has one.
    private func meaning(_ slots: [VerbSlot: Card]) -> String? {
        guard let verb = slots.keys.first?.verb, let inf = app.deck.byCatalan[verb] else { return nil }
        return inf.english
    }
}

private struct VerbCard: View {
    @Environment(AppModel.self) private var app
    let verb: String
    let slots: [VerbSlot: Card]
    let now: Date
    let stamped: (Card) -> Bool

    var body: some View {
        let done = slots.values.filter(stamped).count
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(done) of 18").font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(Paper.softInk)
                Spacer()
                if done == 18 {
                    Label("Complete", systemImage: "seal.fill").font(.caption.weight(.bold)).foregroundStyle(Paper.gold)
                }
            }
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    Text(verbatim: "").gridColumnAlignment(.leading)
                    ForEach(VerbSlot.Tense.allCases, id: \.self) { t in
                        Text(name(t)).font(.caption2.weight(.bold)).textCase(.uppercase).foregroundStyle(Paper.softInk)
                    }
                }
                ForEach(1...6, id: \.self) { p in
                    GridRow {
                        Text(verbatim: VerbSlot.pronouns[p - 1]).font(.caption).foregroundStyle(Paper.softInk)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        ForEach(VerbSlot.Tense.allCases, id: \.self) { t in
                            slot(slots[VerbSlot(verb: verb, tense: t, person: p)])
                        }
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
    }

    private func name(_ t: VerbSlot.Tense) -> String {
        switch t {
        case .present: String(localized: "Now")
        case .past: String(localized: "Past")
        case .future: String(localized: "Future")
        }
    }

    @ViewBuilder private func slot(_ card: Card?) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        if let card, card.level > app.currentLevel {
            Text("L\(card.level)").font(.caption2.monospacedDigit()).foregroundStyle(Paper.softInk.opacity(0.7))
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(shape.strokeBorder(Paper.softInk.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                .accessibilityLabel(Text("Opens at level \(card.level)"))
        } else if let card, app.items[card.id]?.isMet == true {
            let gold = stamped(card)
            Text(card.catalan).font(.caption.weight(.semibold))
                .lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(gold ? Paper.ink : Paper.ink.opacity(0.8))
                .frame(maxWidth: .infinity, minHeight: 30)
                .padding(.horizontal, 2)
                .background(shape.fill(gold ? Paper.gold.opacity(0.35) : Paper.background))
                .overlay(alignment: .topTrailing) {
                    if gold { Image(systemName: "checkmark.seal.fill").font(.system(size: 9)).foregroundStyle(Paper.gold).offset(x: 3, y: -3) }
                }
                .accessibilityLabel(Text("\(card.english): \(card.catalan)\(gold ? ", stamped" : "")"))
        } else {
            Text(verbatim: "?").font(.caption).foregroundStyle(Paper.softInk.opacity(0.6))
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(shape.fill(Paper.background.opacity(0.6)))
                .accessibilityLabel(Text(card.map { "\($0.english), not met yet" } ?? "Empty"))
        }
    }
}
