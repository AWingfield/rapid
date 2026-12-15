import SwiftUI

/// A cut-paper casteller, drawn in code. See Art/Castellers/casteller.md.
struct Casteller: View {
    var shirt: Color = Paper.coral
    /// Fixes skin tone and hair so the same spot always looks the same.
    var index: Int = 0
    var enxaneta = false
    var raisedArm = false
    /// Where the arms go. Linked arms reach past the figure, so a row draws them in a second pass.
    var arms: Arms = .down
    var part: Part = .all

    /// One arm: hanging, raised, reaching over a neighbour's shoulder, or left out.
    enum Arm: Equatable {
        case down
        /// Raised straight up: the enxaneta's salute, or the pinya pushing up.
        case up
        /// Over the neighbour's shoulder. The hand lands this far from the figure's centre, in units (signed).
        case linked(Double)
    }

    struct Arms: Equatable {
        var left: Arm = .down
        var right: Arm = .down
        static let down = Arms()
        /// The pinya: both hands up, holding the people above.
        static let up = Arms(left: .up, right: .up)

        /// Arms for figure `i` of a row of `count`, whose centres are `spacing` units apart. A row with people
        /// standing on it links arms, each hand over the next person's shoulder; the two ends keep their outer arm down.
        static func row(_ i: Int, of count: Int, spacing: Double, linked: Bool) -> Arms {
            guard linked, count > 1 else { return .down }
            let reach = spacing - 0.06
            return Arms(left: i > 0 ? .linked(-reach) : .down, right: i < count - 1 ? .linked(reach) : .down)
        }

        var anyLinked: Bool {
            if case .linked = left { return true }
            if case .linked = right { return true }
            return false
        }
    }

    /// The body (with its own hanging or raised arms), the linked arms alone, or both.
    enum Part { case all, body, arms }

    static let skins: [Color] = [
        Color(red: 0.96, green: 0.80, blue: 0.67), Color(red: 0.87, green: 0.68, blue: 0.52),
        Color(red: 0.74, green: 0.53, blue: 0.38), Color(red: 0.56, green: 0.38, blue: 0.26),
        Color(red: 0.92, green: 0.74, blue: 0.60),
    ]
    static let hairs: [Color] = [
        Color(red: 0.14, green: 0.12, blue: 0.11), Color(red: 0.36, green: 0.24, blue: 0.16),
        Color(red: 0.55, green: 0.38, blue: 0.22), Color(red: 0.20, green: 0.17, blue: 0.15),
    ]

    var body: some View {
        Canvas { ctx, size in
            Self.draw(ctx, size: size, shirt: shirt, index: index, enxaneta: enxaneta, raisedArm: raisedArm, arms: arms, part: part)
        }
        .aspectRatio(1 / 2.6, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// An empty spot on the tower: a dashed paper outline.
    struct Ghost {
        var fill: Color
        var edge: Color
    }

    /// Draws one casteller filling `size` (aspect 1 : 2.6, feet on the bottom edge).
    static func draw(_ ctx: GraphicsContext, size: CGSize, shirt: Color, index: Int, enxaneta: Bool = false,
                     raisedArm: Bool = false, ghost: Ghost? = nil, arms: Arms = .down, part: Part = .all) {
        let w = size.width, h = size.height
        // A ghost is an outline: its arms always hang. The enxaneta's raised hand is the right arm up.
        var arms = ghost == nil ? arms : .down
        if raisedArm { arms.right = .up }
        let u = min(w, h / 2.6)          // one unit
        let cx = w / 2
        let top = h - 2.6 * u
        let hair = Self.hairs[(index / 2) % Self.hairs.count]
        func r(_ x: Double, _ y: Double, _ ww: Double, _ hh: Double) -> CGRect {
            CGRect(x: cx + x * u, y: top + y * u, width: ww * u, height: hh * u)
        }

        // Silhouette for the white die-cut edge and shadow.
        var sil = Path()
        sil.addRoundedRect(in: r(-0.42, 0.62, 0.84, 1.0), cornerSize: CGSize(width: 0.14 * u, height: 0.14 * u))
        sil.addRoundedRect(in: r(-0.34, 1.55, 0.68, 1.05), cornerSize: CGSize(width: 0.08 * u, height: 0.08 * u))
        sil.addEllipse(in: r(-0.19, 0.06, 0.38, 0.46))
        sil.addRect(r(-0.08, 0.46, 0.16, 0.2))
        let skin = Self.skins[index % Self.skins.count]
        if part == .arms {
            drawLinkedArms(ctx, arms: arms, cx: cx, top: top, u: u, skin: skin, shirt: shirt)
            return
        }
        for (side, a) in [(-1.0, arms.left), (1.0, arms.right)] {
            let x = side < 0 ? -0.56 : 0.36
            switch a {
            case .down: sil.addRoundedRect(in: r(x, 0.7, 0.2, 0.8), cornerSize: CGSize(width: 0.1 * u, height: 0.1 * u))
            case .up: sil.addRoundedRect(in: r(x, -0.2, 0.2, 0.95), cornerSize: CGSize(width: 0.1 * u, height: 0.1 * u))
            case .linked: break
            }
        }

        if let ghost {
            ctx.fill(sil, with: .color(ghost.fill))
            ctx.stroke(sil, with: .color(ghost.edge), style: StrokeStyle(lineWidth: max(1, u * 0.05), dash: [3, 2]))
            return
        }

        // Shadows: soft, then tight.
        ctx.drawLayer { l in
            l.addFilter(.shadow(color: .black.opacity(0.10), radius: 3 * u / 10, x: 0, y: 2 * u / 10))
            l.fill(sil, with: .color(.white))
        }
        ctx.stroke(sil, with: .color(.white), lineWidth: max(1.2, u * 0.09))

        // Legs: white trousers with a crease.
        let legs = Path(roundedRect: r(-0.32, 1.56, 0.64, 0.92), cornerRadius: 0.06 * u)
        ctx.fill(legs, with: .linearGradient(Gradient(colors: [Color(white: 0.99), Color(white: 0.90)]),
                                             startPoint: CGPoint(x: cx, y: top + 1.56 * u), endPoint: CGPoint(x: cx, y: top + 2.5 * u)))
        var crease = Path(); crease.move(to: CGPoint(x: cx, y: top + 1.75 * u)); crease.addLine(to: CGPoint(x: cx, y: top + 2.45 * u))
        ctx.stroke(crease, with: .color(.black.opacity(0.12)), lineWidth: max(0.6, u * 0.03))
        // Shoes.
        ctx.fill(Path(roundedRect: r(-0.34, 2.44, 0.3, 0.14), cornerRadius: 0.05 * u), with: .color(Paper.ink))
        ctx.fill(Path(roundedRect: r(0.04, 2.44, 0.3, 0.14), cornerRadius: 0.05 * u), with: .color(Paper.ink))

        // Shirt.
        let body = Path(roundedRect: r(-0.4, 0.64, 0.8, 0.98), cornerRadius: 0.13 * u)
        ctx.fill(body, with: .linearGradient(Gradient(colors: [shirt.opacity(1), shirt.mix(with: .black, by: 0.12)]),
                                             startPoint: CGPoint(x: cx, y: top + 0.64 * u), endPoint: CGPoint(x: cx, y: top + 1.6 * u)))
        var fold = Path()
        fold.move(to: CGPoint(x: cx - 0.18 * u, y: top + 0.9 * u)); fold.addQuadCurve(to: CGPoint(x: cx - 0.1 * u, y: top + 1.35 * u), control: CGPoint(x: cx - 0.24 * u, y: top + 1.1 * u))
        fold.move(to: CGPoint(x: cx + 0.2 * u, y: top + 0.95 * u)); fold.addQuadCurve(to: CGPoint(x: cx + 0.14 * u, y: top + 1.32 * u), control: CGPoint(x: cx + 0.25 * u, y: top + 1.15 * u))
        ctx.stroke(fold, with: .color(.black.opacity(0.13)), lineWidth: max(0.6, u * 0.035))

        // Faixa: the black sash, with a knot tail.
        ctx.fill(Path(r(-0.41, 1.4, 0.82, 0.2)), with: .color(Paper.ink))
        var tail = Path()
        tail.move(to: CGPoint(x: cx - 0.36 * u, y: top + 1.58 * u))
        tail.addLine(to: CGPoint(x: cx - 0.44 * u, y: top + 1.86 * u))
        tail.addLine(to: CGPoint(x: cx - 0.28 * u, y: top + 1.84 * u))
        tail.addLine(to: CGPoint(x: cx - 0.24 * u, y: top + 1.58 * u))
        ctx.fill(tail, with: .color(Paper.ink))

        // Arms: sleeve then skin.
        func arm(_ x: Double, _ y: Double, _ len: Double) {
            ctx.fill(Path(roundedRect: r(x, y, 0.18, len), cornerRadius: 0.09 * u), with: .color(skin))
            ctx.fill(Path(roundedRect: r(x - 0.01, y, 0.2, len * 0.42), cornerRadius: 0.09 * u), with: .color(shirt))
        }
        for (side, a) in [(-1.0, arms.left), (1.0, arms.right)] {
            let x = side < 0 ? -0.55 : 0.37
            switch a {
            case .down: arm(x, 0.72, 0.74)
            case .up:
                ctx.fill(Path(roundedRect: r(x, -0.18, 0.18, 0.9), cornerRadius: 0.09 * u), with: .color(skin))
                ctx.fill(Path(roundedRect: r(x - 0.01, 0.4, 0.2, 0.36), cornerRadius: 0.09 * u), with: .color(shirt))
            case .linked: break
            }
        }

        // Neck and head: faceless, with a soft side shadow.
        ctx.fill(Path(r(-0.07, 0.46, 0.14, 0.2)), with: .color(skin.mix(with: .black, by: 0.08)))
        let head = Path(ellipseIn: r(-0.17, 0.08, 0.34, 0.42))
        ctx.fill(head, with: .color(skin))
        ctx.fill(Path(ellipseIn: r(0.02, 0.1, 0.15, 0.38)), with: .color(.black.opacity(0.07)))

        // Hair or the enxaneta's helmet.
        if enxaneta {
            var helmet = Path()
            helmet.addArc(center: CGPoint(x: cx, y: top + 0.26 * u), radius: 0.2 * u, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            helmet.closeSubpath()
            ctx.fill(helmet, with: .color(Color(white: 0.95)))
            ctx.stroke(helmet, with: .color(.black.opacity(0.15)), lineWidth: max(0.6, u * 0.03))
        } else {
            var cap = Path()
            cap.addArc(center: CGPoint(x: cx, y: top + 0.24 * u), radius: 0.18 * u, startAngle: .degrees(195), endAngle: .degrees(-15), clockwise: false)
            cap.closeSubpath()
            ctx.fill(cap, with: .color(hair))
            if index % 3 == 1 {  // a bun for some
                ctx.fill(Path(ellipseIn: r(-0.27, 0.12, 0.13, 0.13)), with: .color(hair))
            }
        }
        if part == .all { drawLinkedArms(ctx, arms: arms, cx: cx, top: top, u: u, skin: skin, shirt: shirt) }
    }

    /// Arms over the neighbours' shoulders: from the shoulder, arching a little, the hand resting beside
    /// the neighbour's neck. Cut paper like the rest: a white edge, the sleeve, then skin and a hand.
    private static func drawLinkedArms(_ ctx: GraphicsContext, arms: Arms, cx: CGFloat, top: CGFloat, u: CGFloat,
                                       skin: Color, shirt: Color) {
        for (side, a) in [(-1.0, arms.left), (1.0, arms.right)] {
            guard case .linked(let reach) = a else { continue }
            let from = CGPoint(x: cx + side * 0.36 * u, y: top + 0.8 * u)
            let to = CGPoint(x: cx + reach * u, y: top + 0.7 * u)
            var path = Path()
            path.move(to: from)
            path.addQuadCurve(to: to, control: CGPoint(x: (from.x + to.x) / 2, y: top + 0.6 * u))
            let thick = 0.18 * u
            ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: thick + max(1.2, u * 0.09), lineCap: .round))
            ctx.stroke(path, with: .color(skin), style: StrokeStyle(lineWidth: thick, lineCap: .round))
            ctx.stroke(path.trimmedPath(from: 0, to: 0.45), with: .color(shirt),
                       style: StrokeStyle(lineWidth: thick + 0.02 * u, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: to.x - 0.11 * u, y: to.y - 0.09 * u, width: 0.22 * u, height: 0.2 * u)),
                     with: .color(skin))
        }
    }

    static func drawBanner(_ id: String, ctx: GraphicsContext, w: CGFloat, h: CGFloat) {
        guard id != "banner.none" else { return }
        func y(_ t: CGFloat) -> CGFloat { h * 0.18 + (h * 0.12) * 4 * t * (1 - t) - h * 0.02 * t }
        var line = Path()
        line.move(to: CGPoint(x: 0, y: h * 0.18))
        line.addQuadCurve(to: CGPoint(x: w, y: h * 0.16), control: CGPoint(x: w / 2, y: h * 0.30))
        let leaf = Color(red: 0.30, green: 0.55, blue: 0.36)
        ctx.stroke(line, with: .color(id == "banner.garlands" ? leaf : Paper.ink.opacity(0.35)), lineWidth: id == "banner.garlands" ? 3 : 1)
        let step: CGFloat = switch id {
        case "banner.fanalets": 40
        case "banner.estels", "banner.roses": 30
        case "banner.llums": 16
        case "banner.gracia": 14
        default: 22
        }
        let n = Int(w / step)
        for k in 0..<n {
            let t: CGFloat = (CGFloat(k) + 0.5) / CGFloat(n)
            let px = w * t, py = y(t)
            switch id {
            case "banner.flags":
                let colours = [Paper.coral, Paper.sky, Paper.gold, Color(red: 0.30, green: 0.55, blue: 0.36)]
                let r = CGRect(x: px - 6, y: py, width: 12, height: 15)
                ctx.fill(Path(r), with: .color(colours[k % 4]))
                ctx.stroke(Path(r), with: .color(.white), lineWidth: 1)
            case "banner.garlands":
                for d in [-5.0, 0, 5] {
                    ctx.fill(Path(ellipseIn: CGRect(x: px + d - 3, y: py - 2 + abs(d) * 0.3, width: 7, height: 5)), with: .color(leaf))
                }
                if k % 3 == 0 {
                    ctx.fill(Path(ellipseIn: CGRect(x: px - 3, y: py + 2, width: 6, height: 6)), with: .color(Paper.coral))
                }
            case "banner.fanalets":
                var string = Path(); string.move(to: CGPoint(x: px, y: py)); string.addLine(to: CGPoint(x: px, y: py + 5))
                ctx.stroke(string, with: .color(Paper.ink.opacity(0.4)), lineWidth: 1)
                let body = CGRect(x: px - 7, y: py + 5, width: 14, height: 16)
                ctx.fill(Path(roundedRect: body, cornerRadius: 6), with: .color(k % 2 == 0 ? Color(red: 0.95, green: 0.55, blue: 0.25) : Paper.coral))
                ctx.fill(Path(ellipseIn: body.insetBy(dx: 4, dy: 5)), with: .color(Color(red: 1, green: 0.9, blue: 0.6).opacity(0.8)))
                ctx.stroke(Path(roundedRect: body, cornerRadius: 6), with: .color(.white), lineWidth: 1)
            case "banner.estels":
                // Paper stars on threads of different lengths.
                let drop: CGFloat = [4, 12, 7, 15][k % 4]
                var thread = Path(); thread.move(to: CGPoint(x: px, y: py)); thread.addLine(to: CGPoint(x: px, y: py + drop))
                ctx.stroke(thread, with: .color(Paper.ink.opacity(0.35)), lineWidth: 1)
                let star = Self.star(center: CGPoint(x: px, y: py + drop + 8), outer: 9, inner: 4)
                ctx.fill(star, with: .color(k % 3 == 1 ? Color(red: 0.96, green: 0.94, blue: 0.86) : Paper.gold))
                ctx.stroke(star, with: .color(.white), lineWidth: 1)
            case "banner.roses":
                // A red rose, then a little book, in turn.
                if k % 2 == 0 {
                    let leaf = Color(red: 0.30, green: 0.55, blue: 0.36)
                    ctx.fill(Path(ellipseIn: CGRect(x: px - 9, y: py + 4, width: 8, height: 5)), with: .color(leaf))
                    ctx.fill(Path(ellipseIn: CGRect(x: px + 1, y: py + 4, width: 8, height: 5)), with: .color(leaf))
                    ctx.fill(Path(ellipseIn: CGRect(x: px - 7, y: py - 2, width: 14, height: 13)), with: .color(Color(red: 0.80, green: 0.14, blue: 0.20)))
                    var swirl = Path(); swirl.addArc(center: CGPoint(x: px, y: py + 4.5), radius: 3.5, startAngle: .degrees(0), endAngle: .degrees(270), clockwise: false)
                    ctx.stroke(swirl, with: .color(Color(red: 0.55, green: 0.06, blue: 0.12)), lineWidth: 1.2)
                } else {
                    let book = CGRect(x: px - 7, y: py + 1, width: 14, height: 11)
                    ctx.fill(Path(book), with: .color(k % 4 == 1 ? Paper.sky : Paper.gold))
                    var spine = Path(); spine.move(to: CGPoint(x: px, y: book.minY)); spine.addLine(to: CGPoint(x: px, y: book.maxY))
                    ctx.stroke(spine, with: .color(.white), lineWidth: 1.2)
                    ctx.stroke(Path(book), with: .color(.white), lineWidth: 1)
                }
            case "banner.gracia":
                // Gràcia's street decorations: long cut-paper strips and paper flowers.
                let colours = [Paper.coral, Paper.gold, Paper.sky, Color(red: 0.30, green: 0.55, blue: 0.36), Color(red: 0.52, green: 0.38, blue: 0.66)]
                let len: CGFloat = 16 + CGFloat((k * 7) % 4) * 5
                ctx.fill(Path(CGRect(x: px - 3, y: py, width: 6, height: len)), with: .color(colours[k % 5]))
                if k % 3 == 0 {
                    for a in 0..<5 {
                        let t = Double(a) / 5 * 2 * .pi
                        ctx.fill(Path(ellipseIn: CGRect(x: px + cos(t) * 5 - 3.5, y: py + len + sin(t) * 5 - 3.5, width: 7, height: 7)), with: .color(colours[(k + 2) % 5]))
                    }
                    ctx.fill(Path(ellipseIn: CGRect(x: px - 2.5, y: py + len - 2.5, width: 5, height: 5)), with: .color(.white))
                }
            case "banner.llums":
                // A string of warm bulbs with a soft glow.
                let c = CGPoint(x: px, y: py + 6)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 9, y: c.y - 9, width: 18, height: 18)),
                         with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.85, blue: 0.5).opacity(0.55), .clear]), center: c, startRadius: 1, endRadius: 9))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3, y: c.y - 4, width: 6, height: 8)), with: .color(Color(red: 1, green: 0.88, blue: 0.56)))
            default:
                // Bunting; gold for the Carregat trophy.
                let colours = id == "trophy.carregat" ? [Paper.gold, Paper.gold, Paper.card] : [Paper.coral, Paper.gold, Paper.card]
                var flag = Path()
                flag.move(to: CGPoint(x: px - 7, y: py)); flag.addLine(to: CGPoint(x: px + 7, y: py)); flag.addLine(to: CGPoint(x: px, y: py + 14)); flag.closeSubpath()
                ctx.fill(flag, with: .color(colours[k % 3]))
                ctx.stroke(flag, with: .color(.white), lineWidth: 1)
            }
        }
    }
}

extension Casteller {
    /// A five-pointed paper star.
    static func star(center c: CGPoint, outer: CGFloat, inner: CGFloat) -> Path {
        var p = Path()
        for i in 0..<10 {
            let r = i % 2 == 0 ? outer : inner
            let a = Double(i) / 10 * 2 * .pi - .pi / 2
            let pt = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

extension Color {
    /// Blend toward another colour. Simple RGB mix, fine for paper tints.
    func mix(with other: Color, by t: Double) -> Color {
        let a = UIColor(self), b = UIColor(other)
        var (r1, g1, b1, a1): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        var (r2, g2, b2, a2): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let t = CGFloat(t)
        return Color(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t, blue: b1 + (b2 - b1) * t, opacity: a1 + (a2 - a1) * t)
    }
}
