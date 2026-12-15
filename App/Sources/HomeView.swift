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
    /// The pager's sideways offset from the tower page, in points (negative towards the forn), and its width.
    @State private var pageX: CGFloat = 0
    @State private var pageW: CGFloat = 1
    /// Counts settled landings on a new place, for the firmer haptic.
    @State private var landed = 0
    @State private var landedOn: HomeSide?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The place nearest the middle of the screen: it owns the bottom bar.
    private var nearest: HomeSide {
        let i = Int((pageX / max(1, pageW)).rounded()) + 1
        return HomeSide.allCases[min(2, max(0, i))]
    }
    /// 0 when a place sits square on screen, 1 once the swipe is well on its way: the bar sinks out of sight
    /// as you drag and rises with the next place's button as it settles.
    private var barDrop: CGFloat {
        if reduceMotion { return 0 }
        let k = CGFloat((HomeSide.allCases.firstIndex(of: nearest) ?? 1) - 1)
        // A little dead zone, so a nudge or a vertical scroll on the tower doesn't make the bar bob.
        return min(1, max(0, abs(pageX - k * pageW) - 12) / 80)
    }

    private var stageHere: TowerStage { Climb.stage(at: climb.progress, max: app.deck.maxLevel) }

    var body: some View {
        @Bindable var app = app
        ZStack {
                // One square across all three places: its layers slide at different speeds as you swipe,
                // and leaving the tower, the view glides down to the plaça floor where the shops stand.
                ClimbBackdrop(climb: groundward, maxLevel: app.deck.maxLevel, currentLevel: app.currentLevel,
                              scene: app.equipped(.placa), panX: pageX)
                VStack(spacing: 0) {
                    header
                    counts
                    PlaceSwitch(side: $app.homeSide, position: pageX / max(1, pageW) + 1)
                    // A paging scroll view: the shops slide by under the finger.
                    ScrollViewReader { pager in
                    ScrollView(.horizontal) {
                        // Lazy, and only the place on screen is in the accessibility tree:
                        // VoiceOver and the UI tests' audits see one place at a time.
                        LazyHStack(spacing: 0) {
                            FornView().containerRelativeFrame(.horizontal).id(HomeSide.forn)
                                .accessibilityHidden(app.homeSide != .forn)
                            torre.containerRelativeFrame(.horizontal).id(HomeSide.torre)
                                .accessibilityHidden(app.homeSide != .torre)
                            KioskView().containerRelativeFrame(.horizontal).id(HomeSide.mots)
                                .accessibilityHidden(app.homeSide != .mots)
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollIndicators(.hidden)
                    .scrollPosition(id: Binding(get: { Optional(app.homeSide) },
                                                set: { if let s = $0, s != app.homeSide { app.homeSide = s } }))
                    .onAppear { pager.scrollTo(app.homeSide) }
                    // How far the pager is from the tower page, in points (negative = towards the forn).
                    .onScrollGeometryChange(for: CGSize.self) { g in
                        CGSize(width: g.contentOffset.x - g.containerSize.width, height: g.containerSize.width)
                    } action: { _, v in
                        pageX = v.width
                        pageW = max(1, v.height)
                    }
                    .onScrollPhaseChange { _, phase in
                        if phase == .idle, landedOn != nearest { landedOn = nearest; landed += 1 }
                    }
                    // One bar for the whole plaça. It never slides sideways: it sinks as you swipe
                    // and comes back up with the new place's button.
                    .overlay(alignment: .bottom) {
                        bar
                            .offset(y: barDrop * 260)
                            .allowsHitTesting(barDrop < 0.5)
                    }
                    .background(alignment: .bottom) { scrim }
                    }
                }
        }
        // A light tick as a swipe passes halfway to the next place, a firmer one as it lands.
        // Dragging back to where you started (a half drag you cancel) stays quiet.
        .sensoryFeedback(.selection, trigger: nearest) { _, new in app.profile.hapticsOn && new != landedOn }
        .sensoryFeedback(.impact(weight: .medium), trigger: landed) { _, _ in app.profile.hapticsOn }
        .onAppear { landedOn = app.homeSide }
        // A soft tick on reaching each new stage.
        .sensoryFeedback(.selection, trigger: stageHere) { _, _ in app.profile.hapticsOn && app.homeSide == .torre }
        // A goal's button waits for the board to finish sliding away, then starts.
        .sheet(item: $app.sheet, onDismiss: { app.startPendingGoal(); app.startPendingPractice() }) { sheet in
            switch sheet {
            case .library: LibraryView()
            case .settings: SettingsView()
            case .trophies: TrophyRoomView()
            case .goals: GoalsSheet()
            }
        }
    }

    /// The tower's climb, easing down to the ground as you swipe off the tower, so the shops stand on the plaça.
    private var groundward: Climb {
        let f = min(1, abs(pageX) / max(1, pageW))
        let s = f * f * (3 - 2 * f)
        return Climb(progress: climb.progress * Double(1 - s), range: climb.range)
    }

    /// The bottom bar: the button of the place on screen, on one paper panel.
    private var bar: some View {
        Group {
            switch nearest {
            case .forn: FornView(part: .bar)
            case .torre: footer
            case .mots: KioskView(part: .bar)
            }
        }
        .frame(maxWidth: .infinity)
        // Floating, iOS style: no panel, pill buttons whose round ends follow the screen's corners,
        // sitting just above the home bar.
        .environment(\.floatingButtons, true)
        .padding(.bottom, -6)
    }

    /// A soft fade behind the floating button, so it reads over any scenery. It stays put while the button sinks.
    private var scrim: some View {
        LinearGradient(colors: [.clear, .black.opacity(0.28), .black.opacity(0.4)], startPoint: .top, endPoint: .bottom)
            .frame(height: 190)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
            .overlay(alignment: .leading) { if !app.isNew(.forn) { EdgeChevron(side: .forn) } }
            .overlay(alignment: .trailing) { if !app.isNew(.mots) { EdgeChevron(side: .mots) } }
            // Room for the plaça's bottom bar, which shows the tower's buttons.
            footer.hidden()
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
    }
}

/// Forn, Torre, Mots: the three places on the plaça, with a dot for the one you're on.
/// A sideways swipe does the same. Locked shops show a padlock; a newly opened one a small light.
private struct PlaceSwitch: View {
    @Binding var side: HomeSide
    /// Where the plaça is, 0 (forn) to 2 (mots): the highlight glides with the finger.
    var position: CGFloat = 1
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shown: HomeSide { HomeSide.allCases[min(2, max(0, Int(position.rounded())))] }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(HomeSide.allCases, id: \.self) { s in button(s) }
        }
        .background(alignment: .leading) {
            GeometryReader { g in
                let seg = (g.size.width - 8) / 3
                RoundedRectangle(cornerRadius: 10).fill(ShareCard.cream)
                    .shadow(color: .black.opacity(0.25), radius: 0, x: 0, y: 2)
                    .frame(width: seg, height: g.size.height)
                    .offset(x: min(2, max(0, position)) * (seg + 4))
            }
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
            .foregroundStyle(shown == s ? Paper.ink : ShareCard.cream)
            .contentShape(Rectangle())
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
/// A quiet half-opacity chevron at the screen edge: there's more of the plaça this way.
private struct EdgeChevron: View {
    let side: HomeSide
    @Environment(AppModel.self) private var app

    var body: some View {
        Button { withAnimation(.easeInOut(duration: 0.3)) { app.homeSide = side } } label: {
            Image(systemName: side == .forn ? "chevron.left" : "chevron.right")
                .font(.body.weight(.semibold))
                .foregroundStyle(ShareCard.cream)
                .opacity(0.5)
                .frame(width: 28, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(side == .forn ? "Forn" : "Mots"))
        .accessibilityIdentifier("home.edge.\(side.rawValue)")
    }
}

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
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.6).repeatCount(5, autoreverses: true)) { bob = true }
        }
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

/// The noticeboard opened: today's three goals pinned to the board. Each note shows its coins and
/// how far along it is, and its button starts the thing that counts for it.
struct GoalsSheet: View {
    @Environment(AppModel.self) private var app
    @State private var height: CGFloat = 460

    var body: some View {
        let goals = app.todaysGoals
        let done = goals.filter(\.done).count
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today's goals").font(.system(.title2, design: .serif).weight(.heavy))
                Spacer()
                Text("\(done) of \(goals.count) done")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Paper.softInk)
            }
            VStack(spacing: 12) {
                ForEach(Array(goals.enumerated()), id: \.element.goalId) { i, g in
                    GoalNote(goal: g, tilt: [-0.7, 0.5, -0.3][i % 3])
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Bakery.wood))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.8), lineWidth: 2))

            if let pack = app.newSituation {
                // A pack that has opened and still has phrases to meet is pinned here.
                HStack(spacing: 12) {
                    Text(verbatim: "Nou").font(.caption.weight(.heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(Capsule().fill(Paper.coral))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: pack.name).font(.headline)
                        Text("Its phrases join your warm-ups.").font(.subheadline).foregroundStyle(Paper.softInk)
                    }
                    Spacer()
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Paper.card))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("goals.nou")
            }
            Text(done == goals.count ? "All done. New goals tomorrow." : "New goals tomorrow.")
                .font(.footnote).foregroundStyle(Paper.softInk)
        }
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 28)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Paper.background.ignoresSafeArea())
        .presentationDetents([.height(height)])
        .accessibilityIdentifier("goals.sheet")
    }
}

/// One goal: a paper note with a pin, its coins on the left, and a button that starts the right thing.
/// A finished note gets a red "Fet!" stamp instead.
private struct GoalNote: View {
    let goal: DailyGoal
    let tilt: Double
    @Environment(AppModel.self) private var app

    var body: some View {
        let kind = goal.kind
        HStack(spacing: 12) {
            CoinBadge(done: goal.done)
            VStack(alignment: .leading, spacing: 7) {
                Text(verbatim: kind?.title ?? goal.goalId)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if goal.done {
                    Text("+\(DailyGoals.coinsEach) coins").font(.subheadline.weight(.semibold)).foregroundStyle(Paper.right)
                } else {
                    HStack(spacing: 8) {
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Paper.kraft.opacity(0.35))
                                Capsule().fill(Paper.coral)
                                    .frame(width: max(goal.progress > 0 ? 8 : 0,
                                                      g.size.width * min(1, Double(goal.progress) / Double(max(goal.target, 1)))))
                            }
                        }
                        .frame(height: 6)
                        Text("\(min(goal.progress, goal.target)) / \(goal.target)")
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Paper.softInk)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(min(goal.progress, goal.target)) of \(goal.target)"))
                }
            }
            Spacer(minLength: 4)
            if goal.done {
                Text(verbatim: "Fet!")
                    .font(.system(.title3, design: .serif).weight(.heavy))
                    .foregroundStyle(Paper.coral)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Paper.coral, lineWidth: 2.5))
                    .rotationEffect(.degrees(-12))
                    .opacity(0.9)
                    .accessibilityLabel(Text("Done"))
            } else if let kind {
                Button { app.start(kind) } label: {
                    Text(AppModel.goalButton(kind))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(minWidth: 72, minHeight: 40)
                        .background(Capsule().fill(Paper.coral))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("goals.go.\(goal.goalId)")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 3).fill(goal.done ? Paper.card.opacity(0.92) : Paper.card))
        .overlay(alignment: .top) {
            Circle().fill(Paper.coral).frame(width: 9, height: 9)
                .overlay(Circle().fill(.white.opacity(0.5)).frame(width: 3, height: 3).offset(x: -1.5, y: -1.5))
                .offset(y: -3)
                .accessibilityHidden(true)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.22), radius: 2, x: 1, y: 2)
        .rotationEffect(.degrees(tilt))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("goals.note.\(goal.goalId)")
    }
}

/// A gold coin with the goal's reward on it, or a green tick once it's paid.
private struct CoinBadge: View {
    let done: Bool
    var body: some View {
        ZStack {
            if done {
                Circle().fill(Paper.right)
                Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
            } else {
                Circle().fill(LinearGradient(colors: [Color(red: 0.95, green: 0.85, blue: 0.54), Color(red: 0.79, green: 0.54, blue: 0.07)],
                                             startPoint: .top, endPoint: .bottom))
                Text(verbatim: "\(DailyGoals.coinsEach)")
                    .font(.system(size: 14, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(Paper.ink)
            }
        }
        .overlay(Circle().stroke(.white, lineWidth: 2))
        .frame(width: 36, height: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(done ? "Done" : "\(DailyGoals.coinsEach) coins"))
    }
}

extension AppModel {
    /// The word on a goal's button: what tapping it will start.
    static func goalButton(_ k: GoalKind) -> LocalizedStringKey {
        switch k {
        case .review20, .revive5: "Review"
        case .spell8: "Bake"
        case .crossword10: "Solve"
        default: "Play"
        }
    }

    /// A goal's button: close the board, then start what counts for it once the board has gone.
    func start(_ k: GoalKind) {
        pendingGoal = k
        sheet = nil
    }

    /// Called when the board has finished sliding away. Rounds open with a 3, 2, 1.
    func startPendingGoal() {
        guard let k = pendingGoal else { return }
        pendingGoal = nil
        switch k {
        case .review20, .revive5:
            countInNextRound = true
            if tower.fallenFrom == nil, dueCount > 0 { startReview() } else { playMain() }
        case .spell8:
            if !openFornada() {
                withAnimation { homeSide = .forn }
                shopMessage[.forn] = String(localized: "Meet a few more words on the tower first.")
            }
        case .crossword10:
            if let p = carryOnCrossword { carryOn(p) }
            else if let size = openCrosswordSizes.first, openCrossword(size) {}
            else { withAnimation { homeSide = .mots } }
        default:
            countInNextRound = true
            playMain()
        }
        countInNextRound = false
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
        // A small paper label floating above the button.
        text
            .fixedSize(horizontal: false, vertical: true)
            .font(.callout.weight(.medium))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14).padding(.vertical, 7)
            .background(Capsule().fill(ShareCard.cream))
            .compositingGroup()
            .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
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

/// The castell: a row of cut-paper castellers per level, 14 wide at the base, one enxaneta at the top,
/// with the pinya crowd around the base.
private struct TowerColumn: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let max = Swift.max(app.deck.maxLevel, 1)
        let shirt = CosmeticSwatch.shirtColour(app.equipped(.shirt))
        VStack(spacing: 0) {
            Color.clear.frame(height: 24)   // room for the top figure's head
            ForEach((1...max).reversed(), id: \.self) { level in
                let stage = TowerStage.allCases.first { $0.levels.contains(level) } ?? .pomDeDalt
                Block(level: level, stage: stage, shirt: shirt)
                    .overlay(alignment: .leading) {
                        if level == stage.levels.upperBound || level == max {
                            Text(verbatim: stage.name)
                                .font(.caption2.weight(.bold))
                                .textCase(.uppercase)
                                .tracking(1)
                                .foregroundStyle(ShareCard.cream)
                                .textLift()
                                .fixedSize()
                                .padding(.leading, 6)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                    .id(level)
            }
            PinyaCrowd(shirt: shirt)
                .frame(height: 70)
                .padding(.top, -12)
        }
    }
}

/// Size of one casteller on the home tower, and the height of each level's row.
enum CastellMetrics {
    static let figureWidth: CGFloat = 26
    static let figureHeight: CGFloat = 64
    /// Each row stands on the shoulders of the one below.
    static let rowStep: CGFloat = 44
}

/// The crowd holding the base: two loose rows of people, a little darker, behind level 1.
private struct PinyaCrowd: View {
    let shirt: Color

    var body: some View {
        Canvas { ctx, size in
            let fw: CGFloat = 22, fh: CGFloat = 54
            for row in 0..<2 {
                let n = Int(size.width / fw) + 1
                let shift: CGFloat = row == 0 ? fw / 2 : 0
                var c = ctx
                c.opacity = row == 0 ? 0.7 : 0.9
                for i in 0..<n {
                    let x = CGFloat(i) * fw - shift
                    let y = CGFloat(row) * 16
                    var f = c
                    f.translateBy(x: x, y: y)
                    let tint = shirt.mix(with: Paper.ink, by: row == 0 ? 0.35 : 0.2)
                    // Hands up, holding the people above.
                    Casteller.draw(f, size: CGSize(width: fw, height: fh), shirt: tint, index: 200 + row * 40 + i, arms: .up)
                }
            }
        }
        .accessibilityHidden(true)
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
    let shirt: Color
    @State private var shake = 0

    var body: some View {
        let look = app.look(level: level)
        let count = CastellShape.rowCount(level: level)
        let rowWidth = CGFloat(count) * CastellMetrics.figureWidth
        Button { app.tap(level: level) } label: {
            Color.clear
                .frame(width: rowWidth, height: CastellMetrics.rowStep)
                .contentShape(Rectangle())
                .overlay(alignment: .bottom) {
                    row(look, count: count, linked: linked(look))
                        .frame(width: rowWidth + 8, height: CastellMetrics.figureHeight)
                        .allowsHitTesting(false)
                }
                .overlay(alignment: .trailing) {
                    // Small marks sit just past the row's end.
                    if look != .next {
                        badge(look)
                            .alignmentGuide(.trailing) { d in d[.leading] - 6 }
                    }
                }
                .overlay(alignment: .top) {
                    // The "Level N" pill sits centred on the next row, so a wide row never pushes it off screen.
                    if look == .next {
                        badge(look).offset(y: -4)
                    }
                }
                .rotationEffect(.degrees(tilt(look)), anchor: .bottom)
        }
        .buttonStyle(.plain)
        .disabled(look == .locked)
        .frame(maxWidth: .infinity)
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

    /// A cleared row with a cleared row standing on its shoulders links arms. The top built row keeps its arms down.
    private func linked(_ look: BlockLook) -> Bool {
        guard isCleared(look), level < CastellShape.topLevel else { return false }
        return isCleared(app.look(level: level + 1))
    }

    /// The row of people for this level, drawn in one canvas: bodies first, then linked arms over them.
    private func row(_ look: BlockLook, count: Int, linked: Bool) -> some View {
        Canvas { ctx, size in
            let fw = CastellMetrics.figureWidth, fh = CastellMetrics.figureHeight
            let x0 = (size.width - CGFloat(count) * fw) / 2
            let top = level == CastellShape.topLevel
            let spacing = Double(fw / min(fw, fh / 2.6))
            for part in [Casteller.Part.body, .arms] {
                for i in 0..<count {
                    var c = ctx
                    c.translateBy(x: x0 + CGFloat(i) * fw, y: size.height - fh)
                    Casteller.draw(c, size: CGSize(width: fw, height: fh), shirt: shirtColour(look),
                                   index: level * 7 + i, enxaneta: top, raisedArm: top && isCleared(look),
                                   ghost: ghost(look), arms: .row(i, of: count, spacing: spacing, linked: linked), part: part)
                }
            }
            if case .cleared(let state) = look, state == .cracked || state == .loose {
                let crack = Crack().path(in: CGRect(x: size.width * 0.3, y: size.height - fh + 14, width: 12, height: 30))
                ctx.stroke(crack, with: .color(Color(red: 1, green: 0.97, blue: 0.92)), lineWidth: 2)
            }
        }
        .opacity(look == .locked ? 0.5 : 1)
        .shadow(color: isCleared(look) ? .black.opacity(0.25) : .clear, radius: 0, x: 1, y: 2)
    }

    private func isCleared(_ look: BlockLook) -> Bool {
        if case .cleared = look { return true }
        return false
    }

    private func shirtColour(_ look: BlockLook) -> Color {
        if case .cleared(let state) = look, state != .crisp { return shirt.mix(with: Paper.card, by: 0.45) }
        return shirt
    }

    private func ghost(_ look: BlockLook) -> Casteller.Ghost? {
        switch look {
        case .cleared: nil
        case .next: .init(fill: Color(red: 1, green: 0.94, blue: 0.88).opacity(0.5), edge: Paper.coral)
        case .locked: .init(fill: Color(red: 1, green: 0.98, blue: 0.94).opacity(0.08), edge: Color(red: 1, green: 0.98, blue: 0.94).opacity(0.75))
        case .fallen: .init(fill: Paper.card.opacity(0.25), edge: Paper.softInk.opacity(0.8))
        }
    }

    @ViewBuilder private func badge(_ look: BlockLook) -> some View {
        switch look {
        case .next:
            Text("Level \(level)")
                .font(.caption.weight(.bold))
                .foregroundStyle(Paper.coral)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Paper.card))
                .fixedSize()
        case .cleared(.faded): Circle().fill(.white).frame(width: 8, height: 8)
        case .cleared(.cracked), .cleared(.loose):
            Image(systemName: "exclamationmark").font(.caption.weight(.heavy)).foregroundStyle(Paper.wrong)
                .frame(width: 18, height: 18).background(Circle().fill(Paper.card))
        case .fallen:
            Image(systemName: "arrow.down").font(.caption.weight(.bold)).foregroundStyle(Paper.ink)
                .frame(width: 18, height: 18).background(Circle().fill(Paper.card.opacity(0.8)))
        default: EmptyView()
        }
    }

    private func tilt(_ look: BlockLook) -> Double {
        switch look {
        case .cleared(.loose): level.isMultiple(of: 2) ? 1.5 : -1.5
        case .fallen: level.isMultiple(of: 2) ? 1.5 : -1.5
        default: 0
        }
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
