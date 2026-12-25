import SwiftUI
import Engine
import Game

struct RoundView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let round: RoundModel
    @State private var showDetails = false
    /// How the last card leaves the stack: flies off to a side when right, tucks behind when wrong.
    @State private var exit: CardExit = .tuck

    var body: some View {
        // A round has to fit on one screen, so cap the largest text sizes here.
        roundBody.dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private var roundBody: some View {
        VStack(spacing: 16) {
            topBar
            Group {
                if round.kind == .warmUp {
                    WarmUpScene(warmth: Double(round.gatheredCount) / Double(max(1, round.levelTotal)),
                                arrived: round.gatheredCount, misses: round.wrongCount,
                                shirt: CosmeticSwatch.shirtColour(app.equipped(.shirt)))
                } else if let run = round.speedRun {
                    TowerView(run: run, caught: round.caught, shirt: CosmeticSwatch.shirtColour(app.equipped(.shirt)))
                } else {
                    TowerView(practiceHeight: round.rightCount, misses: round.wrongCount, caught: round.caught,
                              shirt: CosmeticSwatch.shirtColour(app.equipped(.shirt)))
                }
            }
            // The tower gives way first when a long phrase needs the room.
            .frame(minHeight: 90, idealHeight: 220, maxHeight: 220)
            .layoutPriority(-1)
            Spacer(minLength: 0)
            if round.phase == .countdown {
                Countdown { round.begin() }
            } else if round.phase == .intro {
                ScrollView {
                    SpeedRunIntro(level: round.level, steady: round.steady) { round.begin() }
                }
                .scrollBounceBehavior(.basedOnSize)
            } else if let card = round.card {
                ZStack {
                    prompt(card)
                        .id(round.shownCount)
                        .transition(reduceMotion ? .opacity : .asymmetric(
                            insertion: .scale(scale: 0.94, anchor: .bottom).combined(with: .offset(y: 8)),
                            removal: exit.transition))
                        .zIndex(Double(round.shownCount))
                }
                .background(CardStack(remaining: cardsLeft))
                .animation(reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.28, dampingFraction: 0.82), value: round.shownCount)
                HStack(spacing: 10) {
                    TimerBar(start: round.cardStartedAt, limit: round.timeLimit, frozenAt: round.frozenAt)
                        .frame(height: 8)
                        .opacity(round.timeLimit == nil ? 0 : 1)
                        .overlay {
                            if round.clockStopped {
                                CongelaBadge(size: 22)
                            }
                        }
                        .accessibilityHidden(true)
                    if round.speedRun != nil && round.timeLimit != nil {
                        PowerUpButton(power: .congela, enabled: round.canCongela) { round.congela() }
                            .opacity(round.congelaShown ? 1 : 0.35)
                            .accessibilityIdentifier("round.congela")
                    }
                }
                options(card)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .overlay { LightningFlash(trigger: round.lightning) }
        .sensoryFeedback(trigger: round.lightning) { (_: Int, _: Int) -> SensoryFeedback? in
            app.profile.hapticsOn ? .impact(flexibility: .rigid, intensity: 1) : nil
        }
        .overlay {
            if round.speedRun?.fallen == true {
                // Dim the card behind so the banner reads cleanly.
                ZStack {
                    Paper.background.opacity(0.82).ignoresSafeArea()
                    CaigutBanner()
                }
                .transition(.opacity)
            }
        }
        .overlay(alignment: .bottom) {
            if round.canRebobina {
                PowerUpButton(power: .rebobina, enabled: true) { round.rebobina() }
                    .padding(.bottom, 24)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                    .accessibilityIdentifier("round.rebobina")
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: round.canRebobina)
        .sensoryFeedback(.impact(weight: .medium), trigger: round.rebobinaUsed) { _, _ in app.profile.hapticsOn }
        .sensoryFeedback(.success, trigger: round.rightCount) { _, _ in app.profile.hapticsOn }
        .onChange(of: round.rightCount) { _, _ in
            Sound.shared.play(round.speedRun != nil ? .drop : .right(combo: round.combo.multiplier), enabled: app.profile.soundOn)
        }
        .onChange(of: round.wrongCount) { _, _ in
            Sound.shared.play(round.speedRun?.fallen == true ? .fall : .wrong, enabled: app.profile.soundOn)
        }
        .sensoryFeedback(.error, trigger: round.wrongCount) { _, _ in app.profile.hapticsOn }
        .onChange(of: round.phase) { _, phase in
            if case .feedback(_, let correct) = phase {
                exit = correct ? (round.shownCount.isMultiple(of: 2) ? .left : .right) : .tuck
            }
            showDetails = false
            announce(phase)
        }
    }

    // MARK: Parts

    /// Cards still to come in this round, for the stack under the prompt.
    private var cardsLeft: Int {
        if let run = round.speedRun { return max(0, run.total - run.answered - 1) }
        if let planned = round.plannedCards { return max(0, planned - round.shownCount) }
        return 3
    }

    private var topBar: some View {
        topBarContent.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var topBarContent: some View {
        HStack {
            Button { round.stop() } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .foregroundStyle(Paper.ink)
            .accessibilityLabel(Text("Stop"))
            .accessibilityIdentifier("round.stop")
            .opacity(round.firstRound ? 0 : 1)
            .disabled(round.firstRound)
            Spacer()
            VStack(spacing: 1) {
                Text(round.title).font(.subheadline.weight(.semibold)).foregroundStyle(Paper.softInk)
                    .lineLimit(1).minimumScaleFactor(0.6)
                if let run = round.speedRun, round.phase != .intro, round.phase != .countdown {
                    Text("\(min(run.answered + 1, run.total)) / \(run.total)").font(.caption.monospacedDigit()).foregroundStyle(Paper.softInk)
                        .accessibilityLabel(Text("Card \(min(run.answered + 1, run.total)) of \(run.total)"))
                }
                if let planned = round.plannedCards, round.phase != .countdown {
                    Text("\(min(max(round.shownCount, 1), planned)) / \(planned)")
                        .font(.caption.monospacedDigit()).foregroundStyle(Paper.softInk)
                        .accessibilityLabel(Text("Card \(min(max(round.shownCount, 1), planned)) of about \(planned)"))
                        .accessibilityIdentifier("round.count")
                }
                if round.kind == .warmUp && round.newToMeet > 0 {
                    Text("New words \(min(round.newWords.count, round.newToMeet)) / \(round.newToMeet)")
                        .font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(Paper.softInk)
                        .accessibilityIdentifier("round.newCount")
                }
                if !round.firstRound && round.phase != .intro && round.phase != .countdown && round.speedLevel > 1 {
                    SpeedMeter(level: round.speedLevel)
                }
            }
            Spacer()
            if let run = round.speedRun {
                WobbleDots(wobbles: run.wobbles).frame(width: 44, height: 44)
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
    }

    private func prompt(_ card: PlannedCard) -> some View {
        let wrongFeedback: Bool = { if case .feedback(_, false) = round.phase { return true }; return false }()
        let answered: Bool = { if case .feedback = round.phase { return true }; return false }()
        // Before an answer, only a first sighting shows the hint (its answer glows anyway). Hard words get
        // their hint and hook after the answer, so the pronunciation never gives the answer away.
        let showHelp = card.isFirstSight || (card.showHintAndHook && answered) || wrongFeedback || showDetails
        return VStack(spacing: 10) {
            if card.isFirstSight {
                Text(card.card.type == .phrase ? "New phrase" : "New word")
                    .font(.caption.weight(.bold)).textCase(.uppercase).tracking(0.8)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(Paper.coral))
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("prompt.new")
            }
            Text(card.card.english)
                .font(.system(.largeTitle, design: .serif).weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(Paper.ink)
                .lineLimit(3)
                .minimumScaleFactor(0.5)
                .fixedSize(horizontal: false, vertical: true)
            if showHelp {
                VStack(spacing: 4) {
                    if card.isFirstSight || wrongFeedback {
                        Text(card.card.catalan).font(.title3.weight(.semibold)).foregroundStyle(Paper.right)
                            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                    }
                    Text(card.card.hint).font(.callout.monospaced()).foregroundStyle(Paper.softInk)
                        .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                    if card.card.hint.lowercased().contains("ny") {
                        Text("ny as in canyon").font(.caption).foregroundStyle(Paper.softInk)
                    }
                    if let hook = card.card.hook {
                        Text(hook).font(.callout).italic().foregroundStyle(Paper.softInk).multilineTextAlignment(.center)
                            .lineLimit(3).minimumScaleFactor(0.8)
                    }
                    if showDetails, let note = card.card.note {
                        Text(note).font(.footnote).foregroundStyle(Paper.softInk).multilineTextAlignment(.center)
                    }
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 16)
        .paperCut()
        .overlay {
            if round.isLucky {
                RoundedRectangle(cornerRadius: 14).stroke(Paper.gold, lineWidth: 4)
                    .overlay(alignment: .topTrailing) {
                        Label("×3", systemImage: "star.fill").font(.caption.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(Paper.gold)).foregroundStyle(Paper.ink)
                            .offset(x: -8, y: -12)
                            .accessibilityLabel(Text("Golden card, triple points"))
                    }
            }
        }
        .onLongPressGesture(minimumDuration: 0.4) { showDetails = true }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityAction(named: Text("Show hint")) { showDetails = true }
    }

    private func options(_ card: PlannedCard) -> some View {
        VStack(spacing: 12) {
            ForEach(Array(card.options.options.enumerated()), id: \.offset) { index, option in
                OptionButton(
                    text: option,
                    state: state(of: option, in: card),
                    pointing: round.firstRound && card.position == 0 && option == card.card.catalan,
                    // On first sight only the glowing answer works.
                    live: round.phase == .asking && (!card.isFirstSight || option == card.card.catalan),
                    cardNumber: round.shownCount
                ) { round.answer(option) }
                .accessibilityIdentifier(testID(option, card: card))
            }
        }
    }

    /// UI tests find the right answer by identifier. Off outside tests.
    private func testID(_ option: String, card: PlannedCard) -> String {
        guard app.launch.uiTesting else { return "" }
        return option == card.card.catalan ? "option.correct" : "option.wrong"
    }

    private func state(of option: String, in card: PlannedCard) -> OptionButton.Style {
        let isAnswer = option == card.card.catalan
        switch round.phase {
        case .intro, .countdown: return .normal
        case .asking:
            if card.isFirstSight { return isAnswer ? .glow : .dimmed }
            return .normal
        case .feedback(let picked, _):
            if isAnswer { return .right }
            if option == picked { return .wrong }
            return .dimmed
        }
    }

    private func announce(_ phase: RoundModel.Phase) {
        guard case .feedback(_, let correct) = phase, let card = round.card, !card.isFirstSight else { return }
        let text = correct ? String(localized: "Right") : String(localized: "Wrong. It's \(card.card.catalan)")
        AccessibilityNotification.Announcement(text).post()
    }
}

// MARK: - Pieces

enum CardExit {
    case left, right, tuck
    var transition: AnyTransition {
        switch self {
        case .left: .offset(x: -520, y: -30).combined(with: .opacity)
        case .right: .offset(x: 520, y: -30).combined(with: .opacity)
        // Wrong: slides down behind the stack.
        case .tuck: .scale(scale: 0.9, anchor: .bottom).combined(with: .offset(y: 26)).combined(with: .opacity)
        }
    }
}

/// The paper cards still to come, peeking out under the prompt. Up to four show; the last few thin out.
struct CardStack: View {
    let remaining: Int
    var body: some View {
        let shown = min(remaining, 4)
        ZStack {
            ForEach(0..<shown, id: \.self) { i in
                let depth = CGFloat(shown - i)
                RoundedRectangle(cornerRadius: 14)
                    .fill(Paper.card.mix(with: Paper.background, by: 0.25 * Double(depth)))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white, lineWidth: 2))
                    .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
                    .scaleEffect(x: 1 - 0.035 * depth, y: 1, anchor: .bottom)
                    .offset(y: 6 * depth)
                    .rotationEffect(.degrees(Double(i % 2 == 0 ? 1 : -1) * 0.6 * Double(depth)), anchor: .bottom)
            }
        }
        .animation(.easeOut(duration: 0.2), value: shown)
        .accessibilityHidden(true)
    }
}

/// An answer. It counts when the finger lifts, not when it lands: slide off the word before letting go
/// and nothing is picked. Slide back on and it is held again.
struct OptionButton: View {
    enum Style { case normal, glow, dimmed, right, wrong }
    let text: String
    let style: Style
    let pointing: Bool
    /// The word can be picked right now.
    let live: Bool
    /// Which card this is. A press only counts on the card it started on.
    let cardNumber: Int
    let action: () -> Void
    @State private var pulse = false
    /// The card the finger is holding this word on, if any.
    @State private var heldOn: Int?
    /// Goes up each time a press slides off the word.
    @State private var slidOff = 0
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(text: String, state: Style, pointing: Bool, live: Bool, cardNumber: Int, action: @escaping () -> Void) {
        self.text = text; self.style = state; self.pointing = pointing
        self.live = live; self.cardNumber = cardNumber; self.action = action
    }

    private var held: Bool { live && heldOn == cardNumber }

    var body: some View {
        label
            .scaleEffect(held && !reduceMotion ? 0.96 : 1)
            .animation(.easeOut(duration: 0.1), value: held)
            .overlay {
                PressArea(live: live, cardNumber: cardNumber,
                          onHold: { heldOn = $0 ? cardNumber : nil },
                          onSlideOff: { slidOff += 1 },
                          action: action)
            }
            .sensoryFeedback(.selection, trigger: slidOff) { _, _ in app.profile.hapticsOn }
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(Text(text))
            .accessibilityHint(style == .glow ? Text("This is the answer. Tap it.") : Text(""))
            .accessibilityAction { action() }
            .onAppear {
                guard style == .glow || pointing, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
            }
    }

    private var label: some View {
        HStack {
            Text(text)
                .font(.title3.weight(.medium))
                .foregroundStyle(foreground)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            switch style {
            case .right: Image(systemName: "checkmark.circle.fill").foregroundStyle(.white)
            case .wrong: Image(systemName: "xmark.circle.fill").foregroundStyle(.white)
            default: EmptyView()
            }
            if pointing {
                Image(systemName: "hand.point.left.fill")
                    .foregroundStyle(Paper.coral)
                    .scaleEffect(pulse ? 1.15 : 0.9)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(RoundedRectangle(cornerRadius: 14).fill(fill))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(border, lineWidth: style == .glow ? 3 : 2))
        .compositingGroup()
        .shadow(color: style == .glow ? Paper.coral.opacity(pulse ? 0.55 : 0.2) : .black.opacity(0.08),
                radius: style == .glow ? 12 : 5, y: 2)
        .opacity(style == .dimmed ? 0.45 : 1)
    }

    private var fill: Color {
        switch style {
        case .right: Paper.right
        case .wrong: Paper.wrong
        default: held ? Paper.card.mix(with: Paper.ink, by: 0.1) : Paper.card
        }
    }
    private var foreground: Color { style == .right || style == .wrong ? .white : Paper.ink }
    private var border: Color {
        if style == .glow { return Paper.coral }
        return held ? Paper.ink : .white
    }
}

/// Follows the finger on an answer. A SwiftUI Button keeps the press until the finger is well past the
/// next answer, and drag gestures can lag near the bottom of the screen on iOS 27, so this is a UIControl.
private struct PressArea: UIViewRepresentable {
    let live: Bool
    let cardNumber: Int
    let onHold: (Bool) -> Void
    let onSlideOff: () -> Void
    let action: () -> Void

    func makeUIView(context: Context) -> PressControl {
        let control = PressControl()
        control.backgroundColor = .clear
        control.isAccessibilityElement = false
        // One answer at a time: a second finger does nothing while one is held.
        control.isExclusiveTouch = true
        return control
    }

    func updateUIView(_ control: PressControl, context: Context) { control.area = self }

    final class PressControl: UIControl {
        /// How far past the edge still counts. The gap between answers is 12, so touching the next word lets go.
        static let slack: CGFloat = 12
        var area: PressArea?
        private var startedOn: Int?
        private var holding = false

        override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
            guard let area, area.live else { return false }
            startedOn = area.cardNumber
            hold(true)
            return true
        }

        override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
            let on = isOn(touch)
            if on != holding {
                hold(on)
                if !on && stillCounts { area?.onSlideOff() }
            }
            return true
        }

        override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
            let picked = stillCounts && touch.map(isOn) == true
            finish()
            if picked { area?.action() }
        }

        /// The system took the touch away, for a call or a swipe home.
        override func cancelTracking(with event: UIEvent?) { finish() }

        /// The clock can run out, or the next card arrive, while the finger is still down.
        private var stillCounts: Bool { area?.live == true && startedOn == area?.cardNumber }

        private func isOn(_ touch: UITouch) -> Bool {
            bounds.insetBy(dx: -Self.slack, dy: -Self.slack).contains(touch.location(in: self))
        }

        private func hold(_ on: Bool) {
            holding = on
            area?.onHold(on && stillCounts)
        }

        private func finish() {
            hold(false)
            startedOn = nil
        }
    }
}

struct TimerBar: View {
    let start: Date
    let limit: Double?
    let frozenAt: Date?
    @Environment(AppModel.self) private var app

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: frozenAt != nil || limit == nil)) { context in
            let now = frozenAt ?? context.date
            let remaining = limit.map { max(0, 1 - now.timeIntervalSince(start) / $0) } ?? 1
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Paper.ink.opacity(0.08))
                    TimerFill(style: app.equipped(.timer), low: remaining < 0.25)
                        .frame(width: geo.size.width * remaining)
                        .clipShape(Capsule())
                }
            }
        }
    }
}

/// The timer bar's fill, in the equipped style.
struct TimerFill: View {
    let style: String
    let low: Bool
    var body: some View {
        let base = low ? Paper.wrong : Paper.coral
        switch style {
        case "timer.rope":
            // Twisted rope: diagonal strands.
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(low ? Paper.wrong : Color(red: 0.62, green: 0.45, blue: 0.28)))
                var x = -size.height
                while x < size.width {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: size.height)); p.addLine(to: CGPoint(x: x + size.height, y: 0))
                    ctx.stroke(p, with: .color(.white.opacity(0.45)), lineWidth: 2)
                    x += 6
                }
            }
        case "timer.ribbon":
            base.overlay(Rectangle().fill(.white.opacity(0.7)).frame(height: 1.5), alignment: .center)
        case "timer.faixa":
            (low ? Paper.wrong : Color(red: 0.12, green: 0.12, blue: 0.13))
                .overlay(HStack(spacing: 10) { ForEach(0..<40, id: \.self) { _ in Rectangle().fill(.white.opacity(0.18)).frame(width: 1) } })
        case "timer.gold":
            if low { Paper.wrong } else { GoldFoil(cornerRadius: 0) }
        case "timer.castanyes":
            // Roast chestnuts in a paper cone strip.
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(low ? Paper.wrong : Color(red: 0.86, green: 0.74, blue: 0.56)))
                var x = 2.0
                while x < size.width {
                    let r = CGRect(x: x, y: size.height * 0.15, width: size.height * 0.9, height: size.height * 0.7)
                    ctx.fill(Path(ellipseIn: r), with: .color(Color(red: 0.42, green: 0.24, blue: 0.14)))
                    x += size.height * 1.3
                }
            }
        case "timer.llamp":
            // A zigzag bolt down the bar.
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(low ? Paper.wrong : Color(red: 0.98, green: 0.80, blue: 0.20)))
                var p = Path(); p.move(to: CGPoint(x: 0, y: size.height / 2))
                var x = 0.0, up = true
                while x < size.width { x += 7; p.addLine(to: CGPoint(x: x, y: up ? 1 : size.height - 1)); up.toggle() }
                ctx.stroke(p, with: .color(.white.opacity(0.85)), lineWidth: 1.5)
            }
        default:
            base
        }
    }
}

struct WobbleDots: View {
    let wobbles: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<SpeedRun.allowedWobbles, id: \.self) { i in
                Circle()
                    .fill(i < wobbles ? Paper.wrong : Paper.ink.opacity(0.15))
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("\(wobbles) of \(SpeedRun.allowedWobbles) misses"))
    }
}

/// The speed scale: climbs one step with every right answer and has no top.
/// The chip heats from coral to deep red and gets more flames as it climbs.
struct SpeedMeter: View {
    let level: Int
    private var heat: Double { min(1, Double(level) / 25) }
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<min(3, 1 + level / 10), id: \.self) { _ in
                Image(systemName: "flame.fill").font(.caption2)
            }
            Text("Speed \(level)").font(.caption2.weight(.bold).monospacedDigit())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(Capsule().fill(Paper.coral.mix(with: Color(red: 0.45, green: 0.05, blue: 0.08), by: heat)))
        .contentTransition(.numericText())
        .animation(.snappy, value: level)
        .transition(.scale.combined(with: .opacity))
        .accessibilityElement()
        .accessibilityLabel(Text("Speed \(level)"))
        .accessibilityIdentifier("round.speed")
    }
}

/// A lightning answer: a gold flash across the screen and a bolt that pops and fades.
struct LightningFlash: View {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false

    var body: some View {
        ZStack {
            Paper.gold.opacity(on ? 0.22 : 0).ignoresSafeArea()
            Image(systemName: "bolt.fill")
                .font(.system(size: 96, weight: .black))
                .foregroundStyle(Paper.gold)
                .shadow(color: .white, radius: 0, x: 3, y: 3)
                .scaleEffect(on ? 1 : (reduceMotion ? 1 : 0.4))
                .rotationEffect(.degrees(on || reduceMotion ? -8 : -30))
                .opacity(on ? 1 : 0)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { old, new in
            guard new > old else { return }
            withAnimation(.spring(response: 0.18, dampingFraction: 0.55)) { on = true }
            withAnimation(.easeOut(duration: 0.35).delay(0.28)) { on = false }
        }
    }
}

/// 3, 2, 1 before the first card: when carrying on from the last level, or starting from a goal or the library.
struct Countdown: View {
    let done: () -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var n = 3

    var body: some View {
        Text(verbatim: "\(n)")
            .font(.system(size: 120, weight: .heavy, design: .serif).monospacedDigit())
            .foregroundStyle(Paper.coral)
            .contentTransition(reduceMotion ? .opacity : .numericText(countsDown: true))
            .frame(maxWidth: .infinity, minHeight: 260)
            .accessibilityIdentifier("round.countdown")
            .sensoryFeedback(trigger: n) { (_: Int, _: Int) -> SensoryFeedback? in
                app.profile.hapticsOn ? .impact(weight: .light) : nil
            }
            .task {
                for next in [2, 1] {
                    try? await Task.sleep(for: .milliseconds(650))
                    withAnimation(.snappy) { n = next }
                }
                try? await Task.sleep(for: .milliseconds(650))
                if !Task.isCancelled { done() }
            }
    }
}

struct SpeedRunIntro: View {
    let level: Int
    let steady: Bool
    let start: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("Speed run").font(.system(.largeTitle, design: .serif).weight(.bold)).foregroundStyle(Paper.ink)
            Text("30 cards. Each right answer adds a casteller. Miss four and the tower falls.")
                .fixedSize(horizontal: false, vertical: true)
                .font(.body).multilineTextAlignment(.center).foregroundStyle(Paper.softInk)
            if steady {
                Text("Steady: a little more time on every card.").font(.callout).foregroundStyle(Paper.softInk)
            }
            Text("Coins can help. Congela stops the clock. Rebobina takes a miss back.")
                .fixedSize(horizontal: false, vertical: true)
                .font(.callout).multilineTextAlignment(.center).foregroundStyle(Paper.softInk)
            PaperButton(title: "Start", action: start)
                .accessibilityIdentifier("speedrun.start")
        }
        .padding(24)
        .paperCut()
    }
}

struct CaigutBanner: View {
    var body: some View {
        Text(verbatim: "Caigut")
            .font(.system(size: 44, weight: .heavy, design: .serif))
            .foregroundStyle(.white)
            .padding(.horizontal, 32).padding(.vertical, 14)
            .background(Rectangle().fill(Paper.wrong))
            .overlay(Rectangle().stroke(.white, lineWidth: 4))
            .rotationEffect(.degrees(-4))
            .compositingGroup()
            .shadow(radius: 10, y: 4)
            .accessibilityLabel(Text("Caigut. The tower fell."))
    }
}

/// Congela and Rebobina: a small paper pill with the price in coins.
struct PowerUpButton: View {
    let power: PowerUp
    let enabled: Bool
    let action: () -> Void
    @Environment(AppModel.self) private var app
    private var price: Int { app.price(power) }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if power == .congela {
                    CongelaBadge(size: 30)
                } else {
                    Image(systemName: "arrow.uturn.backward").font(.subheadline.weight(.bold))
                    Text(verbatim: "Rebobina").font(.subheadline.weight(.bold))
                }
                Circle().fill(Paper.gold).frame(width: 10, height: 10)
                Text(verbatim: "\(price)").font(.caption.weight(.bold).monospacedDigit())
            }
            .foregroundStyle(Paper.ink)
            .padding(.horizontal, power == .congela ? 7 : 16)
            .frame(minHeight: 44)
            .background(Capsule().fill(Paper.card))
            .overlay(Capsule().stroke(Paper.ink.opacity(0.12), lineWidth: 1))
            .compositingGroup()
            .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
        .accessibilityLabel(Text(power == .congela ? "Congela: stop the clock for \(price) coins"
                                                   : "Rebobina: take the miss back for \(price) coins"))
    }
}

/// The Congela badge: a cut-paper ice block with a stopwatch frozen inside.
struct CongelaBadge: View {
    var size: CGFloat = 28

    var body: some View {
        Canvas { ctx, canvas in
            let s = canvas.width / 100
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x * s, y: y * s, width: w * s, height: h * s) }
            let navy = Color(red: 0.12, green: 0.31, blue: 0.45)

            // Ice block, tilted, with a white die-cut edge.
            var block = ctx
            block.translateBy(x: 50 * s, y: 52 * s); block.rotate(by: .degrees(-8)); block.translateBy(x: -50 * s, y: -52 * s)
            let cube = Path(roundedRect: r(12, 14, 76, 76), cornerRadius: 18 * s)
            block.drawLayer { l in
                l.addFilter(.shadow(color: .black.opacity(0.22), radius: 1.5 * s, x: 0, y: 1.5 * s))
                l.fill(cube, with: .linearGradient(Gradient(colors: [Color(red: 0.89, green: 0.96, blue: 1), Color(red: 0.37, green: 0.66, blue: 0.86)]),
                                                     startPoint: pt(50, 14), endPoint: pt(50, 90)))
                l.stroke(cube, with: .color(.white), lineWidth: 4 * s)
            }
            var glint = Path()
            glint.move(to: pt(18, 40)); glint.addQuadCurve(to: pt(38, 20), control: pt(18, 20))
            glint.addLine(to: pt(70, 20)); glint.addQuadCurve(to: pt(40, 28), control: pt(60, 26))
            glint.addQuadCurve(to: pt(18, 40), control: pt(24, 30))
            block.fill(glint, with: .color(.white.opacity(0.55)))
            var cracks = Path()
            cracks.move(to: pt(78, 70)); cracks.addLine(to: pt(84, 60))
            cracks.move(to: pt(74, 80)); cracks.addLine(to: pt(82, 74))
            block.stroke(cracks, with: .color(navy.opacity(0.45)), style: StrokeStyle(lineWidth: 2 * s, lineCap: .round))

            // The stopwatch, stopped at twelve.
            var watch = ctx
            watch.translateBy(x: 50 * s, y: 56 * s); watch.rotate(by: .degrees(-8)); watch.translateBy(x: -50 * s, y: -56 * s)
            watch.fill(Path(roundedRect: r(45, 25, 10, 7), cornerRadius: 2 * s), with: .color(navy))
            var button = watch
            button.translateBy(x: 67 * s, y: 35 * s); button.rotate(by: .degrees(40)); button.translateBy(x: -67 * s, y: -35 * s)
            button.fill(Path(roundedRect: r(64, 33, 7, 5), cornerRadius: 1.5 * s), with: .color(navy))
            let face = Path(ellipseIn: r(28, 36, 44, 44))
            watch.fill(face, with: .color(Color(red: 0.97, green: 0.99, blue: 1)))
            watch.stroke(face, with: .color(navy), lineWidth: 5 * s)
            var ticks = Path()
            ticks.move(to: pt(50, 40)); ticks.addLine(to: pt(50, 43))
            ticks.move(to: pt(68, 58)); ticks.addLine(to: pt(65, 58))
            ticks.move(to: pt(50, 76)); ticks.addLine(to: pt(50, 73))
            ticks.move(to: pt(32, 58)); ticks.addLine(to: pt(35, 58))
            watch.stroke(ticks, with: .color(navy), style: StrokeStyle(lineWidth: 2.5 * s, lineCap: .round))
            var hand = Path(); hand.move(to: pt(50, 58)); hand.addLine(to: pt(50, 42))
            watch.stroke(hand, with: .color(Paper.coral), style: StrokeStyle(lineWidth: 4 * s, lineCap: .round))
            watch.fill(Path(ellipseIn: r(46.5, 54.5, 7, 7)), with: .color(navy))

            // A frost sparkle on the corner.
            var star = Path()
            star.move(to: pt(80, 18))
            for (x, y) in [(82, 23), (87, 25), (82, 27), (80, 32), (78, 27), (73, 25), (78, 23)] { star.addLine(to: pt(CGFloat(x), CGFloat(y))) }
            star.closeSubpath()
            ctx.fill(star, with: .color(.white))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
