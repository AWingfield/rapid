import SwiftUI
import Game

/// The Mots side of the plaça: a paper kiosk with the crosswords. Shutter down until level 3.
struct KioskView: View {
    @Environment(AppModel.self) private var app
    @State private var message: String?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 14) {
                    Awning()
                    if app.crosswordOpen { open } else { shutter }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            footer
        }
    }

    // MARK: Before level 3

    private var shutter: some View {
        VStack(spacing: 12) {
            VStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { _ in
                    Rectangle().fill(Color(red: 0.62, green: 0.60, blue: 0.58)).frame(height: 10)
                        .overlay(Rectangle().fill(.black.opacity(0.15)).frame(height: 2), alignment: .bottom)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.72, green: 0.70, blue: 0.68)))
            .accessibilityHidden(true)
            Text("Opens at level \(CrosswordSize.opensAtLevel)")
                .font(.system(.title2, design: .serif).weight(.heavy))
            Text("Crosswords made from the words you've unlocked on the tower.")
                .font(.callout).foregroundStyle(Paper.softInk).multilineTextAlignment(.center)
        }
        .foregroundStyle(Paper.ink)
        .padding(18)
        .paperCut()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("kiosk.shutter")
    }

    // MARK: Open

    @ViewBuilder private var open: some View {
        if let c = app.carryOnCrossword {
            Button { app.carryOn(c) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: Self.carryOnTitle(c))
                        .font(.system(.headline, design: .serif).weight(.heavy))
                    Text("\(c.doneCount) of \(c.words.count) words solved").font(.subheadline).foregroundStyle(Paper.softInk)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .foregroundStyle(Paper.ink)
                .paperCut()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("kiosk.carryOn")
        }
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Array(CrosswordSize.allCases.enumerated()), id: \.element) { i, size in
                SizeTile(size: size, tilt: i.isMultiple(of: 2) ? -1 : 1, open: app.openCrosswordSizes.contains(size),
                         play: app.unfinishedCrossword(size)) { fresh in go(size, fresh: fresh) }
            }
        }
        DiariTile()
        expertSwitch
        if let message {
            Text(verbatim: message).font(.callout.weight(.semibold)).foregroundStyle(ShareCard.cream)
                .multilineTextAlignment(.center)
                .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(ShareCard.night.opacity(0.85)))
                .accessibilityIdentifier("kiosk.message")
        }
        Text("Made from your own words. No clock.")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(ShareCard.cream)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Capsule().fill(ShareCard.night.opacity(0.85)))
    }

    /// All clues in Catalan, accents typed. Opens at level 20; new puzzles follow the switch.
    private var expertSwitch: some View {
        @Bindable var app = app
        return Toggle(isOn: $app.crosswordExpert) {
            VStack(alignment: .leading, spacing: 1) {
                Text("All clues in Catalan").font(.headline)
                Text(app.crosswordExpertOpen ? "Type the accents too. 1 coin for each one you get right."
                                             : "Opens at level \(AppModel.expertLevel)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ShareCard.cream.opacity(0.9))
            }
        }
        .tint(Paper.right)
        .disabled(!app.crosswordExpertOpen)
        .foregroundStyle(ShareCard.cream)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(ShareCard.night.opacity(0.85)))
        .accessibilityIdentifier("kiosk.expert")
    }

    static func carryOnTitle(_ c: CrosswordPlay) -> String {
        if let day = c.puzzle.daily {
            return String(localized: "Carry on: El diari, \(DiariView.shortDate(day))")
        }
        return String(localized: "Carry on: \(c.puzzle.size.name) \(c.puzzle.side) × \(c.puzzle.side)")
    }

    private func go(_ size: CrosswordSize, fresh: Bool = false) {
        message = nil
        if !app.openCrossword(size, fresh: fresh) {
            message = String(localized: "Meet a few more words on the tower first.")
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if app.crosswordOpen {
                if let c = app.carryOnCrossword {
                    PaperButton(title: "Carry on") { app.carryOn(c) }
                        .accessibilityIdentifier("kiosk.main")
                } else if let size = app.openCrosswordSizes.last {
                    PaperButton(title: "New puzzle: \(size.name)") { go(size) }
                        .accessibilityIdentifier("kiosk.main")
                }
            } else {
                PaperButton(title: "Play level \(app.currentLevel)") { app.homeSide = .torre }
                    .accessibilityIdentifier("kiosk.toTower")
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

/// El diari on the counter: today's shared puzzle.
private struct DiariTile: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        Button { app.openDiari() } label: {
            HStack(spacing: 12) {
                Image(systemName: "newspaper.fill").font(.title).foregroundStyle(app.diariOpen ? Paper.coral : ShareCard.cream)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "El diari").font(.system(.title3, design: .serif).weight(.heavy))
                    Group {
                        if app.diariOpen { Text("A new puzzle every day, the same for everyone") }
                        else { Text("Opens at level \(DailyBand.one.opensAtLevel)") }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(app.diariOpen ? Paper.softInk : ShareCard.cream)
                }
                Spacer(minLength: 0)
                if app.diariOpen {
                    Image(systemName: "chevron.right").font(.headline).foregroundStyle(Paper.softInk)
                }
            }
            .padding(12)
            .foregroundStyle(app.diariOpen ? Paper.ink : ShareCard.cream)
            .background(RoundedRectangle(cornerRadius: 8).fill(app.diariOpen ? Paper.card : ShareCard.night.opacity(0.85)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(app.diariOpen ? 1 : 0.4), lineWidth: app.diariOpen ? 3 : 1.5))
            .compositingGroup()
            .shadow(color: .black.opacity(app.diariOpen ? 0.25 : 0), radius: 0, x: 2, y: 3)
        }
        .buttonStyle(.plain)
        .disabled(!app.diariOpen)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("kiosk.diari")
    }
}

/// One grid size on the kiosk counter, like a folded newspaper.
private struct SizeTile: View {
    let size: CrosswordSize
    let tilt: Double
    let open: Bool
    let play: CrosswordPlay?
    let go: (_ fresh: Bool) -> Void

    var body: some View {
        Button { go(false) } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: size.name).font(.system(.title3, design: .serif).weight(.heavy))
                Text(verbatim: "\(size.side) × \(size.side)").font(.subheadline.weight(.semibold))
                Group {
                    if !open { Text("Opens at level \(size.unlockLevel)") }
                    else if let p = play { Text("\(p.doneCount) of \(p.words.count) solved") }
                    else { Text("New puzzle") }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(open ? Paper.softInk : ShareCard.cream)
            }
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
            .padding(12)
            .foregroundStyle(open ? Paper.ink : ShareCard.cream)
            .background(RoundedRectangle(cornerRadius: 8).fill(open ? Paper.card : ShareCard.night.opacity(0.85)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(open ? 1 : 0.4), lineWidth: open ? 3 : 1.5))
            .compositingGroup()
            .shadow(color: .black.opacity(open ? 0.25 : 0), radius: 0, x: 2, y: 3)
            .rotationEffect(.degrees(open ? tilt : 0))
        }
        .buttonStyle(.plain)
        .disabled(!open)
        .contextMenu {
            if open && play != nil {
                Button("Start a new one") { go(true) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("kiosk.size.\(size.rawValue)")
    }
}

/// The kiosk's striped paper awning.
private struct Awning: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<10, id: \.self) { i in
                Rectangle().fill(i.isMultiple(of: 2) ? Paper.coral : ShareCard.cream)
            }
        }
        .frame(height: 34)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: 10))
        .overlay(alignment: .bottom) {
            HStack(spacing: 0) {
                ForEach(0..<10, id: \.self) { i in
                    Circle().fill(i.isMultiple(of: 2) ? Paper.coral : ShareCard.cream).frame(height: 14)
                }
            }
            .offset(y: 7)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.25), radius: 0, x: 0, y: 4)
        .padding(.bottom, 10)
        .accessibilityHidden(true)
    }
}

/// Behind the kiosk: the plaça at night, rays and rooftops.
struct KioskBackdrop: View {
    var body: some View {
        ShareBackdrop().ignoresSafeArea()
    }
}
