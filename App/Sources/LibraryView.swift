import SwiftUI
import Engine
import Game

/// Every word met so far, with how fresh it is.
struct LibraryView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    struct Row: Identifiable {
        let card: Card
        let freshness: Double
        var id: String { card.id }
    }

    var rows: [Row] {
        let now = Date()
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        return app.deck.cards.compactMap { card in
            guard let item = app.items[card.id], item.isMet else { return nil }
            if !q.isEmpty && !card.english.lowercased().contains(q) && !card.catalan.lowercased().contains(q) { return nil }
            return Row(card: card, freshness: app.scheduler.retrievability(item, at: now))
        }
    }

    var body: some View {
        let rows = rows
        let byLevel = Dictionary(grouping: rows, by: \.card.level)
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("^[\(app.metCount) word](inflect: true)").font(.title3.weight(.bold))
                            if let health = app.libraryHealth {
                                Text("\(Int((health * 100).rounded()))% fresh").foregroundStyle(Paper.softInk)
                            }
                        }
                        Spacer()
                        if app.dueCount > 0 {
                            Button("Review \(app.dueCount)") { dismiss(); app.startReview() }
                                .buttonStyle(.borderedProminent)
                                .tint(Paper.coral)
                                .accessibilityIdentifier("library.review")
                        }
                    }
                    .listRowBackground(Paper.card)
                }
                if rows.isEmpty {
                    Text(search.isEmpty ? "Words you meet show up here." : "No words match.")
                        .foregroundStyle(Paper.softInk)
                        .listRowBackground(Color.clear)
                }
                ForEach(byLevel.keys.sorted(), id: \.self) { level in
                    Section("Level \(level)") {
                        ForEach(byLevel[level] ?? []) { row in
                            WordRow(row: row)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.background)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search"))
            .contentMargins(.bottom, 40, for: .scrollContent)
            .navigationTitle("Words")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("library.done")
                }
            }
        }
        .tint(Paper.ink)
    }
}

private struct WordRow: View {
    let row: LibraryView.Row
    @State private var open = false

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(alignment: .leading, spacing: 6) {
                if !row.card.hint.isEmpty {
                    Text("Say it: \(row.card.hint)").font(.callout)
                }
                if let hook = row.card.hook, !hook.isEmpty {
                    Text(hook).font(.callout).foregroundStyle(Paper.softInk)
                }
                // Once a word is known well, its Catalan crossword clue shows here too.
                if row.freshness > CrosswordWords.strongFreshness, let clue = CrosswordWords.catalanClue(row.card) {
                    Text("Clue: \(clue)").font(.callout.italic())
                }
                if let url = Report.mailURL(for: row.card) {
                    Link("Report a mistake", destination: url)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(Paper.coral)
                }
            }
            .padding(.vertical, 4)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.card.catalan).font(.body.weight(.semibold))
                    Text(row.card.english).font(.callout).foregroundStyle(Paper.softInk)
                }
                Spacer()
                FreshnessBar(value: row.freshness)
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text("\(Int((row.freshness * 100).rounded()))% fresh"))
        }
        .listRowBackground(Paper.card)
        .foregroundStyle(Paper.ink)
    }
}

private struct FreshnessBar: View {
    let value: Double
    var colour: Color {
        switch BlockState(value) {
        case .crisp: Paper.right
        case .faded: Paper.gold
        case .cracked, .loose: Paper.wrong
        }
    }
    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Paper.ink.opacity(0.1))
            Capsule().fill(colour).frame(width: 44 * max(0.06, value))
        }
        .frame(width: 44, height: 6)
    }
}

/// "Report a mistake" opens a mail to the address set at build time. Hidden when none is set.
enum Report {
    static var address: String? {
        guard let a = Bundle.main.object(forInfoDictionaryKey: "ReportsEmail") as? String,
              a.contains("@"), !a.hasSuffix(".invalid"), !a.contains("$(") else { return nil }
        return a
    }

    static func mailURL(for card: Card? = nil) -> URL? {
        guard let address else { return nil }
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = address
        let subject = card.map { "Ràpid: \($0.id) \($0.catalan)" } ?? "Ràpid: a mistake"
        let body = card.map { "Card \($0.id)\n\($0.english) = \($0.catalan)\n\nWhat is wrong:\n" } ?? "What is wrong:\n"
        c.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
        return c.url
    }
}
