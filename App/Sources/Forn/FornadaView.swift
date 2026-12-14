import SwiftUI
import Game

/// One batch, full screen: the English on top, empty slots, the oven, and a pile of torn scraps.
/// Fill every slot, then it bakes. Wrong letters glow red and pop back out.
struct FornadaView: View {
    @Environment(AppModel.self) private var app
    @Bindable var model: FornadaModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            topBar
            LoafShelf(loaves: (0..<model.batch.words.count).map { model.batch.results.indices.contains($0) ? model.batch.results[$0] : nil },
                      loafWidth: 34)
                .padding(.horizontal, 14)
                .animation(.spring(duration: 0.4), value: model.batch.results.count)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(model.batch.results.count) of \(model.batch.words.count) baked"))
                .accessibilityIdentifier("forn.shelf")
            clock
            prompt
            slots
            oven
            scraps
        }
        .background(Color(red: 0.91, green: 0.86, blue: 0.77).ignoresSafeArea())
        .foregroundStyle(Paper.ink)
        .sensoryFeedback(.impact(weight: .light), trigger: model.tapTick) { _, _ in app.profile.hapticsOn }
        .sensoryFeedback(.error, trigger: model.wrongTick) { _, _ in app.profile.hapticsOn }
        .sensoryFeedback(.success, trigger: model.loafTick) { _, _ in app.profile.hapticsOn }
    }

    // MARK: Top

    private var topBar: some View {
        HStack {
            Button { model.close() } label: {
                Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("Close and save"))
            .accessibilityIdentifier("forn.close")
            Spacer()
            Text(verbatim: "Fornada")
                .font(.system(.title3, design: .serif).weight(.heavy))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            HStack(spacing: 6) {
                CoinDot(size: 16)
                Text(verbatim: "+\(model.batch.coins)").contentTransition(.numericText())
            }
            .font(.subheadline.weight(.bold).monospacedDigit())
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(Paper.card))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(model.batch.coins) coins this batch"))
        }
        .padding(.horizontal, 8)
    }

    /// The soft clock: beat it on a clean word for a Ràpid coin. Nothing happens when it runs out.
    private var clock: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: model.baking)) { t in
            let left = min(1, max(0, 1 - t.date.timeIntervalSince(model.batch.wordStartedAt) / model.batch.target))
            GeometryReader { g in
                Capsule().fill(.black.opacity(0.08))
                    .clipShape(Capsule())
                    .overlay(alignment: .leading) {
                        Capsule().fill(left > 0 ? Paper.right : Paper.kraft).frame(width: g.size.width * left)
                    }
            }
        }
        .frame(height: 8)
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .accessibilityHidden(true)
    }

    private var prompt: some View {
        VStack(spacing: 4) {
            if let w = model.word {
                HStack(spacing: 6) {
                    Text(verbatim: w.english)
                    if w.especial {
                        Image(systemName: "star.fill").foregroundStyle(Paper.gold)
                            .accessibilityLabel(Text("Especial"))
                    }
                }
                .font(.system(.title, design: .serif).weight(.heavy))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .lineLimit(2)
                .accessibilityIdentifier("forn.english")
                Text(verbatim: model.hintShown ? w.hint : " ")
                    .font(.callout.weight(.medium)).foregroundStyle(Paper.softInk)
                    .accessibilityIdentifier("forn.hint")
                if app.launch.uiTesting {
                    Text(verbatim: w.units.joined(separator: "|")).font(.system(size: 1)).opacity(0.02)
                        .accessibilityIdentifier("forn.answer")
                }
            }
        }
        .padding(.top, 14)
        .padding(.horizontal, 16)
        .frame(minHeight: 70)
    }

    // MARK: Slots

    private var slots: some View {
        let n = model.word?.units.count ?? 0
        let esp = model.word?.especial == true
        return HStack(spacing: 5) {
            ForEach(0..<n, id: \.self) { i in
                let letter = model.letter(slot: i)
                let bad = model.bad.contains(i)
                let next = letter == nil && (0..<i).allSatisfy { model.letter(slot: $0) != nil }
                Button { model.untap(slot: i) } label: {
                    Text(verbatim: letter ?? "")
                        .font(.system(size: n > 9 ? 22 : 27, weight: .bold, design: .rounded))
                        .frame(maxWidth: 42, minHeight: 50)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(bad || (model.burntAnswer != nil) ? Paper.wrong : Paper.ink)
                        .background {
                            if letter != nil {
                                TornScrap(seed: i + 31).fill(bad ? Color(red: 0.95, green: 0.79, blue: 0.76) : Paper.card)
                                    .shadow(color: .black.opacity(0.18), radius: 0, x: 2, y: 3)
                            } else {
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(next ? Paper.coral : (esp ? Paper.gold : Bakery.crustDeep.opacity(0.7)),
                                                  style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                            }
                        }
                        .scaleEffect(bad && !reduceMotion ? 1.06 : 1)
                }
                .buttonStyle(.plain)
                .disabled(letter == nil || model.baking)
                .accessibilityLabel(Text(letter.map { "Slot \(i + 1), \($0)" } ?? "Slot \(i + 1), empty"))
                .accessibilityIdentifier("forn.slot.\(i)")
            }
        }
        .animation(.spring(duration: 0.18), value: model.batch.slots)
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    // MARK: Oven

    private var oven: some View {
        ZStack(alignment: .bottom) {
            OvenView(heat: model.batch.heat)
                .frame(width: 240, height: 140)
                .padding(.bottom, 30)
                .animation(.easeInOut(duration: 0.4), value: model.batch.heat)
            if model.batch.heat > 1 {
                Text("Forn calent +\(model.batch.heat - 1)")
                    .font(.subheadline.weight(.heavy)).foregroundStyle(Paper.coral)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(Paper.card))
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 6)
                    .accessibilityIdentifier("forn.heat")
            }
            FreshLoaf(loaf: model.lastLoaf, tick: model.loafTick, fast: model.lastFast)
                .padding(.bottom, 30)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .clipped()
        .padding(.top, 8)
    }

    // MARK: Scraps

    private var scraps: some View {
        let w = model.word
        return ZStack(alignment: .topTrailing) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 54, maximum: 62), spacing: 8)], spacing: 10) {
                ForEach(Array((w?.tiles ?? []).enumerated()), id: \.offset) { i, t in
                    let used = model.batch.isUsed(i)
                    Button { model.tap(tile: i) } label: {
                        Text(verbatim: t)
                            .font(.system(size: t.count > 1 ? 22 : 30, weight: .bold, design: .rounded))
                            .foregroundStyle(Paper.ink)
                            .frame(width: 54, height: 60)
                            .background(TornScrap(seed: i * 7 + (model.batch.index + 1) * 13).fill(Bakery.scrap)
                                .shadow(color: .black.opacity(0.22), radius: 0, x: 2, y: 3))
                            .rotationEffect(.degrees(Double((i * 37 + model.batch.index * 11) % 15) - 7))
                    }
                    .buttonStyle(ScrapPress())
                    .opacity(used ? 0 : 1)
                    .scaleEffect(used ? 0.4 : 1)
                    .disabled(used || model.baking)
                    .accessibilityHidden(used)
                    .accessibilityLabel(Text(verbatim: t))
                    .accessibilityIdentifier("forn.scrap.\(i)")
                }
            }
            .animation(.spring(duration: 0.2), value: model.batch.slots)
            .padding(.horizontal, 14)
            .padding(.top, 30)
            .padding(.bottom, 12)
            Button { model.pista() } label: {
                Text("Pista").font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Paper.card))
                    .shadow(color: .black.opacity(0.15), radius: 0, x: 1, y: 2)
            }
            .buttonStyle(.plain)
            .disabled(model.hintShown || model.baking)
            .opacity(model.hintShown ? 0.45 : 1)
            .padding(.trailing, 14)
            .offset(y: -22)
            .accessibilityHint(Text("Shows how it sounds. The word then counts as hard."))
            .accessibilityIdentifier("forn.pista")
        }
        .frame(maxWidth: .infinity, minHeight: 190)
        .background(BagPaper().ignoresSafeArea(edges: .bottom))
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

/// The loaf just out of the oven: rises, then flies up to the shelf.
private struct FreshLoaf: View {
    let loaf: Loaf?
    let tick: Int
    let fast: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let loaf, tick > 0 {
                LoafView(loaf: loaf, width: 120)
                    .keyframeAnimator(initialValue: Pop(), trigger: tick) { v, p in
                        v.scaleEffect(p.scale).offset(y: p.y).opacity(p.opacity)
                    } keyframes: { _ in
                        KeyframeTrack(\.scale) {
                            CubicKeyframe(0.6, duration: 0.01); SpringKeyframe(1.05, duration: 0.3); CubicKeyframe(1, duration: 0.3)
                            CubicKeyframe(0.3, duration: 0.4)
                        }
                        KeyframeTrack(\.y) {
                            CubicKeyframe(20, duration: 0.01); CubicKeyframe(-10, duration: 0.3); CubicKeyframe(-10, duration: 0.3)
                            CubicKeyframe(reduceMotion ? -10 : -260, duration: 0.4)
                        }
                        KeyframeTrack(\.opacity) {
                            CubicKeyframe(1, duration: 0.3); CubicKeyframe(1, duration: 0.4); CubicKeyframe(0, duration: 0.31)
                        }
                    }
                    .id(tick)
                if fast {
                    Text(verbatim: "Ràpid +1").font(.headline.weight(.heavy)).foregroundStyle(Paper.right)
                        .keyframeAnimator(initialValue: Pop(scale: 1, y: 0, opacity: 0), trigger: tick) { v, p in
                            v.offset(y: p.y - 70).opacity(p.opacity)
                        } keyframes: { _ in
                            KeyframeTrack(\.opacity) { CubicKeyframe(1, duration: 0.2); CubicKeyframe(1, duration: 0.5); CubicKeyframe(0, duration: 0.3) }
                            KeyframeTrack(\.y) { CubicKeyframe(0, duration: 0.01); CubicKeyframe(-30, duration: 1) }
                        }
                        .id("fast\(tick)")
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    struct Pop { var scale = 0.0; var y = 0.0; var opacity = 0.0 }
}
