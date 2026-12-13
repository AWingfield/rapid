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

    private var stageHere: TowerStage { Climb.stage(at: climb.progress, max: app.deck.maxLevel) }

    var body: some View {
        @Bindable var app = app
        ZStack {
            ClimbBackdrop(climb: climb, maxLevel: app.deck.maxLevel, currentLevel: app.currentLevel)
            KioskBackdrop()
                .opacity(app.homeSide == .mots ? 1 : 0)
                .animation(.easeInOut(duration: 0.3), value: app.homeSide)
            VStack(spacing: 0) {
                header
                counts
                SideSwitch(side: $app.homeSide)
                TabView(selection: $app.homeSide) {
                    torre.tag(HomeSide.torre)
                    KioskView().tag(HomeSide.mots)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .ignoresSafeArea(edges: .bottom)
            }
        }
        // A soft tick on reaching each new stage.
        .sensoryFeedback(.selection, trigger: stageHere) { _, _ in app.profile.hapticsOn && app.homeSide == .torre }
        .sheet(item: $app.sheet) { sheet in
            switch sheet {
            case .library: LibraryView()
            case .settings: SettingsView()
            case .trophies: TrophyRoomView()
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
                .shadow(color: .black.opacity(0.3), radius: 0, x: 2, y: 2)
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
            Chip {
                Circle().fill(LinearGradient(colors: [Color(red: 0.95, green: 0.85, blue: 0.54), Color(red: 0.79, green: 0.54, blue: 0.07)],
                                             startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().stroke(.white, lineWidth: 1.5)).frame(width: 16, height: 16)
                Text(verbatim: app.profile.coins.formatted())
            }
            .accessibilityLabel(Text("\(app.profile.coins) coins"))
            Chip { Text("^[\(app.metCount) word](inflect: true)") }
            Chip { Text("^[\(app.clearedLevels.count) level](inflect: true)") }
            Spacer(minLength: 0)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 20)
        .padding(.top, 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.counts")
    }

    private var footer: some View {
        VStack(spacing: 10) {
            TodayCard()
            if app.askAboutReminders {
                ReminderAsk()
            } else if let message = app.towerMessage {
                Note(text: Text(message), color: Paper.wrong)
                    .accessibilityIdentifier("home.message")
            } else if let level = app.crackingLevel {
                Note(text: Text("Level \(level) is cracking. Two minutes fixes it."), color: Paper.wrong)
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

/// Torre or Mots: a paper switch under the coins. A sideways swipe does the same.
private struct SideSwitch: View {
    @Binding var side: HomeSide
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            button(.torre, "Torre")
            button(.mots, "Mots")
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14).fill(.black.opacity(0.25)))
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .contain)
    }

    private func button(_ s: HomeSide, _ title: LocalizedStringKey) -> some View {
        Button {
            if reduceMotion { side = s } else { withAnimation(.easeInOut(duration: 0.3)) { side = s } }
        } label: {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 40)
                .foregroundStyle(side == s ? Paper.ink : ShareCard.cream)
                .background(RoundedRectangle(cornerRadius: 10).fill(side == s ? ShareCard.cream : .clear)
                    .shadow(color: .black.opacity(side == s ? 0.25 : 0), radius: 0, x: 0, y: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(side == s ? .isSelected : [])
        .accessibilityIdentifier("home.side.\(s.rawValue)")
    }
}

/// A cream paper chip on the dusk sky.
private struct Chip<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        HStack(spacing: 6) { content }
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

/// Today's three goals as small paper tags. They reset each day; nothing counts days in a row.
private struct TodayCard: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let goals = app.todaysGoals
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Today").font(.subheadline.weight(.bold))
                    Spacer()
                    Text("\(goals.filter(\.done).count) of \(goals.count) · 20 coins each")
                        .font(.caption.monospacedDigit()).foregroundStyle(Paper.softInk)
                }
                HStack(spacing: 6) {
                    ForEach(goals, id: \.goalId) { g in
                        HStack(spacing: 4) {
                            Image(systemName: g.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(g.done ? Paper.right : Paper.softInk)
                            Text(verbatim: g.kind?.title ?? g.goalId).lineLimit(2).minimumScaleFactor(0.8)
                        }
                        .font(.caption.weight(.medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(g.done ? Paper.right.opacity(0.12) : Paper.ink.opacity(0.06)))
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(Text(g.done ? "Done" : "\(min(g.progress, g.target)) of \(g.target)"))
                    }
                }
            }
            .foregroundStyle(Paper.ink)
            .accessibilityIdentifier("home.today")
        }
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
                            .shadow(color: .black.opacity(0.35), radius: 0, x: 1, y: 1)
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
