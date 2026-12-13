import SwiftUI
import Game

/// The plaça behind the tower: sky, two rows of façades, what's beyond the roofs, and the banner.
/// The equipped plaça scene repaints all of it.
struct Plaça: View {
    @Environment(AppModel.self) private var app: AppModel?
    /// The banner strung across the plaça; the equipped one in the app, bunting in share pictures.
    var banner: String?
    /// The scene; the equipped one in the app, Tarda in share pictures.
    var scene: String?

    var body: some View {
        let banner = banner ?? app?.equipped(.banner) ?? "banner.bunting"
        let scene = scene ?? app?.equipped(.placa) ?? "placa.tarda"
        Canvas { ctx, size in
            PlaçaPainter(scene: scene).draw(ctx, size)
            Casteller.drawBanner(banner, ctx: ctx, w: size.width, h: size.height)
        }
        .accessibilityHidden(true)
    }
}

/// Draws one plaça scene. Fixed shapes, no randomness, so it looks the same every time.
struct PlaçaPainter {
    let scene: String

    private var night: Bool { scene == "placa.nit" || scene == "placa.revetlla" }

    /// Sky top and bottom.
    var sky: (Color, Color) {
        switch scene {
        case "placa.nit": (Color(red: 0.06, green: 0.07, blue: 0.18), Color(red: 0.22, green: 0.20, blue: 0.38))
        case "placa.revetlla": (Color(red: 0.08, green: 0.06, blue: 0.20), Color(red: 0.34, green: 0.20, blue: 0.36))
        case "placa.alba": (Color(red: 0.52, green: 0.54, blue: 0.76), Color(red: 0.99, green: 0.74, blue: 0.66))
        case "placa.hivern": (Color(red: 0.66, green: 0.75, blue: 0.84), Color(red: 0.93, green: 0.94, blue: 0.96))
        default: (Color(red: 0.56, green: 0.70, blue: 0.77), Color(red: 0.95, green: 0.86, blue: 0.72))
        }
    }

    private var wall: Color {
        switch scene {
        case "placa.nit", "placa.revetlla": Color(red: 0.36, green: 0.30, blue: 0.42)
        case "placa.alba": Color(red: 0.88, green: 0.60, blue: 0.50)
        case "placa.hivern": Color(red: 0.86, green: 0.70, blue: 0.50)
        case "placa.mar": Color(red: 0.90, green: 0.74, blue: 0.52)
        default: Color(red: 0.85, green: 0.64, blue: 0.36)
        }
    }

    func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        let (top, bottom) = sky
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        beyond(ctx, w, h)

        // Back row.
        var x = -10.0, i = 0
        while x < w {
            let bw = 48.0 + Double((i * 37) % 30)
            let bh = h * (0.42 + Double((i * 53) % 20) / 100)
            let r = CGRect(x: x, y: h - bh, width: bw, height: bh)
            ctx.fill(Path(r), with: .color(wall.opacity(night ? 0.75 : 0.45)))
            if scene == "placa.hivern" { snowCap(ctx, r, opacity: 0.8) }
            x += bw - 2; i += 1
        }
        if scene == "placa.gegants" { gegants(ctx, w, h) }

        // Front row with windows.
        x = -20; i = 0
        while x < w {
            let bw = 64.0 + Double((i * 29) % 26)
            let bh = h * (0.30 + Double((i * 41) % 14) / 100)
            let rect = CGRect(x: x, y: h - bh, width: bw, height: bh)
            ctx.fill(Path(rect), with: .color(wall.mix(with: .white, by: night ? 0.02 : 0.08)))
            ctx.stroke(Path(rect), with: .color(.white.opacity(night ? 0.35 : 0.8)), lineWidth: 1.5)
            if scene == "placa.hivern" { snowCap(ctx, rect, opacity: 1) }
            var wy = rect.minY + 12, k = 0
            while wy < rect.maxY - 26 {
                var wx = rect.minX + 10
                while wx < rect.maxX - 16 {
                    let lit = night && (i * 7 + k * 3) % 5 < 2
                    let win = Path(roundedRect: CGRect(x: wx, y: wy, width: 9, height: 14), cornerRadius: 4)
                    ctx.fill(win, with: .color(lit ? Color(red: 1, green: 0.84, blue: 0.48) : Paper.ink.opacity(night ? 0.45 : 0.28)))
                    wx += 20; k += 1
                }
                wy += 24
            }
            x += bw; i += 1
        }
        if scene == "placa.hivern" { snow(ctx, w, h) }
    }

    /// What's between the sky and the back roofs.
    private func beyond(_ ctx: GraphicsContext, _ w: Double, _ h: Double) {
        switch scene {
        case "placa.nit", "placa.revetlla":
            for k in 0..<40 {
                let x = unit(k, 1) * w, y = unit(k, 2) * h * 0.5
                let r = 0.8 + unit(k, 3) * 1.4
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.4 + unit(k, 4) * 0.5)))
            }
            if scene == "placa.nit" {
                // A paper crescent moon.
                let m = CGRect(x: w * 0.74, y: h * 0.08, width: 34, height: 34)
                var moon = Path(ellipseIn: m)
                moon = moon.subtracting(Path(ellipseIn: m.offsetBy(dx: 10, dy: -4)))
                ctx.fill(moon, with: .color(Color(red: 0.99, green: 0.93, blue: 0.74)))
            } else {
                fireworks(ctx, w, h)
            }
        case "placa.alba":
            let c = CGPoint(x: w * 0.3, y: h * 0.42)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 70, y: c.y - 70, width: 140, height: 140)),
                     with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.88, blue: 0.62).opacity(0.7), .clear]), center: c, startRadius: 20, endRadius: 70))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 24, y: c.y - 24, width: 48, height: 48)), with: .color(Color(red: 1, green: 0.90, blue: 0.66)))
            for k in 0..<3 {
                let r = CGRect(x: unit(k, 5) * w * 0.8, y: h * (0.10 + 0.08 * Double(k)), width: 70 + unit(k, 6) * 40, height: 12)
                ctx.fill(Path(roundedRect: r, cornerRadius: 6), with: .color(Color(red: 1, green: 0.82, blue: 0.80).opacity(0.75)))
            }
        case "placa.mar":
            let horizon = h * 0.36
            ctx.fill(Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)),
                     with: .linearGradient(Gradient(colors: [Color(red: 0.20, green: 0.50, blue: 0.64), Color(red: 0.14, green: 0.38, blue: 0.54)]),
                                           startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: h)))
            for k in 0..<6 {
                var wave = Path()
                let y = horizon + 8 + Double(k) * 9, x0 = unit(k, 7) * w * 0.7
                wave.move(to: CGPoint(x: x0, y: y)); wave.addLine(to: CGPoint(x: x0 + 30 + unit(k, 8) * 30, y: y))
                ctx.stroke(wave, with: .color(.white.opacity(0.5)), lineWidth: 1.5)
            }
            for (bx, s) in [(0.18, 1.0), (0.62, 0.8), (0.84, 0.6)] {
                let x = w * bx, y = horizon + 2
                var hull = Path()
                hull.move(to: CGPoint(x: x - 14 * s, y: y)); hull.addLine(to: CGPoint(x: x + 14 * s, y: y))
                hull.addLine(to: CGPoint(x: x + 9 * s, y: y + 6 * s)); hull.addLine(to: CGPoint(x: x - 9 * s, y: y + 6 * s)); hull.closeSubpath()
                var sail = Path()
                sail.move(to: CGPoint(x: x, y: y - 2)); sail.addLine(to: CGPoint(x: x, y: y - 26 * s)); sail.addLine(to: CGPoint(x: x + 14 * s, y: y - 2)); sail.closeSubpath()
                ctx.fill(hull, with: .color(Paper.ink.opacity(0.8)))
                ctx.fill(sail, with: .color(.white)); ctx.stroke(sail, with: .color(Paper.ink.opacity(0.3)), lineWidth: 1)
            }
        case "placa.muntanya":
            // Rounded rock pillars in two layers.
            for (layer, colour) in [(0, Color(red: 0.62, green: 0.58, blue: 0.70)), (1, Color(red: 0.48, green: 0.44, blue: 0.58))] {
                var p = Path()
                p.move(to: CGPoint(x: 0, y: h))
                let n = 9 + layer * 3
                for k in 0...n {
                    let x = w * Double(k) / Double(n)
                    let top = h * (layer == 0 ? 0.14 : 0.26) + unit(k + layer * 20, 9) * h * 0.14
                    let half = w / Double(n) / 2
                    p.addLine(to: CGPoint(x: x - half * 0.8, y: top + 14))
                    p.addQuadCurve(to: CGPoint(x: x + half * 0.8, y: top + 14), control: CGPoint(x: x, y: top - 12))
                }
                p.addLine(to: CGPoint(x: w, y: h)); p.closeSubpath()
                ctx.fill(p, with: .color(colour))
                ctx.stroke(p, with: .color(.white.opacity(0.5)), lineWidth: 1.5)
            }
        default:
            break
        }
    }

    private func fireworks(_ ctx: GraphicsContext, _ w: Double, _ h: Double) {
        let colours = [Paper.coral, Paper.gold, Color(red: 0.96, green: 0.94, blue: 0.86), Color(red: 0.55, green: 0.78, blue: 0.90)]
        for (k, (bx, by, r)) in [(0.22, 0.16, 34.0), (0.70, 0.10, 42.0), (0.50, 0.30, 26.0), (0.88, 0.32, 22.0)].enumerated() {
            let c = CGPoint(x: w * bx, y: h * by)
            for a in 0..<12 {
                let t = Double(a) / 12 * 2 * .pi
                var ray = Path()
                ray.move(to: CGPoint(x: c.x + cos(t) * r * 0.3, y: c.y + sin(t) * r * 0.3))
                ray.addLine(to: CGPoint(x: c.x + cos(t) * r, y: c.y + sin(t) * r))
                ctx.stroke(ray, with: .color(colours[k % 4]), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6)), with: .color(.white))
        }
    }

    /// The two gegants of La Mercè, standing over the back roofs.
    private func gegants(_ ctx: GraphicsContext, _ w: Double, _ h: Double) {
        for (gx, robe, crown) in [(0.2, Color(red: 0.56, green: 0.16, blue: 0.22), true), (0.8, Color(red: 0.18, green: 0.36, blue: 0.58), false)] {
            let x = w * gx, base = h * 0.95, top = h * 0.26
            let gh = base - top
            var body = Path()
            body.move(to: CGPoint(x: x - gh * 0.10, y: top + gh * 0.26))
            body.addLine(to: CGPoint(x: x + gh * 0.10, y: top + gh * 0.26))
            body.addLine(to: CGPoint(x: x + gh * 0.24, y: base)); body.addLine(to: CGPoint(x: x - gh * 0.24, y: base)); body.closeSubpath()
            ctx.fill(body, with: .color(robe)); ctx.stroke(body, with: .color(.white), lineWidth: 2)
            // Collar, arms, head, crown or hat.
            ctx.fill(Path(roundedRect: CGRect(x: x - gh * 0.13, y: top + gh * 0.24, width: gh * 0.26, height: gh * 0.05), cornerRadius: 4), with: .color(Paper.gold))
            for s in [-1.0, 1.0] {
                var arm = Path()
                arm.move(to: CGPoint(x: x + s * gh * 0.10, y: top + gh * 0.30))
                arm.addQuadCurve(to: CGPoint(x: x + s * gh * 0.20, y: top + gh * 0.52), control: CGPoint(x: x + s * gh * 0.20, y: top + gh * 0.34))
                ctx.stroke(arm, with: .color(robe.mix(with: .black, by: 0.2)), style: StrokeStyle(lineWidth: gh * 0.05, lineCap: .round))
            }
            let head = CGRect(x: x - gh * 0.09, y: top + gh * 0.06, width: gh * 0.18, height: gh * 0.20)
            ctx.fill(Path(ellipseIn: head), with: .color(Color(red: 0.96, green: 0.84, blue: 0.72)))
            ctx.stroke(Path(ellipseIn: head), with: .color(.white), lineWidth: 2)
            if crown {
                var c = Path()
                let y = top + gh * 0.07, cw = gh * 0.16
                c.move(to: CGPoint(x: x - cw / 2, y: y))
                for k in 0...4 { c.addLine(to: CGPoint(x: x - cw / 2 + cw * Double(k) / 4, y: k % 2 == 0 ? y - gh * 0.07 : y - gh * 0.03)) }
                c.addLine(to: CGPoint(x: x + cw / 2, y: y)); c.closeSubpath()
                ctx.fill(c, with: .color(Paper.gold))
            } else {
                ctx.fill(Path(roundedRect: CGRect(x: x - gh * 0.12, y: top + gh * 0.03, width: gh * 0.24, height: gh * 0.05), cornerRadius: 3), with: .color(Paper.ink.opacity(0.85)))
                ctx.fill(Path(roundedRect: CGRect(x: x - gh * 0.07, y: top - gh * 0.02, width: gh * 0.14, height: gh * 0.07), cornerRadius: 3), with: .color(Paper.ink.opacity(0.85)))
            }
        }
    }

    private func snowCap(_ ctx: GraphicsContext, _ r: CGRect, opacity: Double) {
        let cap = Path(roundedRect: CGRect(x: r.minX - 1, y: r.minY - 3, width: r.width + 2, height: 7), cornerRadius: 3.5)
        ctx.fill(cap, with: .color(.white.opacity(opacity)))
    }

    private func snow(_ ctx: GraphicsContext, _ w: Double, _ h: Double) {
        for k in 0..<60 {
            let x = unit(k, 11) * w, y = unit(k, 12) * h
            let r = 1.2 + unit(k, 13) * 2
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.85)))
        }
    }

    /// Fixed 0..<1 values.
    private func unit(_ i: Int, _ salt: Int) -> Double {
        let v = sin(Double(i * 131 + salt * 977) * 12.9898) * 43758.5453
        return v - v.rounded(.down)
    }
}
