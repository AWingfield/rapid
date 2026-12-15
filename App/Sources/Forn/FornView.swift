import SwiftUI
import Game

/// The forn, left of the tower: spell your words, accents and all. Shutter down until level 4.
struct FornView: View {
    @Environment(AppModel.self) private var app
    /// The shop itself, or its button for the plaça's one bottom bar.
    enum Part { case page, bar }
    var part: Part = .page
    private var message: String? {
        get { app.shopMessage[.forn] }
        nonmutating set { app.shopMessage[.forn] = newValue }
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
                        .padding(.top, 16)
                        .padding(.bottom, 30)
                        .frame(maxWidth: .infinity)
                }
                .accessibilityElement(children: .contain)
                // Room for the plaça's bottom bar, which shows this shop's button.
                footer.hidden()
            }
        }
    }

    // MARK: The shop front

    /// The bakery on the plaça: its building, sign and awning, then the window and door when it's open,
    /// or the shutter with a note before level 4. Drawn over the plaça, so the parallax shows round it.
    private var building: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: BakeryFacade.upperFloor)
            ShopSign(text: "FORN DE PA").padding(.horizontal, 22)
            WallAwning(colour: Bakery.green, rolled: !app.fornOpen)
                .padding(.horizontal, 12)
                .padding(.top, 2)
            if app.fornOpen { open } else { shutter }
            // The step and the base of the wall.
            Rectangle().fill(Color(red: 0.79, green: 0.72, blue: 0.60)).frame(height: 8)
                .overlay(Rectangle().stroke(.white, lineWidth: 1.5))
        }
        .background(BakeryFacade())
        // The chalkboard stands on the street in front of everything, the step included.
        .overlay(alignment: .bottomLeading) {
            if app.fornOpen {
                Chalkboard(title: "Pa del dia", line: "Spell your tower words, accents and all.")
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("forn.chalkboard")
                    .offset(x: 6, y: 26)
            }
        }
        .frame(maxWidth: 420)
    }

    // MARK: Before level 4

    private var shutter: some View {
        ZStack {
            RollerShutter()
            TancatNote(cleared: app.highestCleared, needed: Fornada.opensAtLevel,
                       line: "Spell the words you've won on the tower, accents and all.")
                .padding(.horizontal, 40)
        }
        .frame(height: 250)
        .padding(10)
        .background(Rectangle().fill(Shopfront.paint))
        .overlay(Rectangle().stroke(.white, lineWidth: 3))
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation { app.homeSide = .torre } }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("forn.shutter")
    }

    // MARK: Open

    private var open: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 6) {
                BakeryWindow(loaves: window.compactMap { $0 })
                    .frame(height: 196)
                // The panel under the window.
                HStack(spacing: 8) {
                    ForEach(0..<2, id: \.self) { _ in Rectangle().stroke(Shopfront.paintLine, lineWidth: 2) }
                }
                .padding(.horizontal, 8).padding(.vertical, 6)
                .frame(height: 38)
                .background(Shopfront.paintDeep)
            }
            ShopDoor().frame(width: 80)
        }
        .frame(height: 240)
        .padding(10)
        .background(Rectangle().fill(Shopfront.paint))
        .overlay(Rectangle().stroke(.white, lineWidth: 3))
        .overlay(alignment: .top) {
            if let message {
                Text(verbatim: message).font(.callout.weight(.semibold)).foregroundStyle(ShareCard.cream)
                    .multilineTextAlignment(.center)
                    .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(ShareCard.night))
                    .padding(.top, 30).padding(.horizontal, 20)
                    .accessibilityIdentifier("forn.message")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("forn.front")
    }

    /// The shop window: the last batch's loaves, or a row of golden ones before the first.
    private var window: [Loaf?] {
        if let b = app.fornada, !b.results.isEmpty { return Array(b.results.suffix(5)).map { Optional($0) } }
        return [.golden, .pale, .ensaimada, .golden, .dark]
    }

    private func bake() {
        message = nil
        if !app.openFornada() { message = String(localized: "Meet a few more words on the tower first.") }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if app.fornOpen {
                if let b = app.unfinishedFornada {
                    PaperButton(title: "Carry on: \(b.results.count) of \(b.words.count) baked") { bake() }
                        .accessibilityIdentifier("forn.bake")
                } else {
                    PaperButton(title: "Bake a batch") { bake() }
                        .accessibilityIdentifier("forn.bake")
                }
            } else {
                PaperButton(title: "Play level \(app.currentLevel)") { withAnimation { app.homeSide = .torre } }
                    .accessibilityIdentifier("forn.toTower")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 16)
    }
}
