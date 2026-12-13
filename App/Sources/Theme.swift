import SwiftUI
import Game

/// Placeholder palette for the cut-paper look. Final art arrives in milestone 5.
enum Paper {
    static let background = Color(red: 0.96, green: 0.93, blue: 0.87)
    static let card = Color(red: 1.0, green: 0.99, blue: 0.97)
    static let ink = Color(red: 0.17, green: 0.15, blue: 0.14)
    static let softInk = Color(red: 0.42, green: 0.38, blue: 0.35)
    static let coral = Color(red: 0.69, green: 0.22, blue: 0.17)
    static let right = Color(red: 0.24, green: 0.55, blue: 0.37)
    static let wrong = Color(red: 0.74, green: 0.25, blue: 0.21)
    static let gold = Color(red: 0.86, green: 0.66, blue: 0.24)
    static let sky = Color(red: 0.18, green: 0.29, blue: 0.36)
    static let kraft = Color(red: 0.78, green: 0.65, blue: 0.48)
    static let shirt = Color(red: 0.28, green: 0.42, blue: 0.62)

    /// The die-cut look: white edge and a soft two-layer shadow.
    struct Cut: ViewModifier {
        var corner: CGFloat = 14
        func body(content: Content) -> some View {
            content
                .background(RoundedRectangle(cornerRadius: corner).fill(Paper.card))
                .overlay(RoundedRectangle(cornerRadius: corner).stroke(.white, lineWidth: 3))
                .compositingGroup()
                .shadow(color: .black.opacity(0.10), radius: 1, x: 0, y: 1)
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
        }
    }
}

extension View {
    /// Lift for text on a busy background: a soft, tight shadow. Never a hard offset copy
    /// of the letters, which reads as blurry. `scale` is for the big share images.
    func textLift(scale: CGFloat = 1) -> some View {
        shadow(color: .black.opacity(0.35), radius: 1.5 * scale, x: 0, y: 1 * scale)
    }

    func paperCut(corner: CGFloat = 14) -> some View { modifier(Paper.Cut(corner: corner)) }
}

/// A big full-width button.
struct PaperButton: View {
    let title: LocalizedStringKey
    var prominent = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(prominent ? .white : Paper.ink)
                .background(RoundedRectangle(cornerRadius: 14).fill(prominent ? Paper.coral : Paper.card))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white, lineWidth: prominent ? 0 : 3))
                .compositingGroup()
                .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
    }
}

/// The app's background in the equipped paper finish: a light wash of its colour, with a little texture.
struct PaperFinish: View {
    let id: String
    var body: some View {
        switch id {
        case "finish.plain": Paper.background
        case "finish.paor":
            ZStack { Paper.background; GoldFoil(cornerRadius: 0).opacity(0.22) }
        default:
            let c = Catalogue.byId[id].map { CosmeticSwatch(cosmetic: $0).colour } ?? Paper.background
            let dark = ["finish.linograbat", "finish.cianotip", "finish.marbrejat", "finish.trencadis"].contains(id)
            Paper.background.mix(with: c, by: dark ? 0.12 : 0.28)
                .overlay {
                    if id == "finish.diari" || id == "finish.risograf" {
                        Canvas { ctx, size in
                            var g = SplitMix(seed: 5)
                            for _ in 0..<500 {
                                let x = Double(g.next() % 1000) / 1000 * size.width
                                let y = Double(g.next() % 1000) / 1000 * size.height
                                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)), with: .color(Paper.ink.opacity(0.06)))
                            }
                        }
                    }
                }
        }
    }
}
