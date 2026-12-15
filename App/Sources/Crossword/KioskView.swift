import SwiftUI
import Game

/// The Mots side of the plaça: a paper kiosk with the crosswords. Shutter down until level 3.
struct KioskView: View {
    @Environment(AppModel.self) private var app
    /// The shop itself, or its button for the plaça's one bottom bar.
    enum Part { case page, bar }
    var part: Part = .page
    private var message: String? {
        get { app.shopMessage[.mots] }
        nonmutating set { app.shopMessage[.mots] = newValue }
    }

    var body: some View {
        switch part {
        case .bar: footer
        case .page:
            VStack(spacing: 0) {
                // The shop front stands on the plaça floor: bottom-aligned when it fits, scrolling when it doesn't.
                GeometryReader { geo in
                    ScrollView {
                        VStack(spacing: 14) {
                            Awning()
                            if app.crosswordOpen { open } else { shutter }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .bottom)
                    }
                }
                // Room for the plaça's bottom bar, which shows this shop's button.
                footer.hidden()
            }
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
            TowerLock(cleared: app.highestCleared, needed: CrosswordSize.opensAtLevel, onLight: true)
                .scaleEffect(1.3)
                .padding(.vertical, 4)
            Text("Crosswords made from the words you've unlocked on the tower.")
                .font(.callout).foregroundStyle(Paper.softInk).multilineTextAlignment(.center)
        }
        .foregroundStyle(Paper.ink)
        .padding(18)
        .paperCut()
        .contentShape(Rectangle())
        .onTapGesture { withAnimation { app.homeSide = .torre } }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("kiosk.shutter")
    }

    // MARK: Open

    @ViewBuilder private var open: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Array(CrosswordSize.allCases.enumerated()), id: \.element) { i, size in
                SizeTile(size: size, tilt: i.isMultiple(of: 2) ? -1 : 1, open: app.openCrosswordSizes.contains(size),
                         play: app.unfinishedCrossword(size), cleared: app.highestCleared,
                         toTower: { withAnimation { app.homeSide = .torre } }) { fresh in go(size, fresh: fresh) }
            }
        }
        DiariTile()
        expertSwitch
        if let message {
            Text(verbatim: message).font(.callout.weight(.semibold)).foregroundStyle(ShareCard.cream)
                .multilineTextAlignment(.center)
                .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(ShareCard.night))
                .accessibilityIdentifier("kiosk.message")
        }
        // The tower wins the words, the kiosk tests the spelling: the same tower mark as on the locks.
        HStack(spacing: 6) {
            TowerGlyph().frame(width: 15, height: 14)
            Text("Understand the words you've won on the tower.")
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(ShareCard.cream)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Capsule().fill(ShareCard.night))
        .accessibilityElement(children: .combine)
    }

    /// All clues in Catalan, accents typed. Opens at level 20; new puzzles follow the switch.
    private var expertSwitch: some View {
        @Bindable var app = app
        return Toggle(isOn: $app.crosswordExpert) {
            VStack(alignment: .leading, spacing: 1) {
                Text("All clues in Catalan").font(.headline)
                if app.crosswordExpertOpen {
                    Text("Type the accents too. 1 coin for each one you get right.")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ShareCard.cream.opacity(0.9))
                } else {
                    TowerLock(cleared: app.highestCleared, needed: AppModel.expertLevel)
                }
            }
        }
        .tint(Paper.right)
        .disabled(!app.crosswordExpertOpen)
        .foregroundStyle(ShareCard.cream)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(ShareCard.night))
        .accessibilityIdentifier("kiosk.expert")
    }

    static func puzzleName(_ c: CrosswordPlay) -> String {
        if let day = c.puzzle.daily { return "El diari, \(DiariView.shortDate(day))" }
        return "\(c.puzzle.size.name) \(c.puzzle.side) × \(c.puzzle.side)"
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
                    ContinueTicket(play: c) { app.carryOn(c) }
                        .accessibilityIdentifier("kiosk.carryOn")
                } else if let size = app.openCrosswordSizes.last {
                    PaperButton(title: "New puzzle: \(size.name)") { go(size) }
                        .accessibilityIdentifier("kiosk.main")
                }
            } else {
                PaperButton(title: "Play level \(app.currentLevel)") { withAnimation { app.homeSide = .torre } }
                    .accessibilityIdentifier("kiosk.toTower")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 16)
    }
}

/// El diari on the counter: today's shared puzzle.
private struct DiariTile: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        Button { if app.diariOpen { app.openDiari() } else { withAnimation { app.homeSide = .torre } } } label: {
            HStack(spacing: 12) {
                Image(systemName: "newspaper.fill").font(.title).foregroundStyle(app.diariOpen ? Paper.coral : ShareCard.cream)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "El diari").font(.system(.title3, design: .serif).weight(.heavy))
                    if app.diariOpen {
                        Text("A new puzzle every day, the same for everyone")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Paper.softInk)
                    } else {
                        TowerLock(cleared: app.highestCleared, needed: DailyBand.one.opensAtLevel)
                    }
                }
                Spacer(minLength: 0)
                if app.diariOpen {
                    Image(systemName: "chevron.right").font(.headline).foregroundStyle(Paper.softInk)
                }
            }
            .padding(12)
            .foregroundStyle(app.diariOpen ? Paper.ink : ShareCard.cream)
            .background(RoundedRectangle(cornerRadius: 8).fill(app.diariOpen ? Paper.card : ShareCard.night))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(app.diariOpen ? 1 : 0.4), lineWidth: app.diariOpen ? 3 : 1.5))
            .compositingGroup()
            .shadow(color: .black.opacity(app.diariOpen ? 0.25 : 0), radius: 0, x: 2, y: 3)
        }
        .buttonStyle(.plain)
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
    /// Levels cleared on the tower, for the lock.
    let cleared: Int
    /// A locked size sends you to the tower, where it opens.
    let toTower: () -> Void
    let go: (_ fresh: Bool) -> Void

    var body: some View {
        Button { if open { go(false) } else { toTower() } } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: size.name).font(.system(.title3, design: .serif).weight(.heavy))
                Text(verbatim: "\(size.side) × \(size.side)").font(.subheadline.weight(.semibold))
                if !open {
                    TowerLock(cleared: cleared, needed: size.unlockLevel).padding(.top, 2)
                } else if let p = play {
                    Text("\(p.doneCount) of \(p.words.count) solved")
                        .font(.caption.weight(.semibold)).foregroundStyle(Paper.softInk)
                    ProgressStrip(done: p.doneCount, total: p.words.count, colour: Paper.gold, track: Paper.ink.opacity(0.1))
                        .frame(height: 5).padding(.top, 2)
                } else {
                    Text("New puzzle").font(.caption.weight(.semibold)).foregroundStyle(Paper.softInk)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
            .padding(12)
            .foregroundStyle(open ? Paper.ink : ShareCard.cream)
            .background(RoundedRectangle(cornerRadius: 8).fill(open ? Paper.card : ShareCard.night))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(open ? 1 : 0.4), lineWidth: open ? 3 : 1.5))
            .compositingGroup()
            .shadow(color: .black.opacity(open ? 0.25 : 0), radius: 0, x: 2, y: 3)
            .rotationEffect(.degrees(open ? tilt : 0))
        }
        .buttonStyle(.plain)
        .contextMenu {
            if open && play != nil {
                Button("Start a new one") { go(true) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("kiosk.size.\(size.rawValue)")
    }
}

/// The big button for the puzzle in progress: a gold paper ticket, so it doesn't look like the other buttons.
private struct ContinueTicket: View {
    let play: CrosswordPlay
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Continue").font(.headline.weight(.heavy))
                    Text(verbatim: "\(KioskView.puzzleName(play))  ·  \(play.doneCount)/\(play.words.count)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(Paper.ink.opacity(0.75))
                    ProgressStrip(done: play.doneCount, total: play.words.count, colour: Paper.ink, track: Paper.ink.opacity(0.15))
                        .frame(height: 5).padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Perforation, like a ticket stub.
                Rectangle().fill(.clear).frame(width: 1, height: 40)
                    .overlay(Rectangle().stroke(Paper.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
                Image(systemName: "play.fill")
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(Paper.coral)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Paper.card))
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 62)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Paper.ink)
            .background(RoundedRectangle(cornerRadius: 14).fill(Paper.gold))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white, lineWidth: 3))
            .compositingGroup()
            .shadow(color: Color(red: 0.6, green: 0.44, blue: 0.12), radius: 0, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Continue \(KioskView.puzzleName(play)), \(play.doneCount) of \(play.words.count) words solved"))
        .accessibilityAddTraits(.isButton)
    }
}

/// A thin bar of progress.
struct ProgressStrip: View {
    let done: Int
    let total: Int
    let colour: Color
    let track: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(colour).frame(width: g.size.width * min(1, Double(done) / Double(max(1, total))))
            }
        }
        .accessibilityHidden(true)
    }
}

/// What a locked thing needs: a padlock, the tower, and how far up it you are. Tapping it goes to the tower.
struct TowerLock: View {
    let cleared: Int
    let needed: Int
    /// On a light card the badge brings its own night background.
    var onLight = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill").font(.system(size: 10, weight: .heavy))
            TowerGlyph().frame(width: 14, height: 13)
            ProgressStrip(done: min(cleared, needed), total: needed, colour: Paper.gold, track: .white.opacity(0.2))
                .frame(width: 38, height: 5)
            Text(verbatim: "\(min(cleared, needed))/\(needed)")
                .font(.caption.weight(.heavy).monospacedDigit())
        }
        .foregroundStyle(ShareCard.cream)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(onLight ? ShareCard.night : .white.opacity(0.1)))
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Opens at tower level \(needed). You've cleared \(cleared)."))
    }
}

/// A tiny castell: three, two, one heads. Used wherever something opens on the tower.
struct TowerGlyph: View {
    var body: some View {
        Canvas { ctx, size in
            let d = min(size.width / 3, size.height / 3)
            for (row, count) in [3, 2, 1].enumerated() {
                let y = size.height - d * Double(row + 1)
                let x0 = (size.width - d * Double(count)) / 2
                for i in 0..<count {
                    let r = CGRect(x: x0 + d * Double(i) + d * 0.1, y: y + d * 0.1, width: d * 0.8, height: d * 0.8)
                    ctx.fill(Path(ellipseIn: r), with: .foreground)
                }
            }
        }
        .accessibilityHidden(true)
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

