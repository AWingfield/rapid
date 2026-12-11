import SwiftUI
import Game

/// El diari: one shared puzzle a day. Today on top, then every earlier day on a paper rack by month.
/// Any day can be played, any time, for the same coins. Nothing counts days in a row.
struct DiariView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(spacing: 16) {
                    if app.openDailyBands.count > 1 { bandPicker }
                    todayCard
                    ForEach(months, id: \.self) { m in
                        MonthRack(month: m, days: app.diariDays.filter { $0.hasPrefix(m) }, today: app.today, band: app.diariBand)
                    }
                    Text("Every day stays on the rack. Play any of them, any time.")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Paper.softInk)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
        }
        .background(Paper.background.ignoresSafeArea())
        .foregroundStyle(Paper.ink)
    }

    /// "2026-12", newest first.
    private var months: [String] {
        var seen: [String] = []
        for d in app.diariDays.reversed() where !seen.contains(String(d.prefix(7))) { seen.append(String(d.prefix(7))) }
        return seen
    }

    private var topBar: some View {
        HStack {
            Button { app.closeDiari() } label: {
                Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("Close"))
            .accessibilityIdentifier("diari.close")
            Spacer()
            Text(verbatim: "El diari")
                .font(.system(.title2, design: .serif).weight(.heavy))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 12)
    }

    private var bandPicker: some View {
        @Bindable var app = app
        return Picker("Words from", selection: $app.diariBand) {
            ForEach(app.openDailyBands) { b in Text(verbatim: b.name).tag(b) }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("diari.band")
    }

    private var todayCard: some View {
        let play = app.daily(app.today, app.diariBand)
        return VStack(spacing: 10) {
            Text(verbatim: "EL DIARI").font(.caption.weight(.heavy)).tracking(4).foregroundStyle(Paper.coral)
            Text(verbatim: Self.longDate(app.today))
                .font(.system(.title, design: .serif).weight(.heavy))
                .multilineTextAlignment(.center)
            Text(verbatim: "\(app.diariBand.size.side) × \(app.diariBand.size.side) · \(app.diariBand.name)")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.softInk)
            if let play, play.isFinished {
                Label("Solved", systemImage: "checkmark.seal.fill")
                    .font(.headline).foregroundStyle(Paper.right)
            } else {
                PaperButton(title: play == nil ? "Play today's puzzle" : "Carry on") {
                    app.openDaily(app.today, band: app.diariBand)
                }
                .accessibilityIdentifier("diari.today")
                if let play {
                    Text("\(play.doneCount) of \(play.words.count) words solved")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Paper.softInk)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .paperCut()
        .accessibilityElement(children: .contain)
    }

    // MARK: Dates

    private static func formatter(_ template: String) -> DateFormatter {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate(template)
        return f
    }
    private static let long = formatter("EEEE d MMMM")
    private static let short = formatter("d MMM")
    private static let monthName = formatter("MMMM yyyy")

    /// "Friday 11 December"
    static func longDate(_ day: String) -> String {
        CrosswordDaily.date(day, Calendar.current).map { long.string(from: $0) } ?? day
    }
    /// "11 Dec"
    static func shortDate(_ day: String) -> String {
        CrosswordDaily.date(day, Calendar.current).map { short.string(from: $0) } ?? day
    }
    /// "December 2026" from "2026-12"
    static func month(_ m: String) -> String {
        CrosswordDaily.date(m + "-01", Calendar.current).map { monthName.string(from: $0) } ?? m
    }
}

/// One month of days, laid out like a calendar page. Solved days carry a stamp.
private struct MonthRack: View {
    @Environment(AppModel.self) private var app
    let month: String
    let days: [String]
    let today: String
    let band: DailyBand

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: DiariView.month(month))
                .font(.system(.headline, design: .serif).weight(.heavy))
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(0..<leadingBlanks, id: \.self) { _ in Color.clear.frame(height: 44) }
                ForEach(days, id: \.self) { d in DaySquare(day: d, isToday: d == today, play: app.daily(d, band)) {
                    app.openDaily(d, band: band)
                } }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCut()
    }

    /// Blank squares before the first day shown, so days sit under the right weekday (Monday first).
    private var leadingBlanks: Int {
        guard let first = days.first, let date = CrosswordDaily.date(first, Calendar.current) else { return 0 }
        let weekday = Calendar.current.component(.weekday, from: date)   // 1 = Sunday
        return (weekday + 5) % 7
    }
}

private struct DaySquare: View {
    let day: String
    let isToday: Bool
    let play: CrosswordPlay?
    let open: () -> Void

    private var number: String { String(Int(day.suffix(2)) ?? 0) }
    private var solved: Bool { play?.isFinished == true }
    private var status: Text {
        if solved { return Text("Solved") }
        if let play { return Text("\(play.doneCount) of \(play.words.count) words solved") }
        return Text("Not started")
    }

    var body: some View {
        Button(action: open) {
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(solved ? Paper.right.opacity(0.14) : Paper.background)
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isToday ? Paper.coral : Paper.ink.opacity(0.18), lineWidth: isToday ? 2.5 : 1)
                Text(verbatim: number)
                    .font(.system(.callout, design: .serif).weight(.bold).monospacedDigit())
                    .foregroundStyle(Paper.ink)
                if solved {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 13)).foregroundStyle(Paper.right)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(2)
                } else if let play, play.doneCount > 0 {
                    Circle().fill(Paper.gold).frame(width: 7, height: 7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(4)
                }
            }
            .frame(height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: DiariView.longDate(day)))
        .accessibilityValue(status)
        .accessibilityIdentifier("diari.day.\(day)")
    }
}
