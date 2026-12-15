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
                // The shop front stands on the plaça floor, bottom-aligned, shrunk to fit short phones.
                FitToHeight {
                    building
                        .padding(.horizontal, 10)
                        .padding(.top, 8)
                        .padding(.bottom, 12)
                        .frame(maxWidth: .infinity)
                }
                .accessibilityElement(children: .contain)
                // Room for the plaça's bottom bar, which shows this shop's button.
                footer.hidden()
            }
        }
    }

    // MARK: The kiosk

    /// A green newspaper kiosk standing on the plaça: roof, sign, and either the magazines and the counter,
    /// or its shutters closed with a note before level 3. Drawn over the plaça, so the parallax shows round it.
    private var building: some View {
        VStack(spacing: 0) {
            KioskRoof().frame(height: 62)
            ShopSign(text: "PREMSA · MOTS", board: ShareCard.cream, letters: Shopfront.paint, line: Shopfront.paint)
                .padding(.horizontal, 26)
                .padding(.top, 6)
                // The kiosk's note, taped under the sign so it is always in view.
                .overlay(alignment: .bottom) {
                    if app.crosswordOpen { caption.offset(y: 20).zIndex(1) }
                }
                .zIndex(1)
            HStack(spacing: 0) {
                post
                if app.crosswordOpen { open } else { shutter }
                post
            }
            .padding(.horizontal, 12)
            .padding(.top, -6)
        }
        .frame(maxWidth: 420)
    }

    private var post: some View {
        Rectangle().fill(Shopfront.paint).frame(width: 14)
            .overlay(Rectangle().stroke(.white, lineWidth: 2))
            .accessibilityHidden(true)
    }

    // MARK: Before level 3

    private var shutter: some View {
        ZStack {
            KioskShutters()
            TancatNote(cleared: app.highestCleared, needed: CrosswordSize.opensAtLevel,
                       line: "Crosswords made from the words you've unlocked on the tower.", tilt: 2.5)
                .padding(.horizontal, 30)
        }
        .frame(height: 330)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation { app.homeSide = .torre } }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("kiosk.shutter")
    }

    // MARK: Open

    private var open: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                    ForEach(Array(CrosswordSize.allCases.enumerated()), id: \.element) { i, size in
                        SizeTile(size: size, tilt: i.isMultiple(of: 2) ? -1.2 : 1.2, open: app.openCrosswordSizes.contains(size),
                                 play: app.unfinishedCrossword(size), cleared: app.highestCleared,
                                 toTower: { withAnimation { app.homeSide = .torre } }) { fresh in go(size, fresh: fresh) }
                    }
                }
                DiariTile()
            }
            .padding(.horizontal, 12)
            .padding(.top, 30)
            .padding(.bottom, 10)
            // The counter, with the switch on a plaque.
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2).fill(Bakery.wood).frame(height: 10)
                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(.white, lineWidth: 2))
                    .accessibilityHidden(true)
                expertSwitch
                    .padding(10)
            }
            .background(Shopfront.paintDeep)
        }
        .background(KioskInside())
        .overlay(alignment: .top) {
            if let message {
                Text(verbatim: message).font(.callout.weight(.semibold)).foregroundStyle(ShareCard.cream)
                    .multilineTextAlignment(.center)
                    .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(ShareCard.night))
                    .padding(.top, 40).padding(.horizontal, 12)
                    .accessibilityIdentifier("kiosk.message")
            }
        }
    }

    /// The tower wins the words, the kiosk tests the spelling: the same tower mark as on the locks.
    private var caption: some View {
        HStack(spacing: 6) {
            TowerGlyph().frame(width: 15, height: 14)
            Text("Understand the words you've won on the tower.")
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Rectangle().fill(ShareCard.cream))
        .overlay(Rectangle().stroke(.white, lineWidth: 1.5))
        // A strip of tape at each end.
        .overlay(alignment: .topLeading) { tape.offset(x: -8, y: -5).rotationEffect(.degrees(-30)) }
        .overlay(alignment: .topTrailing) { tape.offset(x: 8, y: -5).rotationEffect(.degrees(30)) }
        .compositingGroup()
        .shadow(color: .black.opacity(0.2), radius: 1.5, x: 0, y: 1.5)
        .rotationEffect(.degrees(-1.5))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("kiosk.caption")
    }

    private var tape: some View {
        Rectangle().fill(Color.white.opacity(0.7)).frame(width: 22, height: 8).accessibilityHidden(true)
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
                        .foregroundStyle(Paper.softInk)
                } else {
                    TowerLock(cleared: app.highestCleared, needed: AppModel.expertLevel, onLight: true)
                }
            }
        }
        .tint(Paper.right)
        .disabled(!app.crosswordExpertOpen)
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 4).fill(ShareCard.cream))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Paper.gold, lineWidth: 2))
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

/// El diari lying on the counter: today's shared puzzle, a folded newspaper with its masthead.
private struct DiariTile: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        Button { if app.diariOpen { app.openDiari() } else { withAnimation { app.homeSide = .torre } } } label: {
            HStack(spacing: 10) {
                Text(verbatim: "El diari").font(.system(.title3, design: .serif).weight(.heavy))
                    .padding(.trailing, 10)
                    .overlay(alignment: .trailing) { Rectangle().fill(app.diariOpen ? Paper.ink : ShareCard.cream.opacity(0.5)).frame(width: 1.5) }
                if app.diariOpen {
                    Text("A new puzzle every day, the same for everyone")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Paper.softInk)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    TowerLock(cleared: app.highestCleared, needed: DailyBand.one.opensAtLevel)
                }
                Spacer(minLength: 0)
                if app.diariOpen {
                    Image(systemName: "chevron.right").font(.headline).foregroundStyle(Paper.ink)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .foregroundStyle(app.diariOpen ? Paper.ink : ShareCard.cream)
            .background(Rectangle().fill(app.diariOpen ? Paper.card : ShareCard.night))
            // The folded paper's lower half peeks out beneath.
            .background(alignment: .bottom) {
                Rectangle().fill(Color(red: 0.91, green: 0.88, blue: 0.82)).frame(height: 8).offset(x: 4, y: 5)
            }
            .compositingGroup()
            .shadow(color: .black.opacity(0.3), radius: 0, x: 0, y: 3)
            .rotationEffect(.degrees(-0.8))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("kiosk.diari")
    }
}

/// One grid size: a puzzle magazine pegged up in the kiosk. A locked one is still wrapped in brown paper.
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

    private var cover: Color {
        switch size {
        case .mini: Paper.coral
        case .petit: Color(red: 0.18, green: 0.36, blue: 0.60)
        case .mitja: Color(red: 0.45, green: 0.27, blue: 0.51)
        case .gran: Paper.sky
        }
    }

    var body: some View {
        Button { if open { go(false) } else { toTower() } } label: {
            Group {
                if open { magazine } else { wrapped }
            }
            .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
            .compositingGroup()
            .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: 3)
            // The wooden peg it hangs from.
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 2).fill(Color(red: 0.79, green: 0.64, blue: 0.42))
                    .frame(width: 10, height: 16)
                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(.white, lineWidth: 1.5))
                    .offset(y: -9)
            }
            .rotationEffect(.degrees(tilt))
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

    private var magazine: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: size.name).font(.system(.title3, design: .serif).weight(.heavy))
                Spacer(minLength: 4)
                Text(verbatim: "\(size.side) × \(size.side)").font(.caption.weight(.bold))
            }
            .foregroundStyle(ShareCard.cream)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(cover)
            HStack(alignment: .top, spacing: 10) {
                MiniGrid().frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 4) {
                    if let p = play {
                        Text("\(p.doneCount) of \(p.words.count) solved")
                            .font(.caption.weight(.semibold)).foregroundStyle(Paper.softInk)
                        ProgressStrip(done: p.doneCount, total: p.words.count, colour: Paper.gold, track: Paper.ink.opacity(0.1))
                            .frame(height: 5)
                    } else {
                        Text("New puzzle").font(.caption.weight(.semibold)).foregroundStyle(Paper.softInk)
                    }
                }
            }
            .padding(10)
        }
        .foregroundStyle(Paper.ink)
        .background(Rectangle().fill(Paper.card))
        .clipShape(Rectangle())
    }

    private var wrapped: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: size.name).font(.system(.title3, design: .serif).weight(.heavy))
            Text(verbatim: "\(size.side) × \(size.side)").font(.caption.weight(.bold))
            TowerLock(cleared: cleared, needed: size.unlockLevel, onLight: true).padding(.top, 6)
        }
        .foregroundStyle(Paper.ink)
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
        .background {
            ZStack {
                Rectangle().fill(Paper.kraft)
                // String tied round the parcel.
                HStack { Spacer(); Rectangle().fill(Color(red: 0.93, green: 0.88, blue: 0.77)).frame(width: 3); Spacer().frame(width: 34) }
                VStack { Spacer(); Rectangle().fill(Color(red: 0.93, green: 0.88, blue: 0.77)).frame(height: 3); Spacer().frame(height: 22) }
            }
        }
        .clipShape(Rectangle())
    }
}

/// A tiny crossword corner, for a magazine cover.
private struct MiniGrid: View {
    var body: some View {
        Canvas { ctx, size in
            let n = 4, c = size.width / CGFloat(n)
            for k in 0..<(n * n) {
                let r = CGRect(x: CGFloat(k % n) * c, y: CGFloat(k / n) * c, width: c, height: c)
                ctx.fill(Path(r), with: .color([1, 6, 8, 12, 14].contains(k) ? Paper.ink : .white))
                ctx.stroke(Path(r), with: .color(Paper.ink), lineWidth: 0.8)
            }
        }
        .accessibilityHidden(true)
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

/// The kiosk's roof: a green dome with a gold finial, and a scalloped edge.
struct KioskRoof: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let eaveTop = h - 24
            // Finial.
            ctx.fill(Path(ellipseIn: CGRect(x: w / 2 - 4, y: 0, width: 8, height: 8)), with: .color(Paper.gold))
            var spike = Path()
            spike.move(to: CGPoint(x: w / 2, y: 4)); spike.addLine(to: CGPoint(x: w / 2 + 8, y: 18)); spike.addLine(to: CGPoint(x: w / 2 - 8, y: 18)); spike.closeSubpath()
            ctx.fill(spike, with: .color(Paper.gold))
            // Dome.
            var dome = Path()
            dome.move(to: CGPoint(x: 30, y: eaveTop))
            dome.addQuadCurve(to: CGPoint(x: w - 30, y: eaveTop), control: CGPoint(x: w / 2, y: 2))
            dome.closeSubpath()
            ctx.fill(dome, with: .color(Shopfront.paint))
            ctx.stroke(dome, with: .color(.white), lineWidth: 3)
            // Eave band.
            var eave = Path()
            eave.move(to: CGPoint(x: 0, y: eaveTop)); eave.addLine(to: CGPoint(x: w, y: eaveTop))
            eave.addLine(to: CGPoint(x: w - 10, y: eaveTop + 14)); eave.addLine(to: CGPoint(x: 10, y: eaveTop + 14)); eave.closeSubpath()
            ctx.fill(eave, with: .color(Shopfront.paintDeep))
            ctx.stroke(eave, with: .color(.white), lineWidth: 2.5)
            // Scallops.
            let n = 20, sw = (w - 20) / CGFloat(n)
            for k in 0..<n {
                var sc = Path()
                let x = 10 + CGFloat(k) * sw
                sc.move(to: CGPoint(x: x, y: eaveTop + 14))
                sc.addArc(center: CGPoint(x: x + sw / 2, y: eaveTop + 14), radius: sw / 2, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
                sc.closeSubpath()
                ctx.fill(sc, with: .color(Shopfront.paint))
                ctx.stroke(sc, with: .color(.white), lineWidth: 1.2)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Inside the open kiosk: dark green, warm from a bulb, with a wire across for the magazines' pegs.
struct KioskInside: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(red: 0.11, green: 0.23, blue: 0.18)))
            ctx.fill(Path(ellipseIn: CGRect(x: w / 2 - w * 0.6, y: -h * 0.2, width: w * 1.2, height: h * 0.8)),
                     with: .color(Shopfront.lamp.opacity(0.10)))
            var cord = Path(); cord.move(to: CGPoint(x: w / 2, y: 0)); cord.addLine(to: CGPoint(x: w / 2, y: 6))
            ctx.stroke(cord, with: .color(Shopfront.iron), lineWidth: 1.5)
            ctx.fill(Path(ellipseIn: CGRect(x: w / 2 - 5, y: 5, width: 10, height: 10)), with: .color(Color(red: 1, green: 0.89, blue: 0.6)))
            var wire = Path(); wire.move(to: CGPoint(x: 4, y: 18)); wire.addLine(to: CGPoint(x: w - 4, y: 18))
            ctx.stroke(wire, with: .color(Color(red: 0.79, green: 0.76, blue: 0.69)), lineWidth: 1.5)
        }
        .accessibilityHidden(true)
    }
}

/// The kiosk shut: green slatted shutters, a gold lock, and old posters stuck on.
struct KioskShutters: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Shopfront.paint))
            var y: CGFloat = 10
            while y < h {
                var l = Path(); l.move(to: CGPoint(x: 0, y: y)); l.addLine(to: CGPoint(x: w, y: y))
                ctx.stroke(l, with: .color(Shopfront.paintDeep), lineWidth: 2)
                y += 12
            }
            var seam = Path(); seam.move(to: CGPoint(x: w / 2, y: 0)); seam.addLine(to: CGPoint(x: w / 2, y: h))
            ctx.stroke(seam, with: .color(Color(red: 0.11, green: 0.21, blue: 0.16)), lineWidth: 4)
            let lock = CGRect(x: w / 2 - 8, y: h * 0.78, width: 16, height: 22)
            ctx.fill(Path(roundedRect: lock, cornerRadius: 3), with: .color(Paper.gold))
            ctx.stroke(Path(roundedRect: lock, cornerRadius: 3), with: .color(.white), lineWidth: 1.5)
            // An old poster, top left.
            var c1 = ctx
            c1.translateBy(x: 14, y: 16); c1.rotate(by: .degrees(-5))
            c1.fill(Path(CGRect(x: 0, y: 0, width: 62, height: 80)), with: .color(Color(red: 0.91, green: 0.83, blue: 0.65)))
            c1.fill(Path(CGRect(x: 8, y: 10, width: 46, height: 10)), with: .color(Paper.coral))
            for (k, lw) in [46.0, 38, 46, 32].enumerated() {
                var t = Path(); t.move(to: CGPoint(x: 8, y: 32 + CGFloat(k) * 9)); t.addLine(to: CGPoint(x: 8 + lw, y: 32 + CGFloat(k) * 9))
                c1.stroke(t, with: .color(Paper.softInk), lineWidth: 2)
            }
            // A crossword page, bottom right.
            var c2 = ctx
            c2.translateBy(x: w - 70, y: h - 82); c2.rotate(by: .degrees(6))
            c2.fill(Path(CGRect(x: 0, y: 0, width: 54, height: 66)), with: .color(Paper.card))
            for k in 0..<25 {
                let r = CGRect(x: 4 + CGFloat(k % 5) * 9, y: 8 + CGFloat(k / 5) * 9, width: 8, height: 8)
                c2.fill(Path(r), with: .color([1, 7, 13, 17, 21].contains(k) ? Paper.ink : .white))
                c2.stroke(Path(r), with: .color(Paper.ink), lineWidth: 0.8)
            }
        }
        .accessibilityHidden(true)
    }
}
