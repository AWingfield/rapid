import SwiftUI
import Game

// The forn in cut paper: flat layered shapes with a white die-cut edge and a hard offset shadow,
// like the plaça and the castellers. Fixed shapes, no randomness, so a loaf always looks the same.

enum Bakery {
    static let crust = Color(red: 0.89, green: 0.65, blue: 0.29)
    static let crustDeep = Color(red: 0.73, green: 0.46, blue: 0.18)
    static let flour = Color(red: 0.97, green: 0.89, blue: 0.74)
    static let wood = Color(red: 0.48, green: 0.32, blue: 0.20)
    static let brick = Paper.coral
    static let brickDeep = Color(red: 0.56, green: 0.17, blue: 0.13)
    static let mouth = Color(red: 0.17, green: 0.15, blue: 0.14)
    static let flame = Color(red: 0.91, green: 0.45, blue: 0.17)
    static let green = Color(red: 0.24, green: 0.55, blue: 0.37)
    static let kraft = Paper.kraft
    static let scrap = Color(red: 0.95, green: 0.90, blue: 0.80)

    static func colours(_ loaf: Loaf) -> (top: Color, under: Color) {
        switch loaf {
        case .golden, .ensaimada: (crust, crustDeep)
        case .pale: (Color(red: 0.93, green: 0.79, blue: 0.56), Color(red: 0.80, green: 0.61, blue: 0.36))
        case .dark: (Color(red: 0.70, green: 0.43, blue: 0.18), Color(red: 0.48, green: 0.28, blue: 0.12))
        case .burnt: (Color(red: 0.28, green: 0.20, blue: 0.15), Color(red: 0.14, green: 0.10, blue: 0.07))
        }
    }
}

/// A loaf's dome, drawn in a 120 × 80 box.
struct LoafShape: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 120, sy = r.height / 80
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * sx, y: r.minY + y * sy) }
        var path = Path()
        path.move(to: p(8, 66))
        path.addQuadCurve(to: p(60, 14), control: p(6, 20))
        path.addQuadCurve(to: p(112, 66), control: p(114, 20))
        path.addQuadCurve(to: p(8, 66), control: p(60, 76))
        return path
    }
}

/// The darker underside of a loaf.
private struct LoafBase: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 120, sy = r.height / 80
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * sx, y: r.minY + y * sy) }
        var path = Path()
        path.move(to: p(9, 58))
        path.addQuadCurve(to: p(111, 58), control: p(60, 70))
        path.addLine(to: p(112, 66))
        path.addQuadCurve(to: p(8, 66), control: p(60, 76))
        path.closeSubpath()
        return path
    }
}

/// One loaf, or an ensaïmada for the Especial. The scoring cut leans like an accent.
struct LoafView: View {
    let loaf: Loaf
    /// Width; the height follows.
    var width: CGFloat = 60

    var body: some View {
        Group {
            if loaf == .ensaimada { Ensaimada() } else { loafBody }
        }
        .frame(width: width, height: width * 2 / 3)
        .accessibilityHidden(true)
    }

    private var loafBody: some View {
        let c = Bakery.colours(loaf)
        let lw = max(1.5, width / 40)
        return ZStack {
            LoafShape().fill(.black.opacity(0.25)).offset(x: lw * 1.2, y: lw * 1.6)
            LoafShape().fill(c.top)
            LoafBase().fill(c.under)
            if loaf != .burnt {
                // The cut: an acute accent.
                Canvas { ctx, size in
                    var cut = Path()
                    cut.move(to: CGPoint(x: size.width * 0.38, y: size.height * 0.60))
                    cut.addLine(to: CGPoint(x: size.width * 0.62, y: size.height * 0.32))
                    ctx.stroke(cut, with: .color(Bakery.flour), style: StrokeStyle(lineWidth: size.width / 18, lineCap: .round))
                    for (x, y, r) in [(0.28, 0.46, 0.012), (0.72, 0.52, 0.011), (0.60, 0.70, 0.010), (0.45, 0.30, 0.009)] {
                        ctx.fill(Path(ellipseIn: CGRect(x: size.width * x, y: size.height * y, width: size.width * r * 2, height: size.width * r * 2)),
                                 with: .color(Bakery.flour.opacity(0.8)))
                    }
                }
            } else {
                // Smoke-black, with a curl of smoke.
                Canvas { ctx, size in
                    var s = Path()
                    s.move(to: CGPoint(x: size.width * 0.5, y: size.height * 0.18))
                    s.addCurve(to: CGPoint(x: size.width * 0.56, y: -size.height * 0.05),
                               control1: CGPoint(x: size.width * 0.40, y: size.height * 0.08),
                               control2: CGPoint(x: size.width * 0.64, y: size.height * 0.04))
                    ctx.stroke(s, with: .color(.gray.opacity(0.6)), style: StrokeStyle(lineWidth: size.width / 30, lineCap: .round))
                }
            }
            LoafShape().stroke(.white, lineWidth: lw)
        }
    }
}

/// The Especial's prize: a coiled ensaïmada dusted with sugar.
private struct Ensaimada: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let base = CGRect(x: w * 0.04, y: h * 0.30, width: w * 0.92, height: h * 0.62)
            ctx.fill(Path(ellipseIn: base.offsetBy(dx: w * 0.02, dy: h * 0.04)), with: .color(.black.opacity(0.25)))
            ctx.fill(Path(ellipseIn: base), with: .color(Bakery.crustDeep))
            let top = base.insetBy(dx: w * 0.01, dy: h * 0.02).offsetBy(dx: 0, dy: -h * 0.06)
            ctx.fill(Path(ellipseIn: top), with: .color(Bakery.crust))
            // The coil.
            var coil = Path()
            let c = CGPoint(x: top.midX, y: top.midY)
            for i in 0...120 {
                let t = Double(i) / 120 * 3.2 * .pi * 2
                let r = 0.04 + 0.96 * Double(i) / 120
                let p = CGPoint(x: c.x + cos(t) * top.width / 2 * r * 0.92, y: c.y + sin(t) * top.height / 2 * r * 0.88)
                if i == 0 { coil.move(to: p) } else { coil.addLine(to: p) }
            }
            ctx.stroke(coil, with: .color(Bakery.crustDeep), style: StrokeStyle(lineWidth: w / 45, lineCap: .round))
            // Sugar.
            for i in 0..<36 {
                let a = Double(i) * 2.399, r = sqrt(Double(i) / 36)
                let p = CGPoint(x: c.x + cos(a) * top.width / 2 * r * 0.9, y: c.y + sin(a) * top.height / 2 * r * 0.85)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: w / 50, height: w / 50)), with: .color(.white))
            }
            ctx.stroke(Path(ellipseIn: top), with: .color(.white), lineWidth: max(1.5, w / 40))
        }
    }
}

/// The oven: a paper brick arch with a fire that grows as the oven heats.
struct OvenView: View {
    /// 0 to 3.
    let heat: Int

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            func arch(_ inset: Double, top: Double) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: inset, y: h))
                p.addLine(to: CGPoint(x: inset, y: h * 0.58))
                p.addQuadCurve(to: CGPoint(x: w - inset, y: h * 0.58), control: CGPoint(x: w / 2, y: top))
                p.addLine(to: CGPoint(x: w - inset, y: h))
                p.closeSubpath()
                return p
            }
            let outer = arch(w * 0.05, top: -h * 0.42)
            ctx.fill(outer.offsetBy(dx: 4, dy: 5), with: .color(.black.opacity(0.22)))
            ctx.fill(outer, with: .color(Bakery.brick))
            // Brick courses.
            for k in 1...3 {
                let y = h * (0.62 + Double(k) * 0.09)
                var line = Path()
                line.move(to: CGPoint(x: w * 0.05, y: y)); line.addLine(to: CGPoint(x: w * 0.95, y: y))
                ctx.stroke(line, with: .color(Bakery.brickDeep.opacity(0.6)), lineWidth: 2)
            }
            var rim = Path()
            rim.move(to: CGPoint(x: w * 0.14, y: h * 0.6))
            rim.addQuadCurve(to: CGPoint(x: w * 0.86, y: h * 0.6), control: CGPoint(x: w / 2, y: -h * 0.18))
            ctx.stroke(rim, with: .color(Bakery.brickDeep), style: StrokeStyle(lineWidth: 3, dash: [12, 6]))
            ctx.stroke(outer, with: .color(.white), lineWidth: 3)
            let mouth = arch(w * 0.27, top: h * 0.02)
            ctx.fill(mouth, with: .color(Bakery.mouth))
            // Glow and fire.
            let f = 0.75 + Double(heat) * 0.28
            let base = h
            var back = Path()
            back.move(to: CGPoint(x: w * 0.32, y: base))
            for (i, x) in stride(from: 0.32, through: 0.68, by: 0.06).enumerated() {
                let peak = base - h * (i.isMultiple(of: 2) ? 0.30 : 0.18) * f
                back.addQuadCurve(to: CGPoint(x: w * (x + 0.06), y: base - h * 0.08 * f), control: CGPoint(x: w * (x + 0.03), y: peak))
            }
            back.addLine(to: CGPoint(x: w * 0.68, y: base)); back.closeSubpath()
            ctx.fill(back, with: .color(Bakery.crust))
            var front = Path()
            front.move(to: CGPoint(x: w * 0.38, y: base))
            front.addQuadCurve(to: CGPoint(x: w * 0.5, y: base - h * 0.06 * f), control: CGPoint(x: w * 0.42, y: base - h * 0.24 * f))
            front.addQuadCurve(to: CGPoint(x: w * 0.62, y: base), control: CGPoint(x: w * 0.58, y: base - h * 0.26 * f))
            front.closeSubpath()
            ctx.fill(front, with: .color(Bakery.flame))
            ctx.fill(Path(CGRect(x: 0, y: h - 6, width: w, height: 6)), with: .color(Bakery.wood))
        }
        .accessibilityHidden(true)
    }
}

/// A scrap torn from a paper bakery bag: ragged edges, the same tear every time for the same seed.
struct TornScrap: Shape {
    let seed: Int
    func path(in r: CGRect) -> Path {
        var g = UInt64(truncatingIfNeeded: seed &* 2_654_435_761 &+ 17)
        func jitter(_ m: Double) -> Double {
            g = g &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double((g >> 33) % 1000) / 1000 * m
        }
        let j = min(r.width, r.height) * 0.09
        var pts: [CGPoint] = []
        let n = 5
        for i in 0...n { pts.append(CGPoint(x: r.minX + r.width * Double(i) / Double(n), y: r.minY + jitter(j))) }
        for i in 1..<4 { pts.append(CGPoint(x: r.maxX - jitter(j), y: r.minY + r.height * Double(i) / 4)) }
        for i in stride(from: n, through: 0, by: -1) { pts.append(CGPoint(x: r.minX + r.width * Double(i) / Double(n), y: r.maxY - jitter(j))) }
        for i in stride(from: 3, through: 1, by: -1) { pts.append(CGPoint(x: r.minX + jitter(j), y: r.minY + r.height * Double(i) / 4)) }
        var p = Path()
        p.addLines(pts)
        p.closeSubpath()
        return p
    }
}

/// A wooden shelf with loaves on it: the batch so far, or the forn's window.
struct LoafShelf: View {
    /// One entry per place on the shelf; nil is an empty spot.
    let loaves: [Loaf?]
    var loafWidth: CGFloat = 36

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(loaves.enumerated()), id: \.offset) { _, l in
                    Group {
                        if let l { LoafView(loaf: l, width: loafWidth).transition(.scale.combined(with: .opacity)) }
                        else { Capsule().fill(.black.opacity(0.1)).frame(width: loafWidth * 0.7, height: 5) }
                    }
                    .frame(maxWidth: .infinity, minHeight: loafWidth * 2 / 3, alignment: .bottom)
                }
            }
            .padding(.horizontal, 6)
            RoundedRectangle(cornerRadius: 2).fill(Bakery.wood).frame(height: 10)
                .overlay(RoundedRectangle(cornerRadius: 2).stroke(.white.opacity(0.7), lineWidth: 1.5))
                .shadow(color: .black.opacity(0.2), radius: 0, x: 0, y: 4)
        }
    }
}

// MARK: - Shop fronts on the plaça

/// Colours for the shop fronts that stand on the plaça: an old-town bakery and a green newspaper kiosk.
enum Shopfront {
    static let wall = Color(red: 0.90, green: 0.75, blue: 0.52)
    static let quoin = Color(red: 0.95, green: 0.85, blue: 0.68)
    static let tile = Color(red: 0.78, green: 0.42, blue: 0.30)
    static let tileDeep = Color(red: 0.56, green: 0.25, blue: 0.18)
    static let paint = Color(red: 0.18, green: 0.35, blue: 0.26)
    static let paintDeep = Color(red: 0.14, green: 0.28, blue: 0.23)
    static let paintLine = Color(red: 0.24, green: 0.48, blue: 0.37)
    static let shutter = Color(red: 0.24, green: 0.55, blue: 0.37)
    static let glow = Color(red: 0.97, green: 0.87, blue: 0.66)
    static let lamp = Color(red: 0.96, green: 0.77, blue: 0.42)
    static let glass = Color(red: 0.16, green: 0.18, blue: 0.27)
    static let iron = Color(red: 0.17, green: 0.15, blue: 0.14)
    static let metal = Color(red: 0.62, green: 0.60, blue: 0.58)
    static let metalDeep = Color(red: 0.42, green: 0.40, blue: 0.39)
    static let signGold = Color(red: 0.95, green: 0.82, blue: 0.48)
    static let chalkboard = Color(red: 0.18, green: 0.23, blue: 0.20)
}

/// The bakery's building behind its shop front: plaster wall, stone corners, a tiled roof edge, and an upper
/// floor with green shutters and an iron balcony. The shop front is laid over the lower part.
struct BakeryFacade: View {
    /// Height of the roof edge and upper floor; the shop front starts below it.
    static let upperFloor: CGFloat = 124

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let wall = CGRect(x: 8, y: 14, width: w - 16, height: h - 14)
            ctx.fill(Path(wall), with: .color(Shopfront.wall))
            ctx.stroke(Path(wall), with: .color(.white), lineWidth: 3)
            // Stone corners, up the upper floor.
            for k in 0..<4 {
                let bw: CGFloat = k.isMultiple(of: 2) ? 22 : 14
                let y = 30 + CGFloat(k) * 24
                ctx.fill(Path(CGRect(x: wall.minX + 1.5, y: y, width: bw, height: 20)), with: .color(Shopfront.quoin))
                ctx.fill(Path(CGRect(x: wall.maxX - 1.5 - bw, y: y, width: bw, height: 20)), with: .color(Shopfront.quoin))
            }
            // Roof edge: a dark beam, then a row of round tile ends.
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: 8), cornerRadius: 3), with: .color(Shopfront.tileDeep))
            let band = CGRect(x: 0, y: 6, width: w, height: 16)
            ctx.fill(Path(roundedRect: band, cornerRadius: 3), with: .color(Shopfront.tile.mix(with: Shopfront.tileDeep, by: 0.3)))
            ctx.stroke(Path(roundedRect: band, cornerRadius: 3), with: .color(.white), lineWidth: 2)
            var x: CGFloat = 6
            while x < w {
                ctx.fill(Path(ellipseIn: CGRect(x: x - 8, y: 14, width: 16, height: 16)), with: .color(Shopfront.tile))
                x += 18
            }
            // Two windows with shutters open. The left one is lit and has the balcony.
            for (i, cx) in [w * 0.30, w * 0.70].enumerated() {
                let win = CGRect(x: cx - 33, y: 36, width: 66, height: 64)
                ctx.fill(Path(win), with: .color(Shopfront.glass))
                if i == 0 {
                    ctx.fill(Path(win.insetBy(dx: 4, dy: 4)), with: .color(Shopfront.lamp.opacity(0.9)))
                    var bars = Path()
                    bars.move(to: CGPoint(x: win.midX, y: win.minY + 4)); bars.addLine(to: CGPoint(x: win.midX, y: win.maxY - 4))
                    bars.move(to: CGPoint(x: win.minX + 4, y: win.midY - 4)); bars.addLine(to: CGPoint(x: win.maxX - 4, y: win.midY - 4))
                    ctx.stroke(bars, with: .color(Bakery.wood), lineWidth: 3)
                } else {
                    var bar = Path()
                    bar.move(to: CGPoint(x: win.midX, y: win.minY + 4)); bar.addLine(to: CGPoint(x: win.midX, y: win.maxY - 4))
                    ctx.stroke(bar, with: .color(Bakery.wood), lineWidth: 3)
                }
                ctx.stroke(Path(win), with: .color(.white), lineWidth: 2.5)
                for sx in [win.minX - 21, win.maxX + 1] {
                    let s = CGRect(x: sx, y: win.minY - 2, width: 20, height: win.height + 4)
                    ctx.fill(Path(s), with: .color(Shopfront.shutter))
                    var slats = Path()
                    var sy = s.minY + 5
                    while sy < s.maxY - 3 { slats.move(to: CGPoint(x: s.minX + 2, y: sy)); slats.addLine(to: CGPoint(x: s.maxX - 2, y: sy)); sy += 7 }
                    ctx.stroke(slats, with: .color(Shopfront.paint.opacity(0.7)), lineWidth: 1.5)
                    ctx.stroke(Path(s), with: .color(.white), lineWidth: 1.5)
                }
                if i == 0 {
                    // Iron balcony with a pot of geraniums.
                    let rail = CGRect(x: win.minX - 14, y: win.maxY - 18, width: win.width + 28, height: 18)
                    var iron = Path()
                    iron.move(to: CGPoint(x: rail.minX, y: rail.maxY)); iron.addLine(to: CGPoint(x: rail.minX, y: rail.minY))
                    iron.addLine(to: CGPoint(x: rail.maxX, y: rail.minY)); iron.addLine(to: CGPoint(x: rail.maxX, y: rail.maxY))
                    var bx = rail.minX + 8
                    while bx < rail.maxX - 4 { iron.move(to: CGPoint(x: bx, y: rail.minY)); iron.addLine(to: CGPoint(x: bx, y: rail.maxY)); bx += 10 }
                    ctx.stroke(iron, with: .color(Shopfront.iron), lineWidth: 2)
                    ctx.fill(Path(CGRect(x: rail.minX - 2, y: rail.maxY, width: rail.width + 4, height: 6)), with: .color(Shopfront.iron))
                    let pot = CGRect(x: rail.maxX - 26, y: rail.minY - 12, width: 18, height: 12)
                    ctx.fill(Path(pot), with: .color(Shopfront.tile))
                    for (dx, dy, r, c) in [(3.0, -4.0, 5.0, Paper.wrong), (11, -7, 5, Paper.coral), (16, -2, 4, Paper.wrong), (8, 0, 4, Shopfront.shutter)] {
                        ctx.fill(Path(ellipseIn: CGRect(x: pot.minX + dx - r, y: pot.minY + dy - r, width: r * 2, height: r * 2)), with: .color(c))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A painted shop sign: gilt letters on a board, with a thin gold line inside the edge.
struct ShopSign: View {
    let text: String
    var board: Color = Shopfront.paint
    var letters: Color = Shopfront.signGold
    var line: Color = Paper.gold

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: 21, weight: .black, design: .serif))
            .tracking(4)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(letters)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(RoundedRectangle(cornerRadius: 3).stroke(line, lineWidth: 1.5).padding(5))
            .background(RoundedRectangle(cornerRadius: 4).fill(board))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(.white, lineWidth: 3))
            .accessibilityAddTraits(.isHeader)
    }
}

/// A striped awning fixed to the wall, sloping out over the window; rolled up when the shop is shut.
struct WallAwning: View {
    var colour: Color = Bakery.green
    var rolled = false
    var stripes = 10

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            ctx.fill(Path(roundedRect: CGRect(x: 10, y: 0, width: w - 20, height: 6), cornerRadius: 2), with: .color(Shopfront.iron))
            if rolled {
                let roll = CGRect(x: 14, y: 6, width: w - 28, height: 14)
                ctx.fill(Path(roundedRect: roll, cornerRadius: 7), with: .color(colour))
                for i in 0..<stripes where !i.isMultiple(of: 2) {
                    let x = roll.minX + roll.width * CGFloat(i) / CGFloat(stripes)
                    ctx.fill(Path(CGRect(x: x, y: roll.minY + 1, width: roll.width / CGFloat(stripes), height: roll.height - 2)), with: .color(ShareCard.cream))
                }
                ctx.stroke(Path(roundedRect: roll, cornerRadius: 7), with: .color(.white), lineWidth: 2)
                return
            }
            let top: CGFloat = 6, bottom: CGFloat = 40
            let t0: CGFloat = 16, t1 = w - 16, b0: CGFloat = 0, b1 = w
            for i in 0..<stripes {
                let f0 = CGFloat(i) / CGFloat(stripes), f1 = CGFloat(i + 1) / CGFloat(stripes)
                let c = i.isMultiple(of: 2) ? colour : ShareCard.cream
                var p = Path()
                p.move(to: CGPoint(x: t0 + (t1 - t0) * f0, y: top))
                p.addLine(to: CGPoint(x: t0 + (t1 - t0) * f1, y: top))
                p.addLine(to: CGPoint(x: b0 + (b1 - b0) * f1, y: bottom))
                p.addLine(to: CGPoint(x: b0 + (b1 - b0) * f0, y: bottom))
                p.closeSubpath()
                ctx.fill(p, with: .color(c))
                let x0 = b0 + (b1 - b0) * f0, x1 = b0 + (b1 - b0) * f1
                ctx.fill(Path(ellipseIn: CGRect(x: x0, y: bottom - (x1 - x0) * 0.4, width: x1 - x0, height: (x1 - x0) * 0.8)), with: .color(c))
            }
            var edge = Path()
            edge.move(to: CGPoint(x: 0, y: bottom)); edge.addLine(to: CGPoint(x: w, y: bottom))
            ctx.stroke(edge, with: .color(.black.opacity(0.12)), lineWidth: 2)
        }
        .frame(height: rolled ? 22 : 54)
        .accessibilityHidden(true)
    }
}

/// The bakery window: warm inside, the oven glowing at the back, loaves on two shelves.
struct BakeryWindow: View {
    let loaves: [Loaf]

    var body: some View {
        ZStack(alignment: .bottom) {
            Shopfront.glow
            OvenView(heat: 1)
                .frame(width: 124, height: 84)
                .padding(.bottom, 2)
            VStack(spacing: 0) {
                shelf(Array(loaves.prefix(3)))
                Spacer(minLength: 0)
                ZStack(alignment: .bottom) {
                    plank
                    HStack(alignment: .bottom) {
                        ForEach(Array(loaves.dropFirst(3).prefix(2).enumerated()), id: \.offset) { i, l in
                            if i == 1 { Spacer(minLength: 0) }
                            LoafView(loaf: l, width: 40).padding(.bottom, 8)
                        }
                    }
                    .padding(.horizontal, 6)
                }
                .padding(.bottom, 26)
            }
            .padding(.top, 10)
            .padding(.horizontal, 6)
            // Shine on the glass.
            Canvas { ctx, size in
                for (x, s) in [(0.06, 26.0), (0.62, 16.0)] {
                    var p = Path()
                    p.move(to: CGPoint(x: size.width * x, y: 8)); p.addLine(to: CGPoint(x: size.width * x + s, y: 8))
                    p.addLine(to: CGPoint(x: size.width * x + 4, y: 8 + s * 1.2)); p.closeSubpath()
                    ctx.fill(p, with: .color(.white.opacity(0.5)))
                }
            }
        }
        .clipShape(Rectangle())
        .overlay(Rectangle().stroke(.white, lineWidth: 2))
        .accessibilityHidden(true)
    }

    private var plank: some View {
        RoundedRectangle(cornerRadius: 2).fill(Bakery.wood).frame(height: 8)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(.white.opacity(0.8), lineWidth: 1.5))
    }

    private func shelf(_ ls: [Loaf]) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(ls.enumerated()), id: \.offset) { _, l in
                    LoafView(loaf: l, width: 42).frame(maxWidth: .infinity)
                }
            }
            plank
        }
    }
}

/// The shop door: a glass top showing the warm inside, a panel below, a brass knob, and a card on a string.
struct ShopDoor: View {
    var sign: String? = "OBERT"

    var body: some View {
        ZStack(alignment: .top) {
            Canvas { ctx, size in
                let r = CGRect(origin: .zero, size: size)
                ctx.fill(Path(r), with: .color(Shopfront.paintDeep))
                let glass = CGRect(x: 9, y: 9, width: size.width - 18, height: size.height * 0.5)
                ctx.fill(Path(glass), with: .color(Shopfront.glow))
                var shine = Path()
                shine.move(to: CGPoint(x: glass.minX + 6, y: glass.minY + 8)); shine.addLine(to: CGPoint(x: glass.minX + 22, y: glass.minY + 8))
                shine.addLine(to: CGPoint(x: glass.minX + 8, y: glass.minY + 30)); shine.closeSubpath()
                ctx.fill(shine, with: .color(.white.opacity(0.5)))
                let panel = CGRect(x: 9, y: glass.maxY + 10, width: size.width - 18, height: size.height - glass.maxY - 20)
                ctx.stroke(Path(panel), with: .color(Shopfront.paintLine), lineWidth: 2)
                ctx.fill(Path(ellipseIn: CGRect(x: size.width - 16, y: glass.maxY + 14, width: 8, height: 8)), with: .color(Paper.gold))
                if sign != nil {
                    var string = Path()
                    string.move(to: CGPoint(x: size.width / 2 - 14, y: glass.minY + 4))
                    string.addLine(to: CGPoint(x: size.width / 2, y: glass.minY + 16))
                    string.addLine(to: CGPoint(x: size.width / 2 + 14, y: glass.minY + 4))
                    ctx.stroke(string, with: .color(Shopfront.iron), lineWidth: 1.2)
                }
                ctx.stroke(Path(r), with: .color(.white), lineWidth: 2)
            }
            if let sign {
                Text(verbatim: sign)
                    .font(.system(size: 9, weight: .heavy))
                    .tracking(1)
                    .foregroundStyle(Shopfront.paint)
                    .padding(.horizontal, 5).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 2).fill(ShareCard.cream))
                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(Shopfront.iron, lineWidth: 1))
                    .padding(.top, 25)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A metal roller shutter pulled down over a shop front.
struct RollerShutter: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Shopfront.metal))
            var y: CGFloat = 26
            while y < h - 12 {
                var l = Path(); l.move(to: CGPoint(x: 0, y: y)); l.addLine(to: CGPoint(x: w, y: y))
                ctx.stroke(l, with: .color(Shopfront.metalDeep.opacity(0.7)), lineWidth: 2)
                var hi = Path(); hi.move(to: CGPoint(x: 0, y: y + 2)); hi.addLine(to: CGPoint(x: w, y: y + 2))
                ctx.stroke(hi, with: .color(.white.opacity(0.25)), lineWidth: 1)
                y += 10
            }
            let housing = CGRect(x: -2, y: 0, width: w + 4, height: 20)
            ctx.fill(Path(roundedRect: housing, cornerRadius: 3), with: .color(Shopfront.metalDeep))
            ctx.stroke(Path(roundedRect: housing, cornerRadius: 3), with: .color(.white), lineWidth: 2)
            ctx.fill(Path(CGRect(x: 0, y: h - 10, width: w, height: 10)), with: .color(Shopfront.metalDeep))
            ctx.fill(Path(roundedRect: CGRect(x: w / 2 - 15, y: h - 18, width: 30, height: 8), cornerRadius: 2), with: .color(Shopfront.iron.opacity(0.7)))
        }
        .accessibilityHidden(true)
    }
}

/// The paper note taped to a closed shop: "Tancat", the lock, and what the shop is for.
struct TancatNote: View {
    let cleared: Int
    let needed: Int
    let line: LocalizedStringKey
    var tilt: Double = -3

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "Tancat").font(.system(.title2, design: .serif).weight(.black))
            TowerLock(cleared: cleared, needed: needed, onLight: true).scaleEffect(1.15).padding(.vertical, 2)
            Text(line).font(.footnote).foregroundStyle(Paper.softInk).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 14).padding(.top, 16).padding(.bottom, 12)
        .frame(maxWidth: 220)
        .background(Rectangle().fill(Paper.card))
        .overlay(alignment: .top) {
            Rectangle().fill(Color(red: 0.93, green: 0.86, blue: 0.67).opacity(0.9))
                .frame(width: 60, height: 16).rotationEffect(.degrees(-tilt * 1.4)).offset(y: -8)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.25), radius: 0, x: 2, y: 4)
        .rotationEffect(.degrees(tilt))
    }
}

/// A chalkboard propped on the street in front of a shop.
/// A shop front standing on the plaça floor: bottom-aligned, and shrunk evenly when the phone is too short
/// for it, so nothing ever runs off the bottom and nothing needs scrolling.
struct FitToHeight<Content: View>: View {
    let content: Content
    @State private var natural: CGFloat = 0

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        GeometryReader { geo in
            let scale = natural > 0 ? min(1, geo.size.height / natural) : 1
            content
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { natural = $0 }
                .scaleEffect(scale, anchor: .bottom)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
    }
}

struct Chalkboard: View {
    let title: String
    let line: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: title).font(.system(.subheadline, design: .serif).weight(.black)).foregroundStyle(Shopfront.signGold)
            Text(line).font(.caption.weight(.semibold)).foregroundStyle(Color(red: 0.96, green: 0.94, blue: 0.89))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(width: 178, alignment: .leading)
        .background(Rectangle().fill(Shopfront.chalkboard))
        .overlay(Rectangle().stroke(Color(red: 0.54, green: 0.36, blue: 0.22), lineWidth: 5))
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 0, x: 0, y: 4)
        .rotationEffect(.degrees(-2))
    }
}
