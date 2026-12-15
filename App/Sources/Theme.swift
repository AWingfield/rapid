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
extension EnvironmentValues {
    /// Buttons floating over the plaça: pill-shaped, so their ends follow the screen's rounded corners.
    @Entry var floatingButtons = false
}

struct PaperButton: View {
    let title: LocalizedStringKey
    var prominent = true
    let action: () -> Void
    @Environment(\.floatingButtons) private var floating

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: floating ? 27 : 14, style: .continuous)
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: floating ? 54 : 52)
                .foregroundStyle(prominent ? .white : Paper.ink)
                .background(shape.fill(prominent ? Paper.coral : Paper.card))
                .overlay(shape.stroke(.white, lineWidth: prominent ? 0 : (floating ? 2 : 3)))
                .compositingGroup()
                .shadow(color: .black.opacity(floating ? 0.22 : 0.08), radius: floating ? 10 : 6, y: floating ? 4 : 3)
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
                    if let pattern = FinishPattern(id: id) { pattern }
                    else if id == "finish.diari" || id == "finish.risograf" {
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

/// Light patterns over some paper finishes.
struct FinishPattern: View {
    let id: String
    init?(id: String) {
        guard ["finish.flors", "finish.fulles", "finish.mots", "finish.apedacat"].contains(id) else { return nil }
        self.id = id
    }

    var body: some View {
        Canvas { ctx, size in
            var g = SplitMix(seed: 9)
            func r() -> Double { Double(g.next() % 1000) / 1000 }
            switch id {
            case "finish.mots":
                // A faint crossword grid.
                let s = 34.0
                var p = Path()
                var x = 0.0; while x < size.width { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)); x += s }
                var y = 0.0; while y < size.height { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)); y += s }
                ctx.stroke(p, with: .color(Paper.ink.opacity(0.06)), lineWidth: 1)
                for _ in 0..<40 {
                    let cell = CGRect(x: floor(r() * size.width / s) * s, y: floor(r() * size.height / s) * s, width: s, height: s)
                    ctx.fill(Path(cell), with: .color(Paper.ink.opacity(0.04)))
                }
            case "finish.apedacat":
                // Patches of paper stuck on at angles.
                let colours = [Paper.kraft, Paper.sky, Paper.coral, Paper.gold]
                for k in 0..<26 {
                    let rect = CGRect(x: r() * size.width - 20, y: r() * size.height - 20, width: 30 + r() * 40, height: 24 + r() * 30)
                    var c = ctx
                    c.translateBy(x: rect.midX, y: rect.midY); c.rotate(by: .degrees(r() * 30 - 15))
                    c.fill(Path(CGRect(x: -rect.width / 2, y: -rect.height / 2, width: rect.width, height: rect.height)), with: .color(colours[k % 4].opacity(0.10)))
                }
            default:
                // Petals (blossom) or leaves (autumn), scattered.
                let leaf = id == "finish.fulles"
                let colours: [Color] = leaf ? [Color(red: 0.86, green: 0.46, blue: 0.18), Color(red: 0.72, green: 0.30, blue: 0.16), Paper.gold]
                                            : [Color(red: 0.96, green: 0.62, blue: 0.72), .white, Color(red: 0.98, green: 0.80, blue: 0.84)]
                for k in 0..<70 {
                    let w = leaf ? 14.0 : 9.0, h = leaf ? 7.0 : 7.0
                    var c = ctx
                    c.translateBy(x: r() * size.width, y: r() * size.height); c.rotate(by: .degrees(r() * 360))
                    c.fill(Path(ellipseIn: CGRect(x: -w / 2, y: -h / 2, width: w, height: h)), with: .color(colours[k % 3].opacity(0.22)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
