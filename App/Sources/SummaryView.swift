import SwiftUI
import Engine
import Game

/// The round summary: short full-screen story cards with progress segments.
/// Tap the right side for next, the left for back (on the last card too), the cross to skip to the end.
/// After chained levels it covers the whole session, not just the last round.
struct SummaryView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let result: RoundResult
    @State private var index = 0
    /// Seconds shown of the current card. Holding a finger down pauses it, like stories.
    @State private var elapsed: Double = 0
    /// Held down right now.
    @State private var holding = false
    /// Paused with the button, or by sharing. Stays until play or a tap.
    @State private var userPaused = false
    @State private var pressStart: Date?
    private var paused: Bool { holding || userPaused }

    enum Story: Hashable { case score, fixThese, newWords, punch, goals, almost, end }

    static let secondsPerCard = 2.6

    func seconds(_ story: Story) -> Double? {
        switch story {
        case .end: nil
        case .fixThese: max(Self.secondsPerCard, 1.2 + Double(result.missed.count) * 0.6)
        case .punch: 3.6
        default: Self.secondsPerCard
        }
    }

    private let tick = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    /// Stopped before answering anything: nothing to recap.
    var stoppedEmpty: Bool { result.stoppedEarly && result.answered == 0 && result.newWords.isEmpty }

    var stories: [Story] {
        if stoppedEmpty { return [.end] }
        var s: [Story] = [.score]
        if !result.missed.isEmpty { s.append(.fixThese) }
        if !result.newWords.isEmpty { s.append(.newWords) }
        if result.rewards?.headlinePunch != nil { s.append(.punch) }
        if !(result.rewards?.goalsDone.isEmpty ?? true) { s.append(.goals) }
        if !result.almost.isEmpty || !(result.rewards?.unlocked.isEmpty ?? true) || result.rewards?.dailyBonus != nil { s.append(.almost) }
        s.append(.end)
        return s
    }

    var body: some View {
        let stories = stories
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(stories.count > 1 ? Array(stories.indices) : [], id: \.self) { i in
                    Segment(fill: i < index ? 1 : (i == index ? (seconds(stories[i]).map { min(1, elapsed / $0) } ?? 1) : 0))
                }
            }
            .frame(height: 3)
            .accessibilityHidden(true)
            HStack {
                if index > 0 {
                    Button { go(to: index - 1) } label: {
                        Image(systemName: "chevron.left").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .foregroundStyle(Paper.ink)
                    .accessibilityLabel(Text("Back"))
                    .accessibilityIdentifier("summary.back")
                }
                Spacer()
                if seconds(stories[index]) != nil {
                    Button { userPaused.toggle() } label: {
                        Image(systemName: userPaused ? "play.fill" : "pause.fill").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .foregroundStyle(Paper.ink)
                    .accessibilityLabel(Text(userPaused ? "Play" : "Pause"))
                    .accessibilityIdentifier("summary.pause")
                }
                if stories[index] != .end {
                    Button { go(to: stories.count - 1) } label: {
                        Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .foregroundStyle(Paper.ink)
                    .accessibilityLabel(Text("Skip to the end"))
                    .accessibilityIdentifier("summary.skip")
                }
            }
            .frame(height: 44)

            ZStack {
                // Like stories: the card cuts straight to the next; what's on it animates in.
                card(stories[index])
                    .id(stories[index])
                    .transition(.opacity.animation(.easeOut(duration: 0.12)))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(press)
            .accessibilityAction(named: Text("Next")) { go(to: index + 1) }
        }
        .padding(20)
        .environment(\.shareStarted) { userPaused = true }
        .onReceive(tick) { _ in
            guard !paused, !app.launch.uiTesting, let limit = seconds(stories[index]) else { return }
            elapsed += 0.05
            if elapsed >= limit { go(to: index + 1) }
        }
    }

    /// Tap the left third to go back, anywhere else to go on. Hold to pause.
    /// The last card only goes back: its buttons say where to go on.
    private var press: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                if pressStart == nil { pressStart = Date() }
                holding = true
            }
            .onEnded { value in
                let held = pressStart.map { Date().timeIntervalSince($0) } ?? 0
                pressStart = nil
                holding = false
                guard held < 0.3 else { return }
                guard abs(value.translation.width) < 30, abs(value.translation.height) < 30 else { return }
                if value.location.x < 120 { go(to: index - 1) } else if stories[index] != .end { go(to: index + 1) }
            }
    }

    private func go(to i: Int) {
        let i = min(max(i, 0), stories.count - 1)
        elapsed = 0
        userPaused = false
        guard i != index else { return }
        index = i
    }

    // MARK: Cards

    @ViewBuilder private func card(_ story: Story) -> some View {
        switch story {
        case .score: scoreCard
        case .fixThese: fixTheseCard
        case .newWords: newWordsCard
        case .punch: punchCard
        case .goals: goalsCard
        case .almost: almostCard
        case .end: endCard
        }
    }

    private var scoreCard: some View {
        StoryCard {
            if result.roundsInSession > 1 {
                sessionScore
            } else if result.firstRound {
                Big("Your first words")
                Text("\(result.newWords.count) words in one round.").font(.title3)
            } else if let run = result.speedRun {
                Text(verbatim: run.cleared ? "Carregat!" : "Caigut")
                    .font(.system(size: 56, weight: .heavy, design: .serif))
                    .foregroundStyle(run.cleared ? Paper.right : Paper.wrong)
                Text("\(run.score) / \(run.total)").font(.system(size: 40, weight: .bold).monospacedDigit())
                stats
                ShareButton(subject: .score(title: run.cleared ? "Carregat!" : "Caigut", score: "\(run.score) / \(run.total)",
                                            level: result.level, height: run.score))
                    .padding(.top, 8)
            } else if result.rebuild {
                Big(result.backUp.isEmpty ? "Nearly there" : "Back up")
                if result.backUp.isEmpty {
                    Text("Level \(result.onlyLevel ?? result.level) needs one more round.").font(.title3)
                } else if result.backUp.count == 1 {
                    Text("Level \(result.backUp[0]) is back on the tower.").font(.title3)
                } else {
                    Text("Levels \(result.backUp.first!) to \(result.backUp.last!) are back on the tower.").font(.title3)
                }
            } else {
                Big(result.stoppedEarly ? "Stopped" : "Round done")
                if result.answered > 0 {
                    Text("\(result.right) / \(result.answered)").font(.system(size: 40, weight: .bold).monospacedDigit())
                }
                stats
            }
        }
        .accessibilityIdentifier("summary.score")
    }

    /// Levels chained in one session: what went on the tower, and the score for all of it.
    @ViewBuilder private var sessionScore: some View {
        if !result.clearedRuns.isEmpty {
            Text(verbatim: "Carregat!")
                .font(.system(size: 56, weight: .heavy, design: .serif))
                .foregroundStyle(Paper.right)
            Text(onTower).font(.title3).accessibilityIdentifier("summary.session")
        } else {
            Big(result.stoppedEarly ? "Stopped" : "Round done")
        }
        if result.answered > 0 {
            Text("\(result.right) / \(result.answered)").font(.system(size: 40, weight: .bold).monospacedDigit())
        }
        if let run = result.speedRun, !run.cleared {
            Text("Level \(result.level): \(run.score) / \(run.total)").font(.callout).foregroundStyle(Paper.softInk)
        }
        stats
        if let last = result.clearedRuns.last {
            ShareButton(subject: .score(title: "Carregat!", score: "\(last.score) / \(last.total)",
                                        level: last.level, height: last.score))
                .padding(.top, 8)
        }
    }

    /// "Level 5 is on the tower." or "Levels 5 to 7 are on the tower."
    private var onTower: String {
        let levels = result.clearedRuns.map(\.level)
        guard let first = levels.min(), let last = levels.max() else { return "" }
        if first == last { return String(localized: "Level \(first) is on the tower.") }
        if levels.count == 2 { return String(localized: "Levels \(first) and \(last) are on the tower.") }
        return String(localized: "Levels \(first) to \(last) are on the tower.")
    }

    @ViewBuilder private var stats: some View {
        HStack(spacing: 28) {
            if let coins = result.rewards?.totalCoins, coins > 0 { Stat(value: "+\(coins)", label: "coins") }
            if result.bestRun > 1 { Stat(value: "\(result.bestRun)", label: "in a row") }
            if result.lightning > 0 { Stat(value: "\(result.lightning)", label: "lightning") }
            if result.lightning == 0, let ms = result.fastestMs {
                Stat(value: (Double(ms) / 1000).formatted(.number.precision(.fractionLength(1))) + " s", label: "fastest")
            }
        }
        .padding(.top, 8)
    }

    private var fixTheseCard: some View {
        StoryCard(alignment: .leading) {
            // Short lists sit in the middle; long ones scroll.
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Fix these").font(.title2.weight(.bold))
                    missedList
                }
            }
                .defaultScrollAnchor(.center, for: .alignment)
                .scrollBounceBehavior(.basedOnSize)
        }
        .accessibilityIdentifier("summary.fix")
    }

    private var missedList: some View {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(result.missed) { m in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.english).font(.callout).foregroundStyle(Paper.softInk)
                            HStack(spacing: 10) {
                                Text(m.catalan).font(.title3.weight(.semibold)).foregroundStyle(Paper.right)
                                if let picked = m.picked {
                                    Text(picked).strikethrough().font(.body).foregroundStyle(Paper.wrong)
                                        .accessibilityLabel(Text("not \(picked)"))
                                }
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var newWordsCard: some View {
        StoryCard {
            Text("+\(result.newWords.count)").font(.system(size: 72, weight: .heavy, design: .serif)).foregroundStyle(Paper.coral)
            // As many words as fit the card: smaller text first, then the first few and "and N more".
            ViewThatFits(in: .vertical) {
                FlowWords(words: result.newWords)
                FlowWords(words: result.newWords, small: true)
                ForEach([16, 10, 6], id: \.self) { n in
                    if result.newWords.count > n {
                        VStack(spacing: 10) {
                            FlowWords(words: Array(result.newWords.prefix(n)), small: true)
                            Text("and \(result.newWords.count - n) more").font(.callout.weight(.semibold)).foregroundStyle(Paper.softInk)
                        }
                    }
                }
            }
            .accessibilityIdentifier("summary.newWords")
        }
        .accessibilityIdentifier("summary.new")
    }

    private var punchCard: some View {
        StoryCard {
            if let p = result.rewards?.headlinePunch {
                PunchCardView(track: p.track, punched: p.hole, highlight: p.hole)
                    .modifier(FlyIn(reduceMotion: reduceMotion))
                if let stamp = p.stamp {
                    Text(stamp == .gold ? "Gold seal" : stamp == .colour ? "Colour stamp" : "Ink stamp")
                        .font(.title3.weight(.bold))
                }
                if p.completesCard { Text("Full card!").font(.callout) }
                let more = (result.rewards?.punches.count ?? 1) - 1
                if more > 0 { Text("+\(more) more in Trophies").font(.callout).foregroundStyle(Paper.softInk) }
                ShareButton(subject: .punch(p)).padding(.top, 6)
            }
        }
        .accessibilityIdentifier("summary.punch")
    }

    /// Daily goals this session finished, with the coins they paid.
    private var goalsCard: some View {
        StoryCard {
            let done = result.rewards?.goalsDone ?? []
            let today = app.todaysGoals
            Text(done.count == 1 ? "Goal done" : "Goals done").font(.title2.weight(.bold))
            VStack(alignment: .leading, spacing: 12) {
                ForEach(done, id: \.self) { g in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Paper.right)
                        Text(verbatim: g.title).font(.title3.weight(.semibold))
                    }
                    .modifier(FlyIn(reduceMotion: reduceMotion))
                }
            }
            Text("+\(result.rewards?.goalCoins ?? 0) coins")
                .font(.system(size: 40, weight: .heavy, design: .serif)).foregroundStyle(Paper.coral)
                .padding(.top, 6)
            let all = today.filter(\.done).count
            Text(all == today.count ? "All of today's goals done." : "\(all) of \(today.count) today")
                .font(.callout).foregroundStyle(Paper.softInk)
        }
        .accessibilityIdentifier("summary.goals")
    }

    private var almostCard: some View {
        StoryCard {
            if let got = result.rewards?.unlocked.first ?? result.rewards?.dailyBonus {
                Text("Yours").font(.title2.weight(.bold))
                // Fully unwrapped: the paper peels all the way off.
                KraftParcel(cosmetic: got, peeled: 1).frame(width: 140, height: 140)
                Text(verbatim: got.name).font(.title3.weight(.semibold))
                if result.rewards?.dailyBonus?.id == got.id { Text("Today's gift").font(.callout).foregroundStyle(Paper.softInk) }
                let more = (result.rewards?.unlocked.count ?? 0) + (result.rewards?.dailyBonus == nil ? 0 : 1) - 1
                if more > 0 { Text("+\(more) more").font(.callout).foregroundStyle(Paper.softInk) }
            } else if let a = result.almost.first {
                Text("Almost yours").font(.title2.weight(.bold))
                KraftPeek(item: a).frame(width: 160, height: 160)
                Text(verbatim: a.cosmetic.name).font(.title3.weight(.semibold))
                ProgressView(value: a.progress).tint(Paper.coral).frame(maxWidth: 220)
                Text("\(a.have) / \(a.need)").font(.callout.monospacedDigit()).foregroundStyle(Paper.softInk)
                if result.almost.count > 1 {
                    let b = result.almost[1]
                    HStack(spacing: 10) {
                        KraftPeek(item: b, animated: false).frame(width: 44, height: 44)
                        Text(verbatim: "\(b.cosmetic.name)  \(b.have) / \(b.need)").font(.footnote).foregroundStyle(Paper.softInk)
                    }
                    .padding(.top, 10)
                }
            }
        }
        .accessibilityIdentifier("summary.almost")
    }

    /// A short word of encouragement for the last card.
    private var cheer: (title: LocalizedStringKey, line: LocalizedStringKey) {
        if result.firstRound { return ("Well done", "You know \(result.newWords.count) Catalan words now.") }
        if result.roundsInSession > 1, !result.clearedRuns.isEmpty, result.speedRun?.cleared != false {
            return ("Well done", "\(onTower) Keep going.")
        }
        if let run = result.speedRun {
            return run.cleared ? ("Well done", "Level \(result.level) is on the tower. Keep going.")
                               : ("Good try", "Every round makes your words stronger.")
        }
        if result.rebuild { return ("Well done", "Your tower is getting stronger.") }
        if stoppedEmpty { return ("Stopped", "Come back any time.") }
        if result.stoppedEarly { return ("See you soon", "Every answer counts.") }
        return ("Well done", "Your words are stronger now. Keep going.")
    }

    private var endCard: some View {
        StoryCard {
            Big(cheer.title)
            Text(cheer.line).font(.title3).foregroundStyle(Paper.softInk)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 16)
            VStack(spacing: 12) {
                if result.firstRound {
                    PaperButton(title: "Keep going") { app.summaryDone(result) }
                        .accessibilityIdentifier("summary.done")
                } else if let run = result.speedRun {
                    if run.cleared {
                        if result.level < app.deck.maxLevel && !app.tower.isDown {
                            PaperButton(title: "Next level") { app.play(level: result.level + 1) }
                                .accessibilityIdentifier("summary.next")
                        }
                    } else {
                        if run.fallen && app.profile.offerRelaxed { relaxedOffer }
                        PaperButton(title: "Try again") { app.startSpeedRun(level: result.level, steady: result.steady) }
                            .accessibilityIdentifier("summary.retry")
                        if app.progress(level: result.level).offerSteadyRetry && !result.steady {
                            PaperButton(title: "Try with more time", prominent: false) {
                                app.startSpeedRun(level: result.level, steady: true)
                            }
                            .accessibilityIdentifier("summary.steady")
                        }
                    }
                    if app.dueCount > 0 {
                        PaperButton(title: "Review round", prominent: false) { app.startReview() }
                    }
                    PaperButton(title: "Done", prominent: false) { app.summaryDone(result) }
                        .accessibilityIdentifier("summary.done")
                } else if result.kind == .warmUp && !result.stoppedEarly && !app.tower.isDown {
                    // Warm-up done: keep the session moving towards this level's speed run.
                    PaperButton(title: "Keep going") { app.carry(result); app.play(level: result.level) }
                        .accessibilityIdentifier("summary.keepGoing")
                    PaperButton(title: "Done", prominent: false) { app.summaryDone(result) }
                        .accessibilityIdentifier("summary.done")
                } else {
                    PaperButton(title: "Done") { app.summaryDone(result) }
                        .accessibilityIdentifier("summary.done")
                }
            }
        }
        .accessibilityIdentifier("summary.end")
    }

    /// After two falls in a row: switch the Timer to Relaxed in one tap. Asked once.
    private var relaxedOffer: some View {
        VStack(spacing: 10) {
            Text("Too fast? Relaxed gives you more time on every card.")
                .font(.body.weight(.semibold)).foregroundStyle(Paper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                PaperButton(title: "Use Relaxed") { app.answerRelaxedOffer(yes: true) }
                    .accessibilityIdentifier("summary.relaxed.yes")
                PaperButton(title: "Not now", prominent: false) { app.answerRelaxedOffer(yes: false) }
                    .accessibilityIdentifier("summary.relaxed.no")
            }
            Text("You can change it in Settings.").font(.footnote).foregroundStyle(Paper.softInk)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Paper.card))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("summary.relaxed")
    }
}

// MARK: - Pieces

/// Slides in from the right with a little tilt, then settles.
private struct FlyIn: ViewModifier {
    let reduceMotion: Bool
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .offset(x: shown || reduceMotion ? 0 : 420)
            .rotationEffect(.degrees(shown || reduceMotion ? 0 : 8))
            .opacity(shown || !reduceMotion ? 1 : 0)
            .onAppear {
                withAnimation(reduceMotion ? .easeIn(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.75)) { shown = true }
            }
    }
}

private struct StoryCard<Content: View>: View {
    var alignment: HorizontalAlignment = .center
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: alignment, spacing: 12) { content }
            .foregroundStyle(Paper.ink)
            .multilineTextAlignment(alignment == .center ? .center : .leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment == .center ? .center : .leading)
            .padding(28)
            .paperCut(corner: 22)
            .accessibilityElement(children: .contain)
    }
}

private struct Big: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }
    var body: some View { Text(text).font(.system(size: 40, weight: .heavy, design: .serif)) }
}

private struct Stat: View {
    let value: String
    let label: LocalizedStringKey
    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.title2.weight(.bold).monospacedDigit())
            Text(label).font(.footnote).foregroundStyle(Paper.softInk)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Segment: View {
    let fill: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Paper.ink.opacity(0.15))
                Capsule().fill(Paper.ink.opacity(0.75)).frame(width: geo.size.width * fill)
            }
        }
    }
}

/// Words that wrap onto as many lines as they need.
private struct FlowWords: View {
    let words: [String]
    var small = false
    var body: some View {
        FlowLayout(spacing: small ? 6 : 8) {
            ForEach(Array(words.enumerated()), id: \.offset) { _, w in
                Text(w).font(small ? .callout.weight(.medium) : .title3.weight(.medium))
                    .padding(.horizontal, small ? 9 : 12).padding(.vertical, small ? 4 : 6)
                    .background(Capsule().fill(Paper.background))
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 300
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // Centre each row.
        var rows: [[(Subviews.Element, CGSize)]] = [[]]
        var x: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > bounds.width { rows.append([]); x = 0 }
            rows[rows.count - 1].append((s, size))
            x += size.width + spacing
        }
        var y = bounds.minY
        for row in rows {
            let rowWidth = row.reduce(0) { $0 + $1.1.width } + spacing * CGFloat(max(row.count - 1, 0))
            var x = bounds.minX + (bounds.width - rowWidth) / 2
            let h = row.map(\.1.height).max() ?? 0
            for (s, size) in row {
                s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += h + spacing
        }
    }
}
