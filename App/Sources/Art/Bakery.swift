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

/// A striped paper awning with a scalloped edge.
struct StripedAwning: View {
    var colour: Color = Bakery.green
    var stripes = 10

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<stripes, id: \.self) { i in
                Rectangle().fill(i.isMultiple(of: 2) ? colour : ShareCard.cream)
            }
        }
        .frame(height: 30)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: 10))
        .overlay(alignment: .bottom) {
            HStack(spacing: 0) {
                ForEach(0..<stripes, id: \.self) { i in
                    Circle().fill(i.isMultiple(of: 2) ? colour : ShareCard.cream).frame(height: 14)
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
