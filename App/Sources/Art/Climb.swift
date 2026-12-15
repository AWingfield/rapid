import SwiftUI
import Game

/// The world behind the home tower. Scrolling up the tower climbs from the plaça, past balconies and
/// rooftops, into the dusk sky and the fireworks at the top. Each stage has a far and a middle scene
/// and a few close things; each layer slides at its own speed (the parallax) and fades as you leave
/// its stage. Stages above the player's level are dimmed until they get there.
struct Climb: Equatable {
    /// Where the scroll is: 0 with level 1 at the middle of the screen, 1 with the top level there.
    var progress: Double
    /// How far the tower scrolls, in points, from bottom to top.
    var range: Double

    static let far = 0.15, mid = 0.45, near = 1.2
    /// Sideways, as the plaça is swiped: the far rooftops drift, the near houses move most.
    static let farPan: CGFloat = 0.2, midPan: CGFloat = 0.5, nearPan: CGFloat = 0.8

    /// The 0...1 progress range a stage takes, by its levels.
    static func band(_ s: TowerStage, max: Int) -> ClosedRange<Double> {
        let m = Double(Swift.max(max, 1))
        return (Double(s.levels.lowerBound - 1) / m)...(Double(Swift.min(s.levels.upperBound, Swift.max(max, 1))) / m)
    }

    static func stage(at p: Double, max: Int) -> TowerStage {
        TowerStage.allCases.first { band($0, max: max).contains(p) } ?? (p <= 0 ? .pinya : .pomDeDalt)
    }

    /// The sky's top and bottom colours for a stage.
    static func sky(_ s: TowerStage, scene: String = "placa.tarda") -> (top: RGB, bottom: RGB) {
        // The equipped plaça scene colours the sky at the bottom of the climb, fading out by the manilles.
        if let own = sceneSky(scene), s == .pinya || s == .folre {
            let base = sky(s)
            let k = s == .pinya ? 1.0 : 0.5
            return (base.top.mix(own.top, k), base.bottom.mix(own.bottom, k))
        }
        return switch s {
        case .pinya: (RGB(0.42, 0.30, 0.40), RGB(0.93, 0.62, 0.36))
        case .folre: (RGB(0.36, 0.26, 0.40), RGB(0.90, 0.50, 0.34))
        case .manilles: (RGB(0.28, 0.20, 0.36), RGB(0.80, 0.38, 0.34))
        case .tronc: (RGB(0.16, 0.14, 0.30), RGB(0.42, 0.26, 0.42))
        case .pomDeDalt: (RGB(0.05, 0.05, 0.14), RGB(0.13, 0.11, 0.28))
        }
    }
}

extension Climb {
    static func sceneSky(_ scene: String) -> (top: RGB, bottom: RGB)? {
        switch scene {
        case "placa.nit": (RGB(0.06, 0.07, 0.18), RGB(0.22, 0.20, 0.38))
        case "placa.revetlla": (RGB(0.08, 0.06, 0.20), RGB(0.34, 0.20, 0.36))
        case "placa.alba": (RGB(0.52, 0.54, 0.76), RGB(0.99, 0.74, 0.66))
        case "placa.hivern": (RGB(0.60, 0.68, 0.80), RGB(0.90, 0.91, 0.94))
        case "placa.mar": (RGB(0.36, 0.56, 0.70), RGB(0.90, 0.80, 0.66))
        default: nil
        }
    }
}

struct RGB {
    var r, g, b: Double
    init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    func mix(_ o: RGB, _ t: Double) -> RGB { RGB(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    var color: Color { Color(red: r, green: g, blue: b) }
}

/// Seeded 0..<1 values, so the scenery is the same every time.
private func rnd(_ i: Int) -> Double {
    let x = sin(Double(i) * 99.13) * 43758.5453
    return x - x.rounded(.down)
}

// MARK: - Back: sky, far and middle scenes

struct ClimbBackdrop: View {
    let climb: Climb
    let maxLevel: Int
    let currentLevel: Int
    /// The equipped plaça scene.
    var scene = "placa.tarda"
    /// How far the plaça has been swiped sideways from the tower, in points (negative towards the forn).
    /// Each layer moves by a share of it, far ones least, so the square has depth. The scene repeats
    /// mirrored either side, so its edges always meet.
    var panX: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack {
                skyGradient
                ForEach(TowerStage.allCases, id: \.self) { s in
                    layer(s, speed: Climb.far, size: geo.size) { FarScene(stage: s, lit: lit(s)) }
                }
                ForEach(TowerStage.allCases, id: \.self) { s in
                    layer(s, speed: Climb.mid, size: geo.size) { MidScene(stage: s, lit: lit(s)) }
                }
                Fireworks(lit: lit(.pomDeDalt))
                    .opacity(fireworksShown)
                    .offset(x: -panX * Climb.farPan)
                    .allowsHitTesting(false)
                ForEach([TowerStage.pinya, .folre, .manilles, .tronc], id: \.self) { s in
                    layer(s, speed: Climb.near, size: geo.size) { NearScene(stage: s, lit: lit(s)) }
                }
                // A soft shade down the middle, so the tower's blocks stand off the scenery. Only behind the tower.
                LinearGradient(colors: [.clear, .black.opacity(0.22), .black.opacity(0.22), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .opacity(max(0, 1 - abs(panX) / max(1, geo.size.width)))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func lit(_ s: TowerStage) -> Bool { s.levels.lowerBound <= currentLevel }

    /// Fireworks show from the middle of the tronc up, and stay at the top.
    private var fireworksShown: Double {
        let b = Climb.band(.pomDeDalt, max: maxLevel)
        return min(1, max(0, (climb.progress - (b.lowerBound - 0.08)) / 0.12))
    }

    private var skyGradient: some View {
        let p = climb.progress
        let s = Climb.stage(at: p, max: maxLevel)
        let b = Climb.band(s, max: maxLevel)
        let t = min(1, max(0, (p - b.lowerBound) / max(0.001, b.upperBound - b.lowerBound)))
        let next = TowerStage(rawValue: s.rawValue + 1) ?? s
        let a = Climb.sky(s, scene: scene), n = Climb.sky(next, scene: scene)
        // Blend towards the next stage over the top half of this one.
        let k = max(0, t - 0.5) * 2
        return LinearGradient(colors: [a.top.mix(n.top, k).color, a.bottom.mix(n.bottom, k).color],
                              startPoint: .top, endPoint: .bottom)
    }

    /// 1 on the stage, fading out a little past its edges.
    private func fade(_ s: TowerStage) -> Double {
        let b = Climb.band(s, max: maxLevel), mid = (b.lowerBound + b.upperBound) / 2, half = (b.upperBound - b.lowerBound) / 2
        // The ground and the night sky hold at the very bottom and top.
        if (s == .pinya && climb.progress < mid) || (s == .pomDeDalt && climb.progress > mid) { return 1 }
        return min(1, max(0, 1.6 - abs(climb.progress - mid) / max(0.001, half)))
    }

    private func layer<V: View>(_ s: TowerStage, speed: Double, size: CGSize, @ViewBuilder _ content: () -> V) -> some View {
        let b = Climb.band(s, max: maxLevel), mid = (b.lowerBound + b.upperBound) / 2
        let f = reduceMotion ? 1 : speed
        var d = climb.progress - mid
        // The plaça rests on the ground at the bottom, and the night sky stays put at the top.
        if (s == .pinya && d < 0) || (s == .pomDeDalt && d > 0) { d = 0 }
        let pan = reduceMotion ? 0 : -panX * (speed == Climb.far ? Climb.farPan : speed == Climb.mid ? Climb.midPan : Climb.nearPan)
        return ZStack {
            content().frame(width: size.width, height: size.height)
            if pan > 0 { content().frame(width: size.width, height: size.height).scaleEffect(x: -1).offset(x: -size.width) }
            if pan < 0 { content().frame(width: size.width, height: size.height).scaleEffect(x: -1).offset(x: size.width) }
        }
        .offset(x: pan, y: d * climb.range * f)
        .opacity(fade(s))
    }
}

// MARK: - Scenes

private let paperEdge = Color.white.opacity(0.85)
private let ink = Color(red: 0.16, green: 0.13, blue: 0.19)

private struct FarScene: View {
    let stage: TowerStage
    let lit: Bool
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            func sun(_ x: Double, _ y: Double, _ r: Double, _ c: Color) {
                ctx.fill(Path(ellipseIn: CGRect(x: x - r * 2.2, y: y - r * 2.2, width: r * 4.4, height: r * 4.4)),
                         with: .radialGradient(Gradient(colors: [c.opacity(0.35), .clear]), center: CGPoint(x: x, y: y), startRadius: r, endRadius: r * 2.2))
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(c))
            }
            func stars(_ n: Int, top: Double, bottom: Double) {
                for k in 0..<n {
                    let r = 0.8 + rnd(k + 3) * 1.4
                    ctx.fill(Path(ellipseIn: CGRect(x: rnd(k + stage.rawValue * 50) * w, y: top + rnd(k * 7 + 1) * (bottom - top), width: r * 2, height: r * 2)),
                             with: .color(.white.opacity(0.35 + rnd(k + 11) * 0.6)))
                }
            }
            switch stage {
            case .pinya: sun(w * 0.76, h * 0.26, 34, Color(red: 1, green: 0.89, blue: 0.63))
            case .folre: sun(w * 0.70, h * 0.40, 40, Color(red: 1, green: 0.82, blue: 0.54))
            case .manilles: sun(w * 0.62, h * 0.58, 48, Color(red: 1, green: 0.70, blue: 0.48))
            case .tronc:
                stars(40, top: 0, bottom: h * 0.5)
                var hills = Path()
                hills.move(to: CGPoint(x: 0, y: h * 0.62))
                hills.addQuadCurve(to: CGPoint(x: w * 0.55, y: h * 0.60), control: CGPoint(x: w * 0.28, y: h * 0.48))
                hills.addQuadCurve(to: CGPoint(x: w, y: h * 0.56), control: CGPoint(x: w * 0.8, y: h * 0.66))
                hills.addLine(to: CGPoint(x: w, y: h)); hills.addLine(to: CGPoint(x: 0, y: h)); hills.closeSubpath()
                ctx.fill(hills, with: .color(Color(red: 0.24, green: 0.20, blue: 0.38)))
                ctx.stroke(hills, with: .color(paperEdge), lineWidth: 1.5)
                ctx.fill(Path(CGRect(x: 0, y: h * 0.72, width: w, height: h * 0.28)), with: .color(Color(red: 0.17, green: 0.25, blue: 0.42)))
                // Moonlight on the sea.
                for k in 0..<6 {
                    ctx.fill(Path(CGRect(x: w * 0.3 + rnd(k) * 40, y: h * 0.75 + Double(k) * 9, width: 30 + rnd(k + 5) * 40, height: 2)),
                             with: .color(.white.opacity(0.3)))
                }
            case .pomDeDalt:
                stars(80, top: 0, bottom: h * 0.95)
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.16, y: h * 0.22, width: 50, height: 50)), with: .color(Color(red: 0.97, green: 0.94, blue: 0.85)))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.16 + 14, y: h * 0.22 - 8, width: 48, height: 48)), with: .color(Color(red: 0.07, green: 0.07, blue: 0.18)))
            }
        }
        .saturation(lit ? 1 : 0.4)
        .opacity(lit ? 1 : 0.5)
    }
}

private struct MidScene: View {
    let stage: TowerStage
    let lit: Bool
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            func window(_ x: Double, _ y: Double, lit glow: Bool = false) {
                ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: 10, height: 17), cornerRadius: 4),
                         with: .color(glow ? Color(red: 1, green: 0.84, blue: 0.5).opacity(0.9) : ink.opacity(0.3)))
            }
            switch stage {
            case .pinya, .folre:
                // Façades. The plaça's are low with doors; the folre's fill the screen, with balconies.
                let tall = stage == .folre
                var x = -10.0, k = stage.rawValue * 17
                let colours = [Color(red: 0.95, green: 0.82, blue: 0.62), Color(red: 0.91, green: 0.74, blue: 0.56), Color(red: 0.97, green: 0.88, blue: 0.70)]
                while x < w {
                    let bw = 64 + rnd(k) * 46, bh = (tall ? 0.92 : 0.72) * h + rnd(k + 1) * 50
                    let r = CGRect(x: x, y: h - bh, width: bw, height: bh)
                    ctx.fill(Path(r), with: .color(colours[k % 3]))
                    ctx.stroke(Path(r), with: .color(paperEdge), lineWidth: 2)
                    var wy = r.minY + 18
                    while wy < (tall ? r.maxY - 30 : h * 0.62 - 70) {
                        var wx = r.minX + 12
                        while wx < r.maxX - 18 {
                            window(wx, wy, lit: rnd(Int(wx * 3 + wy)) > 0.93)
                            if tall && rnd(Int(wx + wy * 5)) > 0.55 {
                                // A balcony rail, sometimes with a flower pot.
                                ctx.fill(Path(CGRect(x: wx - 4, y: wy + 17, width: 18, height: 3)), with: .color(.white.opacity(0.85)))
                                if rnd(Int(wx * 7 + wy)) > 0.6 {
                                    ctx.fill(Path(ellipseIn: CGRect(x: wx + 1, y: wy + 9, width: 8, height: 8)), with: .color(Paper.coral))
                                }
                            }
                            wx += 22
                        }
                        wy += tall ? 42 : 34
                    }
                    if !tall {
                        ctx.fill(Path(roundedRect: CGRect(x: r.midX - 12, y: h * 0.62 - 52, width: 24, height: 52), cornerRadius: 11), with: .color(Color(red: 0.35, green: 0.23, blue: 0.17)))
                    }
                    x += bw; k += 1
                }
                if tall {
                    // A washing line across the street.
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: h * 0.34)); line.addQuadCurve(to: CGPoint(x: w, y: h * 0.31), control: CGPoint(x: w / 2, y: h * 0.42))
                    ctx.stroke(line, with: .color(.white.opacity(0.8)), lineWidth: 1)
                    for i in 0..<7 {
                        let t = (Double(i) + 0.5) / 7, px = w * t, py = h * 0.34 + (h * 0.08) * 4 * t * (1 - t) * 0.9
                        let c = [Paper.gold, ShareCard.cream, Color(red: 0.56, green: 0.82, blue: 0.78)][i % 3]
                        let cloth = CGRect(x: px - 8, y: py, width: 16, height: 20 + rnd(i) * 8)
                        ctx.fill(Path(cloth), with: .color(c)); ctx.stroke(Path(cloth), with: .color(.white), lineWidth: 1)
                    }
                } else {
                    // Cobbles.
                    ctx.fill(Path(CGRect(x: 0, y: h * 0.62, width: w, height: h * 0.38)), with: .color(Color(red: 0.45, green: 0.36, blue: 0.33)))
                }
            case .manilles:
                // Terracotta roofs, chimneys and a bell tower.
                var x = -10.0, k = 60
                while x < w {
                    let bw = 56 + rnd(k) * 50, bh = 60 + rnd(k + 2) * 60, top = h * 0.72 - bh
                    var roof = Path()
                    roof.move(to: CGPoint(x: x, y: top + 22)); roof.addLine(to: CGPoint(x: x + bw / 2, y: top))
                    roof.addLine(to: CGPoint(x: x + bw, y: top + 22)); roof.addLine(to: CGPoint(x: x + bw, y: h)); roof.addLine(to: CGPoint(x: x, y: h)); roof.closeSubpath()
                    ctx.fill(roof, with: .color(Color(red: 0.80, green: 0.45, blue: 0.34)))
                    ctx.stroke(roof, with: .color(paperEdge), lineWidth: 2)
                    if rnd(k + 9) > 0.5 {
                        ctx.fill(Path(CGRect(x: x + bw * 0.7, y: top - 10, width: 10, height: 22)), with: .color(Color(red: 0.48, green: 0.23, blue: 0.19)))
                    }
                    x += bw; k += 1
                }
                var tower = Path()
                let tx = w * 0.12
                tower.move(to: CGPoint(x: tx, y: h * 0.72 - 150)); tower.addLine(to: CGPoint(x: tx + 17, y: h * 0.72 - 196))
                tower.addLine(to: CGPoint(x: tx + 34, y: h * 0.72 - 150)); tower.addLine(to: CGPoint(x: tx + 34, y: h)); tower.addLine(to: CGPoint(x: tx, y: h)); tower.closeSubpath()
                ctx.fill(tower, with: .color(Color(red: 0.55, green: 0.35, blue: 0.27)))
                ctx.stroke(tower, with: .color(paperEdge), lineWidth: 2)
                ctx.fill(Path(ellipseIn: CGRect(x: tx + 9, y: h * 0.72 - 138, width: 16, height: 16)), with: .color(Paper.gold))
            case .tronc:
                // The city far below, lights coming on.
                var x = 0.0, k = 90
                while x < w {
                    let bw = 12 + rnd(k) * 18, bh = 16 + rnd(k + 1) * 46
                    ctx.fill(Path(CGRect(x: x, y: h * 0.74 - bh, width: bw, height: bh)), with: .color(Color(red: 0.27, green: 0.23, blue: 0.38)))
                    if rnd(k + 4) > 0.35 {
                        ctx.fill(Path(CGRect(x: x + 4, y: h * 0.74 - bh + 6, width: 3, height: 3)), with: .color(Color(red: 1, green: 0.82, blue: 0.48)))
                    }
                    x += bw + 2; k += 1
                }
            case .pomDeDalt:
                break
            }
        }
        .saturation(lit ? 1 : 0.35)
        .opacity(lit ? 1 : 0.5)
    }
}

private struct NearScene: View {
    let stage: TowerStage
    let lit: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if stage == .tronc {
            // Paper lanterns drifting up, only while this stage is near the screen.
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !lit)) { tl in
                Canvas { ctx, size in drawLanterns(ctx, size, t: tl.date.timeIntervalSinceReferenceDate) }
            }
            .opacity(lit ? 1 : 0.5)
        } else {
            Canvas { ctx, size in draw(ctx, size) }
                .opacity(lit ? 1 : 0.5)
        }
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        switch stage {
        case .pinya:
            // Bunting across the plaça.
            var line = Path()
            let y0 = h * 0.34
            line.move(to: CGPoint(x: 0, y: y0)); line.addQuadCurve(to: CGPoint(x: w, y: y0 - 6), control: CGPoint(x: w / 2, y: y0 + 60))
            ctx.stroke(line, with: .color(ink.opacity(0.5)), lineWidth: 1)
            let colours = [Paper.coral, Paper.gold, ShareCard.cream]
            for k in 0..<12 {
                let t = (Double(k) + 0.5) / 12, px = w * t, py = y0 + 30 * 4 * t * (1 - t) - 6 * t
                var flag = Path()
                flag.move(to: CGPoint(x: px - 9, y: py)); flag.addLine(to: CGPoint(x: px + 9, y: py)); flag.addLine(to: CGPoint(x: px, y: py + 18)); flag.closeSubpath()
                ctx.fill(flag, with: .color(colours[k % 3])); ctx.stroke(flag, with: .color(.white), lineWidth: 1)
            }
        case .folre, .manilles:
            // Pigeons, then swifts: a few cut-paper ticks.
            for k in 0..<(stage == .folre ? 4 : 6) {
                let x = rnd(k + stage.rawValue * 20) * (w - 40), y = h * (0.12 + rnd(k + stage.rawValue) * 0.6)
                var bird = Path()
                bird.move(to: CGPoint(x: x, y: y)); bird.addQuadCurve(to: CGPoint(x: x + 14, y: y), control: CGPoint(x: x + 7, y: y - 8))
                bird.addQuadCurve(to: CGPoint(x: x + 28, y: y), control: CGPoint(x: x + 21, y: y - 8))
                ctx.stroke(bird, with: .color(ink.opacity(0.75)), lineWidth: 2.5)
            }
        default: break
        }
    }

    private func drawLanterns(_ ctx: GraphicsContext, _ size: CGSize, t: Double) {
        let w = size.width, h = size.height
        for k in 0..<6 {
            let rise = reduceMotion ? 0 : (t * 14 + Double(k) * 90).truncatingRemainder(dividingBy: h * 0.8)
            let x = rnd(k + 40) * (w - 24), y = h * 0.9 - rise
            let body = CGRect(x: x, y: y, width: 16, height: 20)
            ctx.fill(Path(roundedRect: body, cornerRadius: 7), with: .color(Color(red: 0.94, green: 0.54, blue: 0.24)))
            ctx.stroke(Path(roundedRect: body, cornerRadius: 7), with: .color(.white), lineWidth: 1)
            ctx.fill(Path(roundedRect: body.insetBy(dx: 4, dy: 5), cornerRadius: 4), with: .color(Color(red: 1, green: 0.88, blue: 0.54)))
        }
    }
}

/// The castell de focs at the top: cut-paper bursts. Full once the player reaches the top stage,
/// quieter and dimmer before that. Still bursts with Reduce Motion on.
struct Fireworks: View {
    let lit: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || phase != .active)) { tl in
            Canvas { ctx, size in draw(ctx, size, t: reduceMotion ? 1.0 : tl.date.timeIntervalSinceReferenceDate) }
        }
        .opacity(lit ? 1 : 0.7)
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize, t: Double) {
        let w = size.width, h = size.height
        let every = lit ? 1.0 : 1.8, life = 1.8
        let colours = [Paper.gold, Paper.coral, ShareCard.cream, Color(red: 0.56, green: 0.82, blue: 0.78)]
        // The few bursts alive at time t, each placed by its own seed.
        let latest = Int((t / every).rounded(.down))
        for n in (latest - 2)...latest {
            let age = reduceMotion ? 0.7 : t - Double(n) * every
            guard age >= 0, age < life else { continue }
            let cx = 40 + rnd(n * 3) * (w - 80), cy = h * (0.12 + rnd(n * 3 + 1) * 0.36)
            let c = colours[abs(n) % colours.count]
            let spread = 70 * (1 - pow(1 - min(age / 0.9, 1), 3))
            let fall = age * age * 14
            let alpha = max(0, 1 - age / life)
            for i in 0..<22 {
                let a = Double(i) / 22 * 2 * .pi
                let x = cx + cos(a) * spread, y = cy + sin(a) * spread + fall
                ctx.fill(Path(ellipseIn: CGRect(x: x - 2.4, y: y - 2.4, width: 4.8, height: 4.8)), with: .color(c.opacity(alpha)))
                var trail = Path()
                trail.move(to: CGPoint(x: cx + cos(a) * spread * 0.6, y: cy + sin(a) * spread * 0.6 + fall))
                trail.addLine(to: CGPoint(x: x, y: y))
                ctx.stroke(trail, with: .color(c.opacity(alpha * 0.4)), lineWidth: 1.2)
            }
        }
    }
}
