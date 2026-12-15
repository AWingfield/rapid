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
                // The shop front stands on the plaça floor: bottom-aligned when it fits, scrolling when it doesn't.
                GeometryReader { geo in
                    ScrollView {
                        VStack(spacing: 14) {
                            StripedAwning(colour: Bakery.green)
                            if app.fornOpen { open } else { shutter }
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

    // MARK: Before level 4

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
            TowerLock(cleared: app.highestCleared, needed: Fornada.opensAtLevel, onLight: true)
                .scaleEffect(1.3)
                .padding(.vertical, 4)
            Text("Spell the words you've won on the tower, accents and all.")
                .font(.callout).foregroundStyle(Paper.softInk).multilineTextAlignment(.center)
        }
        .foregroundStyle(Paper.ink)
        .padding(18)
        .paperCut()
        .contentShape(Rectangle())
        .onTapGesture { withAnimation { app.homeSide = .torre } }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("forn.shutter")
    }

    // MARK: Open

    @ViewBuilder private var open: some View {
        VStack(spacing: 14) {
            Text(verbatim: "Forn")
                .font(.system(.title, design: .serif).weight(.heavy))
                .foregroundStyle(ShareCard.cream)
                .padding(.horizontal, 26).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 6).fill(Bakery.wood))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white, lineWidth: 2.5))
                .compositingGroup()
                .shadow(color: .black.opacity(0.25), radius: 0, x: 2, y: 3)
                .accessibilityAddTraits(.isHeader)
            LoafShelf(loaves: window, loafWidth: 44)
                .padding(.horizontal, 6)
                .accessibilityHidden(true)
            OvenView(heat: 1)
                .frame(width: 200, height: 110)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.95, green: 0.89, blue: 0.77)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white, lineWidth: 3))
        .compositingGroup()
        .shadow(color: .black.opacity(0.25), radius: 0, x: 2, y: 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("forn.front")

        if let message {
            Text(verbatim: message).font(.callout.weight(.semibold)).foregroundStyle(ShareCard.cream)
                .multilineTextAlignment(.center)
                .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(ShareCard.night))
                .accessibilityIdentifier("forn.message")
        }
        HStack(spacing: 6) {
            TowerGlyph().frame(width: 15, height: 14)
            Text("Spell the words you've won on the tower, accents and all.")
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(ShareCard.cream)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Capsule().fill(ShareCard.night))
        .accessibilityElement(children: .combine)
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
