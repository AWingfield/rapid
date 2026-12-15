import SwiftUI
import UIKit
import Game

/// Alternate home screen icons. Dusk (2A) is the main one; the rest are earned.
enum AppIcon {
    static func name(_ id: String) -> String? {
        switch id {
        case "icon.night": "AppIcon-Night"
        case "icon.poster": "AppIcon-Poster"
        case "icon.stack": "AppIcon-Stack"
        case "icon.card": "AppIcon-Card"
        case "icon.speed": "AppIcon-Speed"
        default: nil
        }
    }

    /// The small picture shown in Trophies.
    static func preview(_ id: String) -> String {
        "IconPreview-" + (name(id)?.replacingOccurrences(of: "AppIcon-", with: "") ?? "Dusk")
    }

    @MainActor static func set(_ id: String) {
        let app = UIApplication.shared
        guard app.supportsAlternateIcons, app.alternateIconName != name(id) else { return }
        app.setAlternateIconName(name(id)) { _ in }
    }
}

/// A placeholder swatch for a cosmetic until the final cut-paper art lands.
struct CosmeticSwatch: View {
    let cosmetic: Cosmetic
    /// Gold items shine. Off in long scrolling lists, where many shining tiles make scrolling stutter.
    var shine = true

    static func shirtColour(_ id: String) -> Color {
        guard let c = Catalogue.byId[id], c.slot == .shirt else { return Paper.coral }
        return CosmeticSwatch(cosmetic: c).colour
    }

    var colour: Color {
        switch cosmetic.id {
        case "shirt.coral": Paper.coral
        case "shirt.blau": Paper.shirt
        case "shirt.verd": Color(red: 0.25, green: 0.50, blue: 0.33)
        case "shirt.granat": Color(red: 0.50, green: 0.13, blue: 0.20)
        case "shirt.groc": Color(red: 0.90, green: 0.73, blue: 0.20)
        case "shirt.lila": Color(red: 0.52, green: 0.38, blue: 0.66)
        case "shirt.taronja": Color(red: 0.92, green: 0.52, blue: 0.20)
        case "shirt.mar": Color(red: 0.12, green: 0.40, blue: 0.55)
        case "finish.kraft": Paper.kraft
        case "finish.risograf": Color(red: 0.96, green: 0.36, blue: 0.55)
        case "finish.origami": Color(red: 0.88, green: 0.88, blue: 0.86)
        case "finish.linograbat": Paper.ink
        case "finish.cianotip": Color(red: 0.10, green: 0.28, blue: 0.62)
        case "finish.diccionari": Color(red: 0.95, green: 0.92, blue: 0.80)
        case "finish.trencadis": Color(red: 0.20, green: 0.55, blue: 0.62)
        case "trophy.carregat": Paper.gold
        case "shirt.negre": Color(red: 0.16, green: 0.16, blue: 0.18)
        case "shirt.rosa": Color(red: 0.90, green: 0.55, blue: 0.65)
        case "shirt.turquesa": Color(red: 0.18, green: 0.62, blue: 0.62)
        case "shirt.ratlles": Color(red: 0.20, green: 0.30, blue: 0.55)
        case "shirt.quadres": Color(red: 0.62, green: 0.18, blue: 0.20)
        case "timer.faixa": Color(red: 0.12, green: 0.12, blue: 0.13)
        case "timer.gold", "finish.paor", "shirt.orpur": Paper.gold
        case "banner.garlands": Color(red: 0.36, green: 0.60, blue: 0.42)
        case "banner.fanalets": Color(red: 0.90, green: 0.48, blue: 0.24)
        case "finish.diari": Color(red: 0.86, green: 0.85, blue: 0.80)
        case "finish.aquarella": Color(red: 0.55, green: 0.70, blue: 0.85)
        case "finish.marbrejat": Color(red: 0.42, green: 0.36, blue: 0.58)
        case "shirt.estiu": Color(red: 0.94, green: 0.62, blue: 0.40)
        case "shirt.blanc": Color(red: 0.93, green: 0.92, blue: 0.88)
        case "shirt.cel": Color(red: 0.52, green: 0.72, blue: 0.88)
        case "banner.estels": Color(red: 0.16, green: 0.20, blue: 0.36)
        case "banner.roses": Color(red: 0.78, green: 0.16, blue: 0.22)
        case "banner.gracia": Color(red: 0.52, green: 0.38, blue: 0.66)
        case "banner.llums": Color(red: 0.24, green: 0.22, blue: 0.30)
        case "timer.castanyes": Color(red: 0.48, green: 0.28, blue: 0.16)
        case "timer.llamp": Color(red: 0.96, green: 0.76, blue: 0.16)
        case "finish.flors": Color(red: 0.96, green: 0.70, blue: 0.78)
        case "finish.fulles": Color(red: 0.86, green: 0.50, blue: 0.22)
        case "finish.mots": Color(red: 0.90, green: 0.89, blue: 0.84)
        case "finish.apedacat": Color(red: 0.70, green: 0.62, blue: 0.52)
        default: Paper.card
        }
    }

    var symbol: String {
        switch cosmetic.slot {
        case .shirt: "tshirt.fill"
        case .finish: "doc.richtext.fill"
        case .timer: "timer"
        case .banner:
            switch cosmetic.id {
            case "trophy.carregat": "trophy.fill"
            case "banner.none": "circle.slash"
            case "banner.estels": "star.fill"
            case "banner.roses": "camera.macro"
            case "banner.llums": "lightbulb.fill"
            default: "rectangle.3.group.fill"
            }
        case .placa: "building.2.fill"
        case .icon: "app.fill"
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if cosmetic.slot == .icon {
                    // The icon itself.
                    Image(AppIcon.preview(cosmetic.id)).resizable().scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: geo.size.width * 0.22, style: .continuous))
                    RoundedRectangle(cornerRadius: geo.size.width * 0.22, style: .continuous).stroke(.white, lineWidth: 3)
                } else if cosmetic.slot == .placa {
                    // A little window onto the scene.
                    Plaça(banner: "banner.none", scene: cosmetic.id)
                        .frame(width: geo.size.width * 3, height: geo.size.height * 2.2)
                        .scaleEffect(1 / 2.2, anchor: .center)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipShape(RoundedRectangle(cornerRadius: geo.size.width * 0.18))
                    RoundedRectangle(cornerRadius: geo.size.width * 0.18).stroke(.white, lineWidth: 3)
                } else {
                RoundedRectangle(cornerRadius: geo.size.width * 0.18).fill(colour)
                if cosmetic.id == "shirt.orpur" || cosmetic.id == "finish.paor" || cosmetic.id == "timer.gold" {
                    // Gold foil with a slow shine.
                    GoldFoil(cornerRadius: geo.size.width * 0.18, shine: shine)
                }
                if cosmetic.id == "shirt.ratlles" {
                    HStack(spacing: geo.size.width * 0.08) {
                        ForEach(0..<6, id: \.self) { _ in Rectangle().fill(.white.opacity(0.35)) }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: geo.size.width * 0.18))
                }
                RoundedRectangle(cornerRadius: geo.size.width * 0.18).stroke(cosmetic.rarity == .mythic ? Paper.gold : .white,
                                                                               lineWidth: cosmetic.rarity == .mythic ? 4 : 3)
                Image(systemName: symbol).font(.system(size: geo.size.width * 0.38))
                    .foregroundStyle(colour == Paper.card || colour == Paper.gold || cosmetic.id == "shirt.blanc" || cosmetic.id == "finish.mots" ? Paper.ink : .white)
                }
            }
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
        .accessibilityLabel(Text(verbatim: cosmetic.name))
    }
}

/// The kraft wrapper torn back as far as the progress goes.
struct KraftPeek: View {
    let item: AlmostYours
    /// Peel the paper back slowly when the card appears.
    var animated = true

    var body: some View {
        KraftParcel(cosmetic: item.cosmetic, peeled: item.progress, animated: animated)
            .accessibilityElement()
            .accessibilityLabel(Text("\(item.cosmetic.name), \(item.have) of \(item.need)"))
    }
}

/// A cosmetic wrapped in kraft paper and twine. The paper peels up from the bottom,
/// curling as it goes, to show `peeled` of what's inside (1 = unwrapped).
struct KraftParcel: View {
    let cosmetic: Cosmetic
    let peeled: Double
    var animated = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let corner = w * 0.18
            let edge = h * (1 - shown)          // where the paper ends
            let curl = max(6, h * 0.11) * (shown > 0.01 && shown < 0.99 ? 1 : 0)
            ZStack(alignment: .top) {
                CosmeticSwatch(cosmetic: cosmetic)
                // The wrap: kraft with fibres, crossed twine, a torn bottom edge.
                ZStack {
                    LinearGradient(colors: [Paper.kraft.opacity(0.92), Paper.kraft, Color(red: 0.70, green: 0.57, blue: 0.41)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Canvas { ctx, size in
                        // Paper fibres.
                        var g = SplitMix(seed: 7)
                        for _ in 0..<60 {
                            let x = Double(g.next() % 1000) / 1000 * size.width
                            let y = Double(g.next() % 1000) / 1000 * size.height
                            let l = 4 + Double(g.next() % 10)
                            var p = Path(); p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x + l, y: y + l * 0.3))
                            ctx.stroke(p, with: .color(.black.opacity(0.06)), lineWidth: 1)
                        }
                    }
                    // Twine.
                    Rectangle().fill(Color(red: 0.93, green: 0.88, blue: 0.78)).frame(width: max(2, w * 0.035))
                    Rectangle().fill(Color(red: 0.93, green: 0.88, blue: 0.78)).frame(height: max(2, w * 0.035))
                        .offset(y: -h * 0.12)
                }
                .frame(width: w, height: h)
                .mask(alignment: .top) { TornEdge(depth: max(3, h * 0.03)).frame(height: max(0, edge)) }
                // The curl: the peeled paper rolled up just under the torn edge.
                Capsule()
                    .fill(LinearGradient(colors: [Color(red: 0.89, green: 0.80, blue: 0.66), Paper.kraft, Color(red: 0.58, green: 0.46, blue: 0.32)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: w * 0.98, height: curl)
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
                    .offset(y: max(0, edge - curl * 0.55))
                    .opacity(curl > 0 ? 1 : 0)
            }
            .clipShape(RoundedRectangle(cornerRadius: corner))
            .overlay(RoundedRectangle(cornerRadius: corner).stroke(.white, lineWidth: max(2, w * 0.03)))
            .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
        }
        .onAppear {
            guard animated && !reduceMotion else { shown = peeled; return }
            shown = max(0, peeled - 0.35)
            withAnimation(.easeInOut(duration: 1.6).delay(0.35)) { shown = peeled }
        }
        .onChange(of: peeled) { _, new in withAnimation(.easeInOut(duration: 1.2)) { shown = new } }
    }
}

/// A rectangle with a ragged, torn bottom edge.
struct TornEdge: Shape {
    var depth: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: .zero)
        p.addLine(to: CGPoint(x: r.maxX, y: 0))
        p.addLine(to: CGPoint(x: r.maxX, y: max(0, r.maxY - depth)))
        let steps = 14
        var g = SplitMix(seed: 3)
        for i in stride(from: steps, through: 0, by: -1) {
            let x = r.maxX * CGFloat(i) / CGFloat(steps)
            let y = r.maxY - (i % 2 == 0 ? depth : 0) * (0.6 + CGFloat(g.next() % 40) / 100)
            p.addLine(to: CGPoint(x: x, y: max(0, y)))
        }
        p.closeSubpath()
        return p
    }
}

/// Tiny fixed-seed random numbers so paper texture looks the same every time.
struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// Shimmering gold for the gold items.
struct GoldFoil: View {
    let cornerRadius: CGFloat
    var shine = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !shine)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) / 3
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(LinearGradient(stops: [
                    .init(color: Color(red: 0.72, green: 0.50, blue: 0.10), location: 0),
                    .init(color: Color(red: 1.0, green: 0.90, blue: 0.55), location: max(0.01, min(0.98, t))),
                    .init(color: Color(red: 0.80, green: 0.58, blue: 0.14), location: 1),
                ], startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }
}

/// Punch cards, badges, trophies and cosmetics in one place.
struct TrophyRoomView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var shopping: Cosmetic?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    HStack {
                        HStack(spacing: 8) {
                            Circle().fill(LinearGradient(colors: [Color(red: 0.95, green: 0.85, blue: 0.54), Color(red: 0.79, green: 0.54, blue: 0.07)],
                                                         startPoint: .top, endPoint: .bottom))
                                .overlay(Circle().stroke(.white, lineWidth: 2))
                                .frame(width: 22, height: 22)
                            Text("\(app.profile.coins) coins")
                        }
                            .font(.title3.weight(.bold).monospacedDigit())
                            .accessibilityLabel(Text("\(app.profile.coins) coins"))
                        Spacer()
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Today's goals").font(.title3.weight(.bold))
                        ForEach(app.todaysGoals, id: \.goalId) { g in
                            HStack {
                                Image(systemName: g.done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(g.done ? Paper.right : Paper.softInk)
                                Text(verbatim: g.kind?.title ?? g.goalId)
                                Spacer()
                                Text("\(min(g.progress, g.target)) / \(g.target)").monospacedDigit().foregroundStyle(Paper.softInk)
                            }
                            .accessibilityElement(children: .combine)
                        }
                        Text("20 coins each").font(.footnote).foregroundStyle(Paper.softInk)
                    }
                    .padding(16).paperCut()

                    Text("Punch cards").font(.title3.weight(.bold))
                    ForEach(Track.allCases.filter(\.inV1), id: \.self) { t in
                        let m = app.milestones[t]
                        let holes = m?.holesPunched ?? 0
                        VStack(alignment: .trailing, spacing: 6) {
                            PunchCardView(track: t, punched: t == .secret && holes == 0 ? 0 : holes)
                            if holes == 10 { ShareButton(subject: .badge(t)) }
                            else if holes > 0, t != .secret { ShareButton(subject: .punch(Punch(track: t, hole: holes))) }
                        }
                    }

                    Text("Your colla").font(.title3.weight(.bold))
                    ForEach([Slot.icon, .placa, .shirt, .finish, .banner, .timer], id: \.self) { slot in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(slot.title).font(.headline)
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 12) {
                                    ForEach(Catalogue.all.filter { $0.slot == slot && $0.id != "trophy.carregat" }) { c in
                                        CosmeticTile(cosmetic: c) { shopping = $0 }
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }

                    if app.owned.contains("trophy.carregat") || app.owned.contains("finish.trencadis") {
                        Text("Summit").font(.title3.weight(.bold))
                        HStack(spacing: 16) {
                            if app.owned.contains("trophy.carregat") { ShareButton(subject: .summit("Carregat")) }
                            if app.owned.contains("finish.trencadis") { ShareButton(subject: .summit("Descarregat")) }
                        }
                    }
                }
                .padding(20)
            }
            .background(Paper.background)
            .foregroundStyle(Paper.ink)
            .navigationTitle("Trophies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("trophies.done")
                }
            }
        }
        .tint(Paper.ink)
        .fullScreenCover(item: $shopping) { PurchaseView(cosmetic: $0) }
        .onAppear { app.clearInbox() }
    }
}

private struct CosmeticTile: View {
    @Environment(AppModel.self) private var app
    let cosmetic: Cosmetic
    var shop: (Cosmetic) -> Void = { _ in }

    var body: some View {
        let owned = app.owned.contains(cosmetic.id)
        let on = app.equipped(cosmetic.slot) == cosmetic.id
        Button {
            if owned { app.equip(cosmetic.id) } else if Catalogue.price(cosmetic.id) != nil { shop(cosmetic) }
        } label: {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    CosmeticSwatch(cosmetic: cosmetic, shine: false).frame(width: 72, height: 72)
                        .opacity(owned ? 1 : 0.35)
                    if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Paper.right).background(Circle().fill(.white)).offset(x: 6, y: -6) }
                }
                Text(verbatim: cosmetic.name).font(.caption.weight(.semibold)).lineLimit(1)
                Text(caption(owned: owned)).font(.caption2).foregroundStyle(Paper.softInk).lineLimit(1)
            }
            .frame(width: 86)
        }
        .buttonStyle(.plain)
        .disabled(!owned && Catalogue.price(cosmetic.id) == nil)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(on ? "On" : caption(owned: owned)))
        .accessibilityIdentifier("cosmetic.\(cosmetic.id)")
    }

    func caption(owned: Bool) -> LocalizedStringKey {
        if owned { return "Owned" }
        switch cosmetic.rule {
        case .coins(let p): return "\(p.formatted()) coins"
        case .hole(let t, let h): return LocalizedStringKey("\(t.name) \(t.holes[h - 1])")
        case .carregat: return "Clear level 57"
        case .descarregat: return "Every word fresh"
        case .festival(let f): return LocalizedStringKey(f.name)
        case .starter: return "Owned"
        }
    }
}

extension Slot {
    var title: LocalizedStringKey {
        switch self {
        case .shirt: "Shirts"; case .finish: "Paper"; case .timer: "Timer bar"; case .banner: "Banners"
        case .placa: "Plaça"; case .icon: "App icon"
        }
    }
}

/// Buying a cosmetic with coins: the wrapped parcel, the price, then the big moment.
/// The paper tears off, coins tick down, confetti, a heavy thud and a chime.
struct PurchaseView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let cosmetic: Cosmetic
    @State private var bought = false
    @State private var shake = 0
    @State private var coinsShown = 0

    private var price: Int { Catalogue.price(cosmetic.id) ?? 0 }
    private var mythic: Bool { cosmetic.rarity == .mythic }
    private static let cream = Color(red: 1.0, green: 0.93, blue: 0.74)
    private static let night = Color(red: 0.13, green: 0.16, blue: 0.24)
    private var canAfford: Bool { app.profile.coins >= price }

    var body: some View {
        ZStack {
            if cosmetic.rarity == .mythic { ShareBackdrop(gold: true).ignoresSafeArea() }
            else { Paper.background.ignoresSafeArea() }
            VStack(spacing: 22) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(Text("Close"))
                    .accessibilityIdentifier("purchase.close")
                    Spacer()
                    HStack(spacing: 8) {
                        Circle().fill(LinearGradient(colors: [Color(red: 0.95, green: 0.85, blue: 0.54), Color(red: 0.79, green: 0.54, blue: 0.07)],
                                                     startPoint: .top, endPoint: .bottom))
                            .overlay(Circle().stroke(.white, lineWidth: 2)).frame(width: 22, height: 22)
                        Text(verbatim: coinsShown.formatted()).contentTransition(.numericText(countsDown: true))
                    }
                    .font(.headline.monospacedDigit())
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("\(coinsShown) coins"))
                }
                Spacer()
                Text(bought ? "Yours" : rarityLabel)
                    .font(.system(size: bought ? 44 : 18, weight: .heavy, design: .serif))
                    .tracking(bought ? 0 : 4)
                    .foregroundStyle(mythic ? Self.cream : (bought ? Paper.ink : Paper.softInk))
                    .padding(.horizontal, mythic && !bought ? 14 : 0).padding(.vertical, mythic && !bought ? 8 : 0)
                    .background {
                        // On the night sky a dark paper strip keeps the label readable over the rays and rooftops.
                        if mythic && !bought { RoundedRectangle(cornerRadius: 6).fill(Self.night.opacity(0.85)) }
                    }
                    .compositingGroup()
                    .shadow(color: .black.opacity(mythic ? 0.45 : 0), radius: 2, x: 0, y: 1)
                    .contentTransition(.opacity)
                KraftParcel(cosmetic: cosmetic, peeled: bought ? 1 : 0, animated: false)
                    .frame(width: 210, height: 210)
                    .scaleEffect(bought && !reduceMotion ? 1.08 : 1)
                    .keyframeAnimator(initialValue: 0.0, trigger: shake) { v, x in v.rotationEffect(.degrees(reduceMotion ? 0 : x)) } keyframes: { _ in
                        KeyframeTrack {
                            LinearKeyframe(-6, duration: 0.06); LinearKeyframe(6, duration: 0.08)
                            LinearKeyframe(-4, duration: 0.08); LinearKeyframe(0, duration: 0.1)
                        }
                    }
                Text(verbatim: cosmetic.name).font(.title2.weight(.bold))
                Spacer()
                if bought {
                    PaperButton(title: cosmetic.slot == .shirt ? "Wear it" : "Use it") { app.equip(cosmetic.id); dismiss() }
                        .accessibilityIdentifier("purchase.wear")
                    PaperButton(title: "Done", prominent: false) { dismiss() }
                } else if canAfford {
                    PaperButton(title: "Buy for \(price.formatted()) coins") { buy() }
                        .accessibilityIdentifier("purchase.buy")
                } else {
                    Text("\((price - app.profile.coins).formatted()) more coins to go")
                        .font(.headline).foregroundStyle(mythic ? Self.cream.opacity(0.9) : Paper.softInk)
                        .frame(minHeight: 52)
                }
            }
            .foregroundStyle(mythic ? .white : Paper.ink)
            .padding(24)
            if bought && !reduceMotion { Confetti().allowsHitTesting(false).ignoresSafeArea() }
        }
        .sensoryFeedback(trigger: shake) { (_: Int, _: Int) -> SensoryFeedback? in app.profile.hapticsOn ? .impact(weight: .medium) : nil }
        .sensoryFeedback(trigger: bought) { (_: Bool, new: Bool) -> SensoryFeedback? in new && app.profile.hapticsOn ? .impact(weight: .heavy, intensity: 1) : nil }
        .onAppear { coinsShown = app.profile.coins }
    }

    private var rarityLabel: LocalizedStringKey {
        switch cosmetic.rarity {
        case .mythic: "THE ONE NOBODY GETS"
        case .legendary: "LEGENDARY"
        case .rare: "RARE"
        case .common: "NEW"
        }
    }

    private func buy() {
        guard app.buy(cosmetic.id) else { return }
        Task { @MainActor in
            // A little shake as you tear in, then it opens.
            shake += 1
            try? await Task.sleep(for: .milliseconds(320))
            shake += 1
            try? await Task.sleep(for: .milliseconds(320))
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { bought = true }
            Sound.shared.play(.cleared, enabled: app.profile.soundOn)
            withAnimation(.easeOut(duration: 0.9)) { coinsShown = app.profile.coins }
        }
    }
}
