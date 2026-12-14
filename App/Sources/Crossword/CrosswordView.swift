import SwiftUI
import Engine
import Game

/// A crossword, full screen: the grid on paper, a clock racing a target, the clue, the hints and our own paper keyboard.
/// Closing it saves it and stops the clock.
struct CrosswordView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable var model: CrosswordModel
    @FocusState private var focused: Bool

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 10) {
                topBar
                if model.play.timed { CrosswordClock(model: model) }
                board(side: min(geo.size.width - 24, geo.size.height * 0.46))
                clueCard
                hints
                Spacer(minLength: 0)
                keyboard
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
        .background(Paper.background.ignoresSafeArea())
        .foregroundStyle(Paper.ink)
        // A hardware keyboard types too.
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(phases: .down) { press in
            if press.key == .delete { model.delete(); return .handled }
            if press.key == .leftArrow || press.key == .upArrow { model.moveClue(by: -1); return .handled }
            if press.key == .rightArrow || press.key == .downArrow || press.key == .tab { model.moveClue(by: 1); return .handled }
            guard let ch = press.characters.uppercased().first, ch.isLetter else { return .ignored }
            model.type(ch)
            return .handled
        }
        .onAppear { focused = true; model.resumeClock() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.resumeClock() } else { model.pauseClock() }
        }
        .sensoryFeedback(trigger: model.solvedTick) { _, _ in app.profile.hapticsOn ? .success : nil }
        .sensoryFeedback(trigger: model.finaleTick) { _, _ in app.profile.hapticsOn ? .impact(weight: .heavy) : nil }
        .overlay {
            if model.finale {
                CrosswordFinale(model: model, reduceMotion: reduceMotion)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.finale)
    }

    private var keyboard: PaperKeyboard {
        let m = model
        let accent: (() -> Void)? = m.play.expert ? { m.accent() } : nil
        return PaperKeyboard(type: { m.type($0) }, delete: { m.delete() }, accent: accent)
    }

    // MARK: Top

    private var topBar: some View {
        HStack {
            Button { model.close() } label: {
                Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("Close and save"))
            .accessibilityIdentifier("xw.close")
            Spacer()
            VStack(spacing: 0) {
                Text(verbatim: model.play.puzzle.daily.map { "El diari, \(DiariView.shortDate($0))" }
                     ?? "\(model.size.name) \(model.size.side) × \(model.size.side)")
                    .font(.system(.title3, design: .serif).weight(.heavy))
                    .accessibilityIdentifier("xw.title")
                if model.play.expert {
                    Text("Expert").font(.caption.weight(.heavy)).foregroundStyle(Paper.coral)
                        .accessibilityIdentifier("xw.expert")
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer()
            HStack(spacing: 6) {
                CoinDot(size: 16)
                Text(verbatim: model.coins.formatted()).contentTransition(.numericText())
            }
            .font(.subheadline.weight(.bold).monospacedDigit())
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(Paper.card))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("\(model.coins) coins"))
            .accessibilityIdentifier("xw.coins")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    // MARK: Grid

    private func board(side: CGFloat) -> some View {
        let n = model.size.side
        let gap: CGFloat = n > 11 ? 2 : 3
        let cell = (side - 16 - gap * CGFloat(n - 1)) / CGFloat(n)
        return VStack(spacing: gap) {
            ForEach(0..<n, id: \.self) { r in
                HStack(spacing: gap) {
                    ForEach(0..<n, id: \.self) { c in
                        CrosswordSquare(model: model, cell: GridCell(r, c), size: cell)
                    }
                }
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(red: 0.94, green: 0.89, blue: 0.81)))
        .frame(width: side, height: side)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Crossword grid"))
    }

    // MARK: Clue

    private var clueCard: some View {
        let w = model.word
        let done = model.play.state[model.active].done
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button { model.moveClue(by: -1) } label: {
                    Image(systemName: "chevron.left").frame(width: 36, height: 44)
                }
                .accessibilityLabel(Text("Previous clue"))
                .accessibilityIdentifier("xw.prev")
                Text(verbatim: model.clueTitle(w))
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 8).fill(done ? Paper.right : Paper.coral))
                    .fixedSize()
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: w.shownClue)
                        .font(.headline)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .accessibilityIdentifier("xw.clue")
                    if w.inCatalan && model.play.state[model.active].englishShown {
                        Text(verbatim: w.clue).font(.footnote.weight(.semibold)).foregroundStyle(Paper.softInk)
                            .accessibilityIdentifier("xw.english")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button { model.moveClue(by: 1) } label: {
                    Image(systemName: "chevron.right").frame(width: 36, height: 44)
                }
                .accessibilityLabel(Text("Next clue"))
                .accessibilityIdentifier("xw.next")
            }
            if let note = model.note {
                Text(verbatim: note).font(.footnote.weight(.semibold)).foregroundStyle(Paper.softInk)
                    .padding(.leading, 44)
                    .accessibilityIdentifier("xw.note")
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 4)
        .frame(minHeight: 62)
        .paperCut(corner: 12)
        .accessibilityElement(children: .contain)
    }

    // MARK: Hints

    private var hints: some View {
        let open = !model.play.state[model.active].done
        return HStack(spacing: 8) {
            HintTile(icon: "checkmark", title: "Check", badge: nil, spoken: "Check, free", enabled: open) {
                _ = model.check()
            }
            .accessibilityIdentifier("xw.check")
            HintTile(icon: "character.cursor.ibeam", title: "Letter",
                     badge: model.play.nextLetterCost == 0 ? .free(model.play.freeLetters) : .coins(CrosswordPlay.letterCost),
                     spoken: model.play.nextLetterCost == 0 ? "Show a letter, \(model.play.freeLetters) free left"
                                                           : "Show a letter, \(CrosswordPlay.letterCost) coins",
                     enabled: model.canShowLetter) { model.showLetter() }
                .accessibilityIdentifier("xw.letter")
            if model.hasCatalanClues {
                HintTile(icon: "globe", title: "English", badge: .coins(CrosswordPlay.englishCost),
                         spoken: "Show the English, \(CrosswordPlay.englishCost) coins", enabled: model.canShowEnglish) {
                    model.showEnglish()
                }
                .accessibilityIdentifier("xw.english.hint")
            }
            HintTile(icon: "eye", title: "Word", badge: .coins(CrosswordPlay.wordCost),
                     spoken: "Show the word, \(CrosswordPlay.wordCost) coins", enabled: model.canShowWord) {
                model.showWord()
            }
            .accessibilityIdentifier("xw.word")
        }
        .padding(.top, 4)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// The clock: time so far, and a strip filling towards the target with a lightning mark for Llampec.
private struct CrosswordClock: View {
    let model: CrosswordModel

    var body: some View {
        let target = Double(model.play.targetSeconds)
        let llampec = Double(CrosswordPace.llampecSeconds(target: model.play.targetSeconds))
        TimelineView(.periodic(from: .now, by: 1)) { tl in
            let t = model.elapsed(at: tl.date)
            let pace = CrosswordPace.pace(seconds: t, target: Int(target))
            let colour: Color = switch pace { case .llampec: Paper.gold; case .rapid: Paper.kraft; case .steady: Paper.softInk.opacity(0.5) }
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: pace == .llampec ? "bolt.fill" : "stopwatch")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(pace == .steady ? Paper.softInk : Paper.coral)
                    Text(verbatim: CrosswordPace.clock(t))
                        .font(.subheadline.weight(.heavy).monospacedDigit())
                        .contentTransition(.numericText())
                }
                .frame(minWidth: 62, alignment: .leading)
                GeometryReader { g in
                    let w = g.size.width
                    ZStack(alignment: .leading) {
                        Capsule().fill(Paper.ink.opacity(0.08))
                        Capsule().fill(colour).frame(width: max(6, w * min(1, t / target)))
                            .animation(.linear(duration: 1), value: t)
                        // Llampec's line.
                        Rectangle().fill(Paper.ink.opacity(0.35)).frame(width: 2, height: 12)
                            .offset(x: w * llampec / target - 1)
                    }
                    .frame(height: 8)
                    .frame(maxHeight: .infinity)
                }
                .frame(height: 14)
                Text(verbatim: CrosswordPace.clock(target))
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(Paper.softInk)
            }
            .padding(.horizontal, 6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Time \(CrosswordPace.clock(t)). Target \(CrosswordPace.clock(target))."))
            .accessibilityIdentifier("xw.clock")
        }
    }
}

/// The last word is in: confetti and a big Fet stamp with the time and any speed medal. Tap to skip.
private struct CrosswordFinale: View {
    let model: CrosswordModel
    let reduceMotion: Bool
    @State private var landed = false
    @State private var medal = false

    var body: some View {
        let play = model.play
        ZStack {
            Paper.ink.opacity(landed ? 0.18 : 0).ignoresSafeArea()
            if !reduceMotion { Confetti().allowsHitTesting(false).ignoresSafeArea() }
            VStack(spacing: 10) {
                Text(verbatim: "Fet!")
                    .font(.system(size: 76, weight: .heavy, design: .serif))
                    .foregroundStyle(Paper.coral)
                    .padding(.horizontal, 26).padding(.vertical, 2)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Paper.coral, lineWidth: 6))
                    .rotationEffect(.degrees(-8))
                if play.timed {
                    HStack(spacing: 8) {
                        Image(systemName: "stopwatch")
                        Text(verbatim: CrosswordPace.clock(play.seconds)).monospacedDigit()
                    }
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(Paper.ink)
                    if play.pace != .steady {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill")
                            Text(verbatim: play.pace.name)
                        }
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(Paper.ink)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(Capsule().fill(Paper.gold))
                        .overlay(Capsule().stroke(.white, lineWidth: 3))
                        .rotationEffect(.degrees(medal ? 4 : 30))
                        .scaleEffect(medal ? 1 : 2.4)
                        .opacity(medal ? 1 : 0)
                        .accessibilityIdentifier("xw.medal")
                    }
                }
            }
            .padding(28)
            .background(RoundedRectangle(cornerRadius: 20).fill(Paper.card).shadow(color: .black.opacity(0.2), radius: 0, x: 3, y: 5))
            .scaleEffect(landed || reduceMotion ? 1 : 2.2)
            .opacity(landed || reduceMotion ? 1 : 0)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("xw.finale")
        }
        .contentShape(Rectangle())
        .onTapGesture { model.finishNow() }
        .accessibilityAction { model.finishNow() }
        .onAppear {
            withAnimation(.spring(duration: 0.4, bounce: 0.35).delay(0.55)) { landed = true }
            withAnimation(.spring(duration: 0.45, bounce: 0.5).delay(1.1)) { medal = true }
        }
    }
}

/// One square of the grid.
private struct CrosswordSquare: View {
    let model: CrosswordModel
    let cell: GridCell
    let size: CGFloat

    var body: some View {
        if model.play.puzzle.solution[cell] == nil {
            Color.clear.frame(width: size, height: size)
                .accessibilityHidden(true)
        } else {
            square
        }
    }

    private var fill: Color {
        if model.play.isWrong(cell) { return Color(red: 0.96, green: 0.81, blue: 0.79) }
        if cell == model.cell { return Color(red: 0.98, green: 0.89, blue: 0.65) }
        if model.isInActiveWord(cell) { return Color(red: 0.99, green: 0.95, blue: 0.82) }
        if model.isWordDone(at: cell) { return Color(red: 0.84, green: 0.93, blue: 0.85) }
        return Paper.card
    }

    private var square: some View {
        let letter = model.play.letter(at: cell)
        let tilt = Double(((cell.row * 7 + cell.col * 13) % 5) - 2) * 0.6
        return Button { model.select(cell) } label: {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: max(2, size * 0.12)).fill(fill)
                    .shadow(color: Color(red: 0.85, green: 0.8, blue: 0.72), radius: 0, x: 1, y: 1.5)
                if let n = model.play.puzzle.number(at: cell) {
                    Text(verbatim: "\(n)")
                        .font(.system(size: max(7, size * 0.26), weight: .heavy, design: .rounded))
                        .foregroundStyle(Paper.softInk)
                        .padding(.leading, size * 0.08).padding(.top, size * 0.02)
                }
                StampLetter(letter: letter, stamp: model.stamped.contains(cell), tick: model.solvedTick, size: size,
                            colour: model.play.isGiven(cell) ? Paper.coral : Paper.ink)
                    .frame(width: size, height: size)
            }
            .frame(width: size, height: size)
            .rotationEffect(.degrees(tilt))
            .modifier(Ripple(tick: model.finaleTick, delay: Double(cell.row + cell.col) * 0.045, size: size))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: model.spoken(cell)))
        .accessibilityAddTraits(cell == model.cell ? .isSelected : [])
        .accessibilityIdentifier("xw.cell.\(cell.row).\(cell.col)")
    }
}

/// The finale: every square hops in turn, corner to corner.
private struct Ripple: ViewModifier {
    let tick: Int
    let delay: Double
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.keyframeAnimator(initialValue: 0.0, trigger: tick) { v, y in
                v.offset(y: y).scaleEffect(1 - y / size * 0.4)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(0, duration: max(0.01, delay))
                    SpringKeyframe(-size * 0.4, duration: 0.14)
                    SpringKeyframe(0, duration: 0.5, spring: .bouncy)
                }
            }
        }
    }
}

/// A letter that lands with a small stamp when its word comes right and its accent drops in.
private struct StampLetter: View {
    let letter: String
    let stamp: Bool
    let tick: Int
    let size: CGFloat
    let colour: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(verbatim: letter)
            .font(.system(size: size * 0.6, weight: .heavy, design: .rounded))
            .foregroundStyle(colour)
            .minimumScaleFactor(0.5)
            .keyframeAnimator(initialValue: 1.0, trigger: tick) { v, s in
                v.scaleEffect(stamp && !reduceMotion ? s : 1)
                    .rotationEffect(.degrees(stamp && !reduceMotion ? (s - 1) * -20 : 0))
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(1.6, duration: 0.01)
                    SpringKeyframe(1.0, duration: 0.45, spring: .bouncy)
                }
            }
    }
}

/// One hint: an icon, a one-word label and, in the corner, what it costs.
private struct HintTile: View {
    enum Badge { case coins(Int), free(Int) }
    let icon: String
    let title: LocalizedStringKey
    let badge: Badge?
    let spoken: LocalizedStringKey
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: 17, weight: .heavy))
                Text(title).font(.caption.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(Paper.ink)
            .background(RoundedRectangle(cornerRadius: 10).fill(Paper.kraft))
            .compositingGroup()
            .shadow(color: Color(red: 0.65, green: 0.53, blue: 0.35), radius: 0, x: 0, y: 3)
            .overlay(alignment: .topTrailing) {
                if let badge { tag(badge).offset(x: 4, y: -7) }
            }
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
        .accessibilityLabel(Text(spoken))
    }

    @ViewBuilder private func tag(_ b: Badge) -> some View {
        switch b {
        case .coins(let n):
            HStack(spacing: 2) {
                CoinDot(size: 10)
                Text(verbatim: "\(n)")
            }
            .font(.system(size: 11, weight: .heavy, design: .rounded).monospacedDigit())
            .foregroundStyle(Paper.ink)
            .padding(.horizontal, 5).padding(.vertical, 2)
            .background(Capsule().fill(Paper.card))
            .overlay(Capsule().stroke(Paper.kraft, lineWidth: 1))
        case .free(let n):
            Text("\(n) free")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Capsule().fill(Paper.right))
        }
    }
}

/// Our own keyboard: big paper keys and a Ç. No autocorrect, no suggestions.
struct PaperKeyboard: View {
    let type: (Character) -> Void
    let delete: () -> Void
    /// Expert only: the accent key.
    var accent: (() -> Void)?

    var body: some View {
        VStack(spacing: 6) {
            ForEach(Array(CrosswordLetters.keyboardRows.enumerated()), id: \.offset) { i, row in
                HStack(spacing: 4) {
                    ForEach(row, id: \.self) { k in
                        key(Text(verbatim: String(k)), id: String(k), accent: k == "Ç") { type(k) }
                    }
                    if i == 2, let accent {
                        key(Text(verbatim: "´ `"), id: "accent", accent: true, wide: true) { accent() }
                            .accessibilityLabel(Text("Accent"))
                    }
                    if i == 2 {
                        key(Text(Image(systemName: "delete.left")), id: "delete", wide: true) { delete() }
                            .accessibilityLabel(Text("Delete"))
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func key(_ label: Text, id: String, accent: Bool = false, wide: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            label
                .font(.system(size: 19, weight: .heavy, design: .rounded))
                .foregroundStyle(Paper.ink)
                .frame(maxWidth: wide ? 58 : 36, minHeight: 46)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 7).fill(accent ? Color(red: 0.91, green: 0.83, blue: 0.94) : Paper.card))
                .compositingGroup()
                .shadow(color: Color(red: 0.85, green: 0.8, blue: 0.72), radius: 0, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: wide ? 58 : 36)
        .accessibilityIdentifier("xw.key.\(id)")
    }
}

/// The gold coin used in headers.
struct CoinDot: View {
    var size: CGFloat = 16
    var body: some View {
        Circle().fill(LinearGradient(colors: [Color(red: 0.95, green: 0.85, blue: 0.54), Color(red: 0.79, green: 0.54, blue: 0.07)],
                                     startPoint: .top, endPoint: .bottom))
            .overlay(Circle().stroke(.white, lineWidth: 1.5)).frame(width: size, height: size)
    }
}
