import SwiftUI
import Game

/// A placeholder swatch for a cosmetic until the final cut-paper art lands.
struct CosmeticSwatch: View {
    let cosmetic: Cosmetic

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
            default: "rectangle.3.group.fill"
            }
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: geo.size.width * 0.18).fill(colour)
                RoundedRectangle(cornerRadius: geo.size.width * 0.18).stroke(.white, lineWidth: 3)
                Image(systemName: symbol).font(.system(size: geo.size.width * 0.38))
                    .foregroundStyle(colour == Paper.card || colour == Paper.gold ? Paper.ink : .white)
            }
        }
        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
        .accessibilityLabel(Text(verbatim: cosmetic.name))
    }
}

/// The kraft wrapper torn back as far as the progress goes.
struct KraftPeek: View {
    let item: AlmostYours

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                CosmeticSwatch(cosmetic: item.cosmetic)
                Rectangle().fill(Paper.kraft)
                    .overlay(Rectangle().fill(.black.opacity(0.06)).frame(height: 2), alignment: .bottom)
                    .frame(height: geo.size.height * (1 - item.progress))
                    .clipShape(RoundedRectangle(cornerRadius: geo.size.width * 0.18))
            }
        }
        .accessibilityLabel(Text("\(item.cosmetic.name), \(item.have) of \(item.need)"))
    }
}

/// Punch cards, badges, trophies and cosmetics in one place.
struct TrophyRoomView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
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
                        Text("Today").font(.title3.weight(.bold))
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
                    ForEach(Slot.allCases, id: \.self) { slot in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(slot.title).font(.headline)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(Catalogue.all.filter { $0.slot == slot && $0.id != "trophy.carregat" }) { c in
                                        CosmeticTile(cosmetic: c)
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
        .onAppear { app.clearInbox() }
    }
}

private struct CosmeticTile: View {
    @Environment(AppModel.self) private var app
    let cosmetic: Cosmetic

    var body: some View {
        let owned = app.owned.contains(cosmetic.id)
        let on = app.equipped(cosmetic.slot) == cosmetic.id
        Button {
            if owned { app.equip(cosmetic.id) } else { _ = app.buy(cosmetic.id) }
        } label: {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    CosmeticSwatch(cosmetic: cosmetic).frame(width: 72, height: 72)
                        .opacity(owned ? 1 : 0.35)
                    if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Paper.right).background(Circle().fill(.white)).offset(x: 6, y: -6) }
                }
                Text(verbatim: cosmetic.name).font(.caption.weight(.semibold)).lineLimit(1)
                Text(caption(owned: owned)).font(.caption2).foregroundStyle(Paper.softInk).lineLimit(1)
            }
            .frame(width: 86)
        }
        .buttonStyle(.plain)
        .disabled(!owned && !(Catalogue.price(cosmetic.id).map { app.profile.coins >= $0 } ?? false))
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(on ? "On" : caption(owned: owned)))
    }

    func caption(owned: Bool) -> LocalizedStringKey {
        if owned { return "Owned" }
        switch cosmetic.rule {
        case .coins(let p): return "\(p) coins"
        case .hole(let t, let h): return LocalizedStringKey("\(t.name) \(t.holes[h - 1])")
        case .carregat: return "Clear level 57"
        case .descarregat: return "Every word fresh"
        case .starter: return "Owned"
        }
    }
}

extension Slot {
    var title: LocalizedStringKey {
        switch self { case .shirt: "Shirts"; case .finish: "Paper"; case .timer: "Timer bar"; case .banner: "Banners" }
    }
}
