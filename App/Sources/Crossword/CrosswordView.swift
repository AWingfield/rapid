import SwiftUI
import Engine
import Game

/// A crossword, full screen: the grid on paper, the clue, three hints and our own paper keyboard.
/// No clock. Closing it saves it.
struct CrosswordView: View {
    @Environment(AppModel.self) private var app
    @Bindable var model: CrosswordModel
    @FocusState private var focused: Bool

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 10) {
                topBar
                board(side: min(geo.size.width - 24, geo.size.height * 0.48))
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
        .onAppear { focused = true }
        .sensoryFeedback(trigger: model.solvedTick) { _, _ in app.profile.hapticsOn ? .success : nil }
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
        HStack(spacing: 6) {
            HintButton(title: "Check", detail: "Free", enabled: !model.play.state[model.active].done) {
                _ = model.check()
            }
            .accessibilityIdentifier("xw.check")
            HintButton(title: "Show letter",
                       detail: model.play.nextLetterCost == 0
                           ? LocalizedStringKey("^[\(model.play.freeLetters) free](inflect: true) left")
                           : LocalizedStringKey("\(CrosswordPlay.letterCost) coins"),
                       enabled: model.canShowLetter) { model.showLetter() }
                .accessibilityIdentifier("xw.letter")
            if model.hasCatalanClues {
                HintButton(title: "Show English", detail: "\(CrosswordPlay.englishCost) coins", enabled: model.canShowEnglish) {
                    model.showEnglish()
                }
                .accessibilityIdentifier("xw.english.hint")
            }
            HintButton(title: "Show word", detail: "\(CrosswordPlay.wordCost) coins", enabled: model.canShowWord) {
                model.showWord()
            }
            .accessibilityIdentifier("xw.word")
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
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
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: model.spoken(cell)))
        .accessibilityAddTraits(cell == model.cell ? .isSelected : [])
        .accessibilityIdentifier("xw.cell.\(cell.row).\(cell.col)")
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

private struct HintButton: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(title).font(.footnote.weight(.heavy))
                Text(detail).font(.caption2.weight(.semibold)).opacity(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(Paper.ink)
            .background(RoundedRectangle(cornerRadius: 10).fill(Paper.kraft))
            .compositingGroup()
            .shadow(color: Color(red: 0.65, green: 0.53, blue: 0.35), radius: 0, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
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
