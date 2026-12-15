import SwiftUI
import Game

/// The morning rush, full screen: customers at the counter with their tickets, the oven with two loaves,
/// and the board where you spell the dough from torn paper scraps.
struct FornadaView: View {
    @Environment(AppModel.self) private var app
    @Bindable var model: FornadaModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shift: RushShift { model.shift }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            clock
            counter
            oven
            board
        }
        .background(Color(red: 0.91, green: 0.86, blue: 0.77).ignoresSafeArea())
        .foregroundStyle(Paper.ink)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
        .sensoryFeedback(.impact(weight: .light), trigger: model.tapTick) { _, _ in app.profile.hapticsOn }
        .sensoryFeedback(.error, trigger: model.wrongTick) { _, _ in app.profile.hapticsOn }
        .sensoryFeedback(.impact(weight: .medium), trigger: model.readyTick) { _, _ in app.profile.hapticsOn }
        .sensoryFeedback(.success, trigger: model.servedTick) { _, _ in app.profile.hapticsOn }
    }

    // MARK: Top

    private var topBar: some View {
        HStack {
            Button { model.close() } label: {
                Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("End the shift"))
            .accessibilityIdentifier("forn.close")
            Spacer()
            Text(verbatim: "El torn del matí")
                .font(.system(.title3, design: .serif).weight(.heavy))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            HStack(spacing: 6) {
                CoinDot(size: 16)
                Text(verbatim: "+\(shift.coins)").contentTransition(.numericText())
            }
            .font(.subheadline.weight(.bold).monospacedDigit())
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(Paper.card))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(shift.coins) coins this shift"))
            .accessibilityIdentifier("forn.coins")
        }
        .padding(.horizontal, 8)
    }

    /// The shift clock: two minutes, red for the last rush.
    private var clock: some View {
        let left = shift.timeLeft / MorningRush.shiftSeconds
        return GeometryReader { g in
            Capsule().fill(.black.opacity(0.08))
                .overlay(alignment: .leading) {
                    Capsule().fill(shift.inRush ? Paper.coral : Paper.gold).frame(width: g.size.width * left)
                }
        }
        .frame(height: 8)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .accessibilityElement()
        .accessibilityLabel(Text("\(Int(shift.timeLeft)) seconds left"))
    }

    // MARK: Counter

    /// Up to three customers, each with an order ticket and a patience bar.
    private var counter: some View {
        let orders = shift.orders
        return VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<MorningRush.maxCustomers, id: \.self) { i in
                    if orders.indices.contains(i) {
                        customer(orders[i], place: i)
                            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                              removal: .move(edge: .leading).combined(with: .opacity)))
                    } else {
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
            }
            .animation(.spring(duration: 0.35), value: orders.map(\.id))
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .frame(height: 196, alignment: .bottom)
            // The counter top.
            Rectangle().fill(Bakery.wood).frame(height: 12)
                .overlay(Rectangle().stroke(.white, lineWidth: 2))
        }
        .background(Color(red: 0.93, green: 0.84, blue: 0.67))
    }

    private func customer(_ o: RushShift.Order, place: Int) -> some View {
        let picked = shift.selected?.order == o.id
        let gone = o.leaving != nil
        return VStack(spacing: 4) {
            Button { model.select(order: o.id) } label: {
                ticket(o, picked: picked)
            }
            .buttonStyle(.plain)
            .disabled(gone)
            .accessibilityIdentifier("forn.ticket.\(place)")
            ZStack(alignment: .top) {
                Casteller(shirt: Self.shirts[o.id % Self.shirts.count], index: 300 + o.id)
                    .frame(width: 34, height: 80)
                if let line = model.said[o.id] {
                    Text(verbatim: line)
                        .font(.caption.weight(.bold))
                        .fixedSize()
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Capsule().fill(Paper.card))
                        .shadow(color: .black.opacity(0.15), radius: 1, x: 0, y: 1)
                        .offset(y: -6)
                        .transition(.opacity)
                }
            }
            .frame(height: 80)
        }
        .frame(maxWidth: .infinity)
        .opacity(gone ? 0.5 : 1)
        .offset(y: o.leaving == .served && !reduceMotion ? -6 : 0)
        .animation(.easeOut(duration: 0.3), value: gone)
    }

    static let shirts: [Color] = [Paper.coral, Paper.sky, Paper.gold, Paper.right, Color(red: 0.55, green: 0.36, blue: 0.55),
                                  Color(red: 0.79, green: 0.48, blue: 0.23)]

    private func ticket(_ o: RushShift.Order, picked: Bool) -> some View {
        VStack(spacing: 3) {
            Text(o.kind == .delivery ? "Delivery" : o.kind == .pair ? "Order of 2" : o.kind == .regular ? "Regular" : "Order")
                .font(.caption2.weight(.bold))
                .foregroundStyle(o.kind == .one ? Paper.softInk : Paper.coral)
            ForEach(Array(o.words.enumerated()), id: \.offset) { wi, w in
                let current = picked && shift.selected?.word == wi
                Group {
                    if let clue = w.word.clue {
                        Text(verbatim: clue).font(.system(.caption, design: .serif).weight(.bold).italic())
                    } else {
                        Text(verbatim: w.word.english).font(.subheadline.weight(.heavy))
                    }
                }
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .strikethrough(w.state != .todo)
                .foregroundStyle(current ? Paper.coral : w.state != .todo ? Paper.softInk : Paper.ink)
                .onTapGesture { model.select(order: o.id, word: wi) }
            }
            // Patience.
            GeometryReader { g in
                Capsule().fill(.black.opacity(0.1))
                    .overlay(alignment: .leading) {
                        Capsule().fill(o.share < 0.3 ? Paper.coral : Paper.right).frame(width: g.size.width * o.share)
                    }
            }
            .frame(height: 5)
            .opacity(shift.pace.noClock ? 0 : 1)
        }
        .padding(.horizontal, 6).padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 6).fill(Paper.card))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(picked ? Paper.coral : .white, lineWidth: picked ? 3 : 2))
        .shadow(color: .black.opacity(0.15), radius: 0, x: 0, y: 2)
        .rotationEffect(.degrees(o.id.isMultiple(of: 2) ? 1.2 : -1.2))
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Spell this order"))
    }

    // MARK: Oven

    /// Two loaves bake at once. A bell rings and "Llest!" shows when one is ready to take out.
    private var oven: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(0..<MorningRush.ovenSlots, id: \.self) { slot in
                    ovenSlot(slot)
                }
            }
            .padding(.horizontal, 10).padding(.top, 18).padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 60, bottomLeadingRadius: 6, bottomTrailingRadius: 6, topTrailingRadius: 60)
                    .fill(Bakery.mouth)
                    .overlay(alignment: .bottom) {
                        Ellipse().fill(Bakery.flame.opacity(0.45)).frame(height: 20).blur(radius: 8).offset(y: -2)
                    }
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 60, bottomLeadingRadius: 6, bottomTrailingRadius: 6, topTrailingRadius: 60))
            )
            .padding(8)
            .background(UnevenRoundedRectangle(topLeadingRadius: 66, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 66)
                .fill(Bakery.brick))
            .overlay(UnevenRoundedRectangle(topLeadingRadius: 66, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 66)
                .stroke(.white, lineWidth: 3))
            .overlay {
                // A puff of steam when a clean spelling opens the door.
                Ellipse().fill(.white.opacity(0.5)).blur(radius: 10)
                    .keyframeAnimator(initialValue: 0.0, trigger: model.steamTick) { v, k in
                        v.opacity(k).offset(y: -20 * k)
                    } keyframes: { _ in
                        KeyframeTrack { CubicKeyframe(0.9, duration: 0.15); CubicKeyframe(0, duration: 0.8) }
                    }
                    .allowsHitTesting(false)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Waiting").font(.caption.weight(.bold)).foregroundStyle(Paper.card.opacity(0.8))
                if shift.proving.isEmpty {
                    Text(verbatim: "–").font(.caption).foregroundStyle(Paper.card.opacity(0.6))
                }
                ForEach(Array(shift.proving.enumerated()), id: \.offset) { _, d in
                    if let w = shift.order(d.order)?.words[d.word] {
                        Text(verbatim: w.word.units.joined())
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Bakery.flour))
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(width: 78, alignment: .leading)
            .padding(.vertical, 8)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(height: 128)
        .background(Color(red: 0.18, green: 0.36, blue: 0.28))
    }

    private func ovenSlot(_ slot: Int) -> some View {
        let b = shift.oven[slot]
        let loaf = b?.loaf
        let ready = loaf == .golden
        let late = loaf == .dark
        let smoking = (b?.progress ?? 0) > 0.92
        return Button { model.pull(slot: slot) } label: {
            VStack(spacing: 2) {
                ZStack(alignment: .top) {
                    if let loaf {
                        LoafView(loaf: loaf, width: 74)
                            .keyframeAnimator(initialValue: 1.0, trigger: model.readySlot == slot ? model.readyTick : 0) { v, k in
                                v.scaleEffect(k)
                            } keyframes: { _ in
                                KeyframeTrack { SpringKeyframe(1.2, duration: 0.15); SpringKeyframe(1, duration: 0.3) }
                            }
                            .phaseAnimator([0.0, -2, 2, 0], trigger: smoking ? Int((b?.progress ?? 0) * 40) : 0) { v, x in
                                v.offset(x: smoking && !reduceMotion ? x : 0)
                            }
                            .padding(.top, 12)
                    }
                    if ready || late {
                        Text(ready ? "Llest!" : "Ara!")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(ready ? Paper.ink : .white)
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(ready ? Paper.gold : Paper.coral))
                            .overlay(Capsule().stroke(.white, lineWidth: 1.5))
                            .accessibilityIdentifier("forn.ready.\(slot)")
                    }
                }
                .frame(height: 64)
                if let b, let w = shift.order(b.order)?.words[b.word] {
                    Text(verbatim: w.word.units.joined())
                        .font(.caption2.weight(.bold)).foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(.black.opacity(0.4)))
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .disabled(b == nil)
        .accessibilityLabel(Text(b == nil ? "Empty" : ready ? "Ready, take it out" : late ? "Going dark, take it out" : "Baking"))
        .accessibilityIdentifier("forn.oven.\(slot)")
    }

    // MARK: Board

    private var board: some View {
        VStack(spacing: 0) {
            prompt
            slots
            scraps
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(BagPaper().ignoresSafeArea(edges: .bottom))
    }

    private var prompt: some View {
        VStack(spacing: 3) {
            if let a = model.answer {
                Text("It's \(a)").font(.system(.title2, design: .serif).weight(.heavy)).foregroundStyle(Paper.coral)
            } else if let w = shift.selectedWord {
                Text(w.byClue ? "A regular's clue, spell it in Catalan" : "Spell it in Catalan")
                    .font(.caption.weight(.semibold)).foregroundStyle(Paper.softInk)
                Text(verbatim: w.word.clue ?? w.word.english)
                    .font(.system(w.byClue ? .title3 : .title, design: .serif).weight(.heavy))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .lineLimit(2)
                    .accessibilityIdentifier("forn.english")
                Text(verbatim: model.hintShown ? w.word.hint : " ")
                    .font(.callout.weight(.medium)).foregroundStyle(Paper.softInk)
                    .accessibilityIdentifier("forn.hint")
                if app.launch.uiTesting {
                    Text(verbatim: w.word.units.joined(separator: "|")).font(.system(size: 1)).opacity(0.02)
                        .accessibilityIdentifier("forn.answer")
                }
            } else {
                Text("Tap a ticket to shape its dough")
                    .font(.headline).foregroundStyle(Paper.softInk)
            }
        }
        .padding(.top, 22)
        .padding(.horizontal, 16)
        .frame(minHeight: 92)
    }

    private var slots: some View {
        let w = shift.selectedWord?.word
        let n = w?.units.count ?? 0
        return HStack(spacing: 5) {
            ForEach(0..<n, id: \.self) { i in
                let letter = shift.slots.indices.contains(i) ? shift.slots[i].map { w!.tiles[$0] } : nil
                let bad = model.bad.contains(i)
                let next = letter == nil && (0..<i).allSatisfy { shift.slots.indices.contains($0) && shift.slots[$0] != nil }
                Button { model.untap(slot: i) } label: {
                    Text(verbatim: letter ?? "")
                        .font(.system(size: n > 9 ? 22 : 27, weight: .bold, design: .rounded))
                        .frame(maxWidth: 42, minHeight: 50)
                        .frame(maxWidth: .infinity)
                        .background {
                            if letter != nil {
                                TornScrap(seed: i + 31).fill(Paper.card)
                                    .shadow(color: .black.opacity(0.18), radius: 0, x: 2, y: 3)
                            } else {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 5)
                                        .fill(bad ? Color(red: 0.95, green: 0.79, blue: 0.76) : .clear)
                                    RoundedRectangle(cornerRadius: 5)
                                        .strokeBorder(next ? Paper.coral : Bakery.crustDeep.opacity(0.7),
                                                      style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                                }
                            }
                        }
                }
                .buttonStyle(.plain)
                .disabled(letter == nil)
                .accessibilityLabel(Text(letter.map { "Slot \(i + 1), \($0)" } ?? "Slot \(i + 1), empty"))
                .accessibilityIdentifier("forn.slot.\(i)")
            }
        }
        .animation(.spring(duration: 0.18), value: shift.slots)
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private var scraps: some View {
        let w = shift.selectedWord?.word
        let key = shift.selected.map { $0.order * 10 + $0.word } ?? 0
        return ZStack(alignment: .topTrailing) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 54, maximum: 62), spacing: 8)], spacing: 10) {
                ForEach(Array((w?.tiles ?? []).enumerated()), id: \.offset) { i, t in
                    let used = shift.isUsed(i)
                    Button { model.tap(tile: i) } label: {
                        Text(verbatim: t)
                            .font(.system(size: t.count > 1 ? 22 : 30, weight: .bold, design: .rounded))
                            .foregroundStyle(Paper.ink)
                            .frame(width: 54, height: 60)
                            .background(TornScrap(seed: i * 7 + key * 13).fill(Bakery.scrap)
                                .shadow(color: .black.opacity(0.22), radius: 0, x: 2, y: 3))
                            .rotationEffect(.degrees(Double((i * 37 + key * 11) % 15) - 7))
                    }
                    .buttonStyle(ScrapPress())
                    .opacity(used ? 0 : 1)
                    .scaleEffect(used ? 0.4 : 1)
                    .disabled(used || model.answer != nil)
                    .accessibilityHidden(used)
                    .accessibilityLabel(Text(verbatim: t))
                    .accessibilityIdentifier("forn.scrap.\(i)")
                }
            }
            .animation(.spring(duration: 0.2), value: shift.slots)
            .padding(.horizontal, 14)
            .padding(.top, 30)
            .padding(.bottom, 12)
            if w != nil {
                Button { model.pista() } label: {
                    Text("Pista").font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Paper.card))
                        .shadow(color: .black.opacity(0.15), radius: 0, x: 1, y: 2)
                }
                .buttonStyle(.plain)
                .disabled(model.hintShown)
                .opacity(model.hintShown ? 0.45 : 1)
                .padding(.trailing, 14)
                .accessibilityHint(Text("Shows how it sounds. The word then counts as hard."))
                .accessibilityIdentifier("forn.pista")
            }
        }
    }
}

/// The scrap squashes a little under the thumb.
private struct ScrapPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Kraft bag paper with a torn top edge.
private struct BagPaper: View {
    var body: some View {
        TornTop().fill(Bakery.kraft)
            .shadow(color: .black.opacity(0.12), radius: 0, x: 0, y: -5)
    }
}

private struct TornTop: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + 6))
        let steps = 22
        for i in 1...steps {
            let x = r.minX + r.width * Double(i) / Double(steps)
            let y = r.minY + (i.isMultiple(of: 2) ? 0 : 9) + Double((i * 7) % 5)
            p.addLine(to: CGPoint(x: x, y: y))
        }
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

