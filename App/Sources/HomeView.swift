import SwiftUI
import Engine
import Game

/// The plaça at dusk: one tall tower of 57 blocks, from the pinya up to the pom de dalt,
/// standing in front of the rooftops. Coins and words up top, today's goals by the Play button.
/// Opens at the player's current level.
struct HomeView: View {
    @Environment(AppModel.self) private var app
    /// How far up the tower the scroll is, for the scenery behind and in front of it.
    @State private var climb = Climb(progress: 0, range: 1)
    /// Where the tower page sits across the screen, for the parallax.
    @State private var pageX: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var stageHere: TowerStage { Climb.stage(at: climb.progress, max: app.deck.maxLevel) }

    var body: some View {
        @Bindable var app = app
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            // 0 on the tower, +1 on the forn (left), -1 on the kiosk (right), in between while swiping.
            let page = max(-1, min(1, pageX / w))
            ZStack {
                ClimbBackdrop(climb: climb, maxLevel: app.deck.maxLevel, currentLevel: app.currentLevel, scene: app.equipped(.placa))
                    .padding(.horizontal, -w * 0.3)
                    .offset(x: reduceMotion ? 0 : page * w * 0.25)
                KioskBackdrop()
                    .opacity(max(0, -page))
                KioskBackdrop()
                    .opacity(max(0, page))
                VStack(spacing: 0) {
                    header
                    counts
                    PlaceSwitch(side: $app.homeSide)
                    // A paging scroll view rather than a page TabView: its offset is reliable,
                    // so the scenery can follow the finger without a layout loop.
                    ScrollViewReader { pager in
                    ScrollView(.horizontal) {
                        HStack(spacing: 0) {
                            FornView().containerRelativeFrame(.horizontal).id(HomeSide.forn)
                            torre.containerRelativeFrame(.horizontal).id(HomeSide.torre)
                            KioskView().containerRelativeFrame(.horizontal).id(HomeSide.mots)
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollIndicators(.hidden)
                    .scrollPosition(id: Binding(get: { Optional(app.homeSide) },
                                                set: { if let s = $0, s != app.homeSide { app.homeSide = s } }))
                    .onScrollGeometryChange(for: CGFloat.self) { g in
                        // 0 at the forn, 1 at the tower, 2 at the kiosk.
                        g.containerSize.width > 0 ? (g.contentOffset.x + g.contentInsets.leading) / g.containerSize.width : 1
                    } action: { _, x in
                        let p = (1 - x) * w
                        if abs(p - pageX) > 0.5 { pageX = p }
                    }
                    .onAppear { pager.scrollTo(app.homeSide) }
                    .ignoresSafeArea(edges: .bottom)
                    }
                }
            }
        }
        // A soft tick on reaching each new stage.
        .sensoryFeedback(.selection, trigger: stageHere) { _, _ in app.profile.hapticsOn && app.homeSide == .torre }
        .sheet(item: $app.sheet) { sheet in
            switch sheet {
            case .library: LibraryView()
            case .settings: SettingsView()
            case .trophies: TrophyRoomView()
            case .goals: GoalsSheet().presentationDetents([.medium])
            }
        }
    }

    /// The tower side: the castell and the Play button.
    private var torre: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    TowerColumn()
                        .padding(.vertical, 24)
                }
                .defaultScrollAnchor(.bottom)
                .onScrollGeometryChange(for: Climb.self) { g in
                    let range = max(1, g.contentSize.height - g.containerSize.height)
                    return Climb(progress: min(1, max(0, 1 - g.contentOffset.y / range)), range: range)
                } action: { _, new in
                    climb = new
                }
                .onAppear {
                    proxy.scrollTo(app.tower.fallenFrom ?? app.currentLevel, anchor: .center)
                }
            }
            .overlay(alignment: .topLeading) { if app.isNew(.forn) { NouTab(side: .forn).padding(.top, 6) } }
            .overlay(alignment: .topTrailing) { if app.isNew(.mots) { NouTab(side: .mots).padding(.top, 6) } }
            footer
        }
    }

    private var header: some View {
        headerContent.dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var headerContent: some View {
        HStack(spacing: 4) {
            Text(verbatim: "Ràpid")
                .font(.system(.title, design: .serif).weight(.heavy))
                .foregroundStyle(ShareCard.cream)
                .textLift()
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button { app.sheet = .trophies } label: {
                Image(systemName: "rosette").frame(width: 44, height: 44)
                    .overlay(alignment: .topTrailing) {
                        if !app.inbox.isEmpty {
                            Text("\(app.inbox.count)").font(.caption2.weight(.bold)).foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Capsule().fill(Paper.coral)).offset(x: -2, y: 4)
                        }
                    }
            }
            .accessibilityLabel(Text("Trophies"))
            .accessibilityValue(Text(app.inbox.isEmpty ? "" : "\(app.inbox.count) new"))
            .accessibilityIdentifier("home.trophies")
            Button { app.sheet = .library } label: {
                Image(systemName: "books.vertical").frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("Words"))
            .accessibilityIdentifier("home.library")
            Button { app.sheet = .settings } label: {
                Image(systemName: "gearshape").frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("Settings"))
            .accessibilityIdentifier("home.settings")
        }
        .font(.title3)
        .foregroundStyle(ShareCard.cream)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    /// Coins, words and levels: cream paper chips.
    private var counts: some View {
        HStack(spacing: 8) {
            // Drop the levels chip before any chip wraps onto two lines.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { coinChip; wordChip; levelChip }
                HStack(spacing: 8) { coinChip; wordChip }
                HStack(spacing: 8) { coinChip }
            }
            Spacer(minLength: 0)
            Tauler()
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 20)
        .padding(.top, 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.counts")
    }

    private var coinChip: some View {
        Chip {
            Circle().fill(LinearGradient(colors: [Color(red: 0.95, green: 0.85, blue: 0.54), Color(red: 0.79, green: 0.54, blue: 0.07)],
                                         startPoint: .top, endPoint: .bottom))
                .overlay(Circle().stroke(.white, lineWidth: 1.5)).frame(width: 16, height: 16)
            Text(verbatim: app.profile.coins.formatted())
        }
        .accessibilityLabel(Text("\(app.profile.coins) coins"))
    }
    private var wordChip: some View { Chip { Text("^[\(app.metCount) word](inflect: true)") } }
    private var levelChip: some View { Chip { Text("^[\(app.clearedLevels.count) level](inflect: true)") } }

    private var footer: some View {
        VStack(spacing: 10) {
            if app.askAboutReminders {
                ReminderAsk()
            } else if let message = app.towerMessage {
                Note(text: Text(message), color: Paper.wrong)
                    .accessibilityIdentifier("home.message")
            } else if let level = app.crackingLevel {
                Note(text: Text("Level \(level) is cracking. Tap it on the tower to fix it."), color: Paper.wrong)
                    .accessibilityIdentifier("home.cracking")
            } else if let line = app.sinceLastTime {
                Note(text: Text(line), color: Paper.softInk)
                    .accessibilityIdentifier("home.since")
            }

            if let base = app.tower.fallenFrom {
                PaperButton(title: "Rebuild level \(base)") { app.playMain() }
                    .accessibilityIdentifier("home.play")
            } else if app.clearedLevels.count >= app.deck.maxLevel && app.deck.maxLevel > 0 {
                Note(text: Text("You've reached the top. More words are coming soon."), color: Paper.softInk)
                    .accessibilityIdentifier("home.top")
                if app.dueCount > 0 {
                    PaperButton(title: "Review ^[\(app.dueCount) word](inflect: true)") { app.startReview() }
                        .accessibilityIdentifier("home.review")
                }
            } else {
                Group {
                    if app.unseenCount(level: app.currentLevel) == 0 {
                        PaperButton(title: "Level \(app.currentLevel): build the tower") { app.playMain() }
                    } else {
                        PaperButton(title: "Play level \(app.currentLevel)") { app.playMain() }
                    }
                }
                .accessibilityIdentifier("home.play")
                if app.dueCount > 0 {
                    PaperButton(title: "Review ^[\(app.dueCount) word](inflect: true)", prominent: false) { app.startReview() }
                        .accessibilityIdentifier("home.review")
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26)
                .fill(Paper.background)
                .overlay(UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26).stroke(.white, lineWidth: 4))
                .shadow(color: .black.opacity(0.25), radius: 0, x: 0, y: -4)
                .ignoresSafeArea(edges: .bottom))
    }
}

/// Forn, Torre, Mots: the three places on the plaça, with a dot for the one you're on.
/// A sideways swipe does the same. Locked shops show a padlock; a newly opened one a small light.
private struct PlaceSwitch: View {
    @Binding var side: HomeSide
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            ForEach(HomeSide.allCases, id: \.self) { s in button(s) }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14).fill(.black.opacity(0.25)))
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .contain)
    }

    private func name(_ s: HomeSide) -> String {
        switch s { case .forn: "Forn"; case .torre: "Torre"; case .mots: "Mots" }
    }

    private func button(_ s: HomeSide) -> some View {
        Button {
            if reduceMotion { side = s } else { withAnimation(.easeInOut(duration: 0.3)) { side = s } }
        } label: {
            HStack(spacing: 4) {
                Text(verbatim: name(s))
                if !app.isOpen(s) { Image(systemName: "lock.fill").font(.caption2.weight(.bold)) }
            }
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 40)
            .foregroundStyle(side == s ? Paper.ink : ShareCard.cream)
            .background(RoundedRectangle(cornerRadius: 10).fill(side == s ? ShareCard.cream : .clear)
                .shadow(color: .black.opacity(side == s ? 0.25 : 0), radius: 0, x: 0, y: 2))
            .overlay(alignment: .topTrailing) {
                if app.isNew(s) {
                    Circle().fill(Paper.gold).frame(width: 8, height: 8)
                        .shadow(color: Paper.gold, radius: 4)
                        .padding(6)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: name(s)))
        .accessibilityValue(Text(app.isNew(s) ? "New" : app.isOpen(s) ? "" : "Locked"))
        .accessibilityAddTraits(side == s ? .isSelected : [])
        .accessibilityIdentifier("home.side.\(s.rawValue)")
    }
}

/// A paper tab at the screen's edge when a shop has just opened: "Nou", bobbing towards it.
private struct NouTab: View {
    let side: HomeSide
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bob = false

    var body: some View {
        let left = side == .forn
        Button { withAnimation(.easeInOut(duration: 0.3)) { app.homeSide = side } } label: {
            HStack(spacing: 3) {
                if left { Image(systemName: "chevron.left") }
                Text(verbatim: "Nou")
                if !left { Image(systemName: "chevron.right") }
            }
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(Paper.ink)
            .padding(.horizontal, 10).padding(.vertical, 9)
            .background(UnevenRoundedRectangle(topLeadingRadius: left ? 0 : 9, bottomLeadingRadius: left ? 0 : 9,
                                               bottomTrailingRadius: left ? 9 : 0, topTrailingRadius: left ? 9 : 0)
                .fill(Paper.card)
                .shadow(color: .black.opacity(0.25), radius: 0, x: 2, y: 3))
            .offset(x: bob && !reduceMotion ? (left ? 6 : -6) : 0)
        }
        .buttonStyle(.plain)
        .onAppear { withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { bob = true } }
        .accessibilityLabel(Text(left ? "New: the forn is open" : "New: the kiosk is open"))
        .accessibilityIdentifier("home.nou.\(side.rawValue)")
    }
}

/// Today's three goals as notes pinned to a small wooden noticeboard by the coins. Tap for the list.
private struct Tauler: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let goals = app.todaysGoals
        Button { app.sheet = .goals } label: {
            HStack(spacing: 3) {
                ForEach(goals, id: \.goalId) { g in
                    ZStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: 1.5).fill(g.done ? Paper.card : Color(red: 0.94, green: 0.89, blue: 0.82))
                            .frame(width: 17, height: 21)
                            .overlay {
                                if g.done { Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(Paper.right) }
                            }
                        Circle().fill(Paper.coral).frame(width: 5, height: 5).offset(y: -2)
                    }
                }
            }
            .padding(.horizontal, 6).padding(.top, 6).padding(.bottom, 4)
            .background(RoundedRectangle(cornerRadius: 4).fill(Bakery.wood))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.8), lineWidth: 1.5))
            .compositingGroup()
            .shadow(color: .black.opacity(0.25), radius: 0, x: 2, y: 3)
            .rotationEffect(.degrees(2))
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.4), value: goals.filter(\.done).count)
        .accessibilityLabel(Text("Today's goals"))
        .accessibilityValue(Text("\(goals.filter(\.done).count) of \(goals.count) done"))
        .accessibilityIdentifier("home.tauler")
    }
}

/// The noticeboard opened: today's three goals, each with a Go button to the right place.
struct GoalsSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let goals = app.todaysGoals
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Today").font(.system(.title2, design: .serif).weight(.heavy))
                Spacer()
                Text("20 coins each").font(.subheadline.weight(.semibold)).foregroundStyle(Paper.softInk)
            }
            ForEach(goals, id: \.goalId) { g in
                HStack(spacing: 12) {
                    Image(systemName: g.done ? "checkmark.circle.fill" : "circle")
                        .font(.title3).foregroundStyle(g.done ? Paper.right : Paper.softInk)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: g.kind?.title ?? g.goalId).font(.headline)
                        Text(g.done ? "Done" : "\(min(g.progress, g.target)) of \(g.target)")
                            .font(.subheadline.monospacedDigit()).foregroundStyle(Paper.softInk)
                    }
                    Spacer()
                    if !g.done {
                        Button("Go") {
                            let place = Self.place(g.kind)
                            dismiss()
                            withAnimation { app.homeSide = place }
                        }
                        .font(.headline)
                        .buttonStyle(.borderedProminent)
                        .tint(Paper.coral)
                        .accessibilityIdentifier("goals.go.\(g.goalId)")
                    }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Paper.card))
                .accessibilityElement(children: .contain)
            }
            Text("New goals every day. Nothing counts days in a row.")
                .font(.footnote).foregroundStyle(Paper.softInk)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Paper.ink)
        .padding(20)
        .background(Paper.background.ignoresSafeArea())
        .accessibilityIdentifier("goals.sheet")
    }

    static func place(_ k: GoalKind?) -> HomeSide {
        switch k {
        case .spell8?: .forn
        case .crossword10?: .mots
        default: .torre
        }
    }
}

/// A cream paper chip on the dusk sky.
private struct Chip<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        HStack(spacing: 6) { content }
            .lineLimit(1)
            .fixedSize()
            .font(.subheadline.weight(.bold).monospacedDigit())
            .foregroundStyle(Paper.ink)
            .padding(.horizontal, 12).padding(.vertical, 6)
            // The shadow sits on the paper only. On the whole chip it also
            // drew a ghost copy of the text, which read as blurry.
            .background(
                Capsule().fill(ShareCard.cream)
                    .overlay(Capsule().stroke(.white, lineWidth: 2))
                    .compositingGroup() // one shadow for fill and edge, no grey line inside the pill
                    .shadow(color: .black.opacity(0.25), radius: 0, x: 2, y: 3)
            )
            .accessibilityElement(children: .combine)
    }
}

private struct Note: View {
    let text: Text
    let color: Color
    var body: some View {
        text
            .fixedSize(horizontal: false, vertical: true)
            .font(.callout.weight(.medium))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }
}

/// Asked once after the first summary (and once more later if they said not now).
private struct ReminderAsk: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        VStack(spacing: 12) {
            Text("Want a nudge when words start to fade?")
                .font(.headline)
                .multilineTextAlignment(.center)
            HStack(spacing: 10) {
                PaperButton(title: "Not now", prominent: false) { app.answerReminderQuestion(yes: false) }
                    .accessibilityIdentifier("reminders.no")
                PaperButton(title: "Yes") { app.answerReminderQuestion(yes: true) }
                    .accessibilityIdentifier("reminders.yes")
            }
        }
        .foregroundStyle(Paper.ink)
        .padding(16)
        .paperCut()
    }
}

// MARK: - The tower

private struct TowerColumn: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let max = Swift.max(app.deck.maxLevel, 1)
        VStack(spacing: 18) {
            ForEach(TowerStage.allCases.reversed(), id: \.self) { stage in
                let levels = stage.levels.clamped(to: 1...max)
                if stage.levels.lowerBound <= max {
                    VStack(spacing: 4) {
                        ForEach(Array(levels).reversed(), id: \.self) { level in
                            Block(level: level, stage: stage)
                                .id(level)
                        }
                        Text(verbatim: stage.name)
                            .font(.caption.weight(.bold))
                            .textCase(.uppercase)
                            .tracking(1.5)
                            .foregroundStyle(ShareCard.cream)
                            .textLift()
                            .padding(.top, 4)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
            }
        }
        .padding(.horizontal, 20)
    }
}

extension TowerStage {
    var colour: Color {
        switch self {
        case .pinya: Color(red: 0.55, green: 0.36, blue: 0.27)
        case .folre: Color(red: 0.62, green: 0.33, blue: 0.22)
        case .manilles: Paper.coral
        case .tronc: Color(red: 0.86, green: 0.58, blue: 0.30)
        case .pomDeDalt: Paper.gold
        }
    }

    /// Light blocks take ink text so the number stays readable.
    var lightBlock: Bool { self == .tronc || self == .pomDeDalt }

    /// Lower stages are wider, like a real castell.
    var widthShare: CGFloat {
        switch self {
        case .pinya: 1.0; case .folre: 0.88; case .manilles: 0.76; case .tronc: 0.64; case .pomDeDalt: 0.52
        }
    }
}

private struct Block: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let level: Int
    let stage: TowerStage
    @State private var shake = 0

    var body: some View {
        let look = app.look(level: level)
        Button { app.tap(level: level) } label: {
            ZStack {
                shape(look)
                HStack {
                    Text("\(level)")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                    Spacer()
                    badge(look)
                }
                .padding(.horizontal, 14)
                .foregroundStyle(textColour(look))
            }
            .padding(.vertical, 6)
            .frame(minHeight: 36)
            .rotationEffect(.degrees(tilt(look)))
            .offset(x: offset(look))
        }
        .buttonStyle(.plain)
        .disabled(look == .locked)
        .containerRelativeFrame(.horizontal) { width, _ in (width - 40) * stage.widthShare }
        .phaseAnimator([0.0, -2, 2, -1, 0], trigger: shake) { content, x in
            content.offset(x: reduceMotion ? 0 : x)
        }
        .onAppear { if case .cleared(.cracked) = look { shake += 1 } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label(look)))
        .accessibilityAddTraits(look == .locked ? [] : .isButton)
        .accessibilityIdentifier("block.\(level)")
        .accessibilityValue(Text(verbatim: idValue(look)))
    }

    @ViewBuilder private func shape(_ look: BlockLook) -> some View {
        let r = RoundedRectangle(cornerRadius: 6)
        switch look {
        case .locked:
            r.fill(Paper.card.mix(with: Paper.background, by: 0.35))
                .overlay(r.stroke(.white.opacity(0.7), lineWidth: 1.5))
        case .next:
            r.fill(Paper.card)
                .overlay(r.strokeBorder(Paper.coral, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
        case .cleared(let state):
            // Solid paper, so the scenery behind never shows through a block.
            r.fill(state == .crisp ? stage.colour : stage.colour.mix(with: Paper.card, by: 0.45))
                .overlay(r.stroke(.white, lineWidth: 2.5))
                .overlay { if state == .cracked || state == .loose { Crack().stroke(Paper.ink.opacity(0.55), lineWidth: 1.5) } }
                .shadow(color: .black.opacity(0.28), radius: 3, y: 2)
        case .fallen:
            r.fill(Paper.card.opacity(0.6))
                .overlay(r.strokeBorder(Paper.softInk.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
        }
    }

    @ViewBuilder private func badge(_ look: BlockLook) -> some View {
        switch look {
        case .next: Text("Next").font(.caption.weight(.semibold))
        case .cleared(.faded): Circle().fill(.white).frame(width: 8, height: 8)
        case .cleared(.cracked), .cleared(.loose): Image(systemName: "exclamationmark").font(.caption.weight(.heavy))
        case .fallen: Image(systemName: "arrow.down").font(.caption.weight(.bold))
        default: EmptyView()
        }
    }

    private func textColour(_ look: BlockLook) -> Color {
        switch look {
        case .cleared(.crisp): stage.lightBlock ? Paper.ink : .white
        case .cleared: Paper.ink
        case .next: Paper.coral
        default: Paper.ink.opacity(0.72)
        }
    }

    private func tilt(_ look: BlockLook) -> Double {
        switch look {
        case .cleared(.loose): level.isMultiple(of: 2) ? 1.5 : -1.5
        case .fallen: level.isMultiple(of: 2) ? 1.5 : -1.5
        default: 0
        }
    }

    private func offset(_ look: BlockLook) -> CGFloat {
        return 0
    }

    private func label(_ look: BlockLook) -> String {
        switch look {
        case .locked: String(localized: "Level \(level), locked")
        case .next: String(localized: "Level \(level), play next")
        case .cleared(.crisp): String(localized: "Level \(level), fresh")
        case .cleared(.faded): String(localized: "Level \(level), fading. Tap to review")
        case .cleared(.cracked): String(localized: "Level \(level), cracking. Tap to review")
        case .cleared(.loose): String(localized: "Level \(level), loose. Tap to rebuild")
        case .fallen: String(localized: "Level \(level), fell. Tap to review")
        }
    }

    /// A plain value for tests to read.
    private func idValue(_ look: BlockLook) -> String {
        switch look {
        case .locked: "locked"
        case .next: "next"
        case .cleared(let s): "cleared-\(s.rawValue)"
        case .fallen: "fallen"
        }
    }
}

/// A zig-zag crack across the block.
private struct Crack: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let x = rect.width * 0.55
        p.move(to: CGPoint(x: x, y: 0))
        p.addLine(to: CGPoint(x: x - 6, y: rect.height * 0.35))
        p.addLine(to: CGPoint(x: x + 4, y: rect.height * 0.55))
        p.addLine(to: CGPoint(x: x - 3, y: rect.height))
        return p
    }
}
