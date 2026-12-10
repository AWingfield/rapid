import SwiftUI

/// The warm-up: the plaça wakes up. The sky warms from cool dawn to gold as the sun rises,
/// and castellers arrive one by one to form the pinya the speed run's tower will stand on.
struct WarmUpScene: View {
    /// 0 at the start of the warm-up, 1 when it's done.
    let warmth: Double
    /// Castellers in the pinya: one per word of the level met.
    let arrived: Int
    /// Bumped on every miss: the pinya shuffles.
    let misses: Int
    var shirt: Color = Paper.coral
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let maxShown = 20

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let fig = min(w / 9, h / 3.2)
            ZStack(alignment: .bottom) {
                Canvas { ctx, size in draw(ctx, size: size, t: warmth) }
                    .animation(.easeInOut(duration: 0.8), value: warmth)
                pinya(fig: fig)
                    .padding(.bottom, 6)
                    .phaseAnimator([0.0, -4, 4, 0], trigger: misses) { v, x in v.offset(x: reduceMotion ? 0 : x) }
            }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white, lineWidth: 3))
        }
        .accessibilityElement()
        .accessibilityLabel(Text("The plaça is warming up: \(arrived) castellers here"))
        .accessibilityIdentifier("warmup.scene")
    }

    /// Two rows, back row first, filling from the middle out.
    private func pinya(fig: CGFloat) -> some View {
        let n = min(arrived, Self.maxShown)
        let front = Array(0..<min(n, 10))
        let back = n > 10 ? Array(10..<n) : []
        return ZStack(alignment: .bottom) {
            HStack(spacing: -fig * 0.25) {
                ForEach(back, id: \.self) { i in figure(i, fig: fig * 0.82) }
            }
            .offset(y: -fig * 0.55)
            .opacity(0.92)
            HStack(spacing: -fig * 0.22) {
                ForEach(front, id: \.self) { i in figure(i, fig: fig) }
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.7), value: n)
    }

    private func figure(_ i: Int, fig: CGFloat) -> some View {
        Casteller(shirt: shirt, index: 40 + i)
            .frame(width: fig, height: fig * 2.6)
            .transition(reduceMotion ? .opacity : .asymmetric(
                // Walks in from the side of the plaça.
                insertion: .offset(x: (i % 2 == 0 ? 1 : -1) * 220).combined(with: .opacity),
                removal: .opacity))
    }

    private func mix(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ t: Double) -> Color {
        Color(red: a.0 + (b.0 - a.0) * t, green: a.1 + (b.1 - a.1) * t, blue: a.2 + (b.2 - a.2) * t)
    }

    private func draw(_ ctx: GraphicsContext, size: CGSize, t: Double) {
        let w = size.width, h = size.height
        let t = min(max(t, 0), 1)
        // Sky: cool blue dawn to warm gold morning.
        let top = mix((0.24, 0.30, 0.44), (0.55, 0.72, 0.84), t)
        let low = mix((0.52, 0.50, 0.60), (0.99, 0.82, 0.55), t)
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(Gradient(colors: [top, low]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        // The sun rises from behind the rooftops, with a soft glow.
        let r = h * 0.16
        let sunY = h * (0.95 - 0.62 * t)
        let sunX = w * 0.72
        ctx.fill(Path(ellipseIn: CGRect(x: sunX - r * 2.4, y: sunY - r * 2.4, width: r * 4.8, height: r * 4.8)),
                 with: .color(Color(red: 1, green: 0.88, blue: 0.6).opacity(0.18 + 0.2 * t)))
        ctx.fill(Path(ellipseIn: CGRect(x: sunX - r, y: sunY - r, width: r * 2, height: r * 2)),
                 with: .color(mix((0.98, 0.70, 0.50), (1.0, 0.92, 0.66), t)))
        // Rooftops: dark blue-grey at dawn, warm ochre in the light.
        let back = mix((0.30, 0.31, 0.40), (0.85, 0.64, 0.36), t).opacity(0.55)
        let frontC = mix((0.36, 0.35, 0.42), (0.90, 0.70, 0.44), t)
        var x = -10.0; var i = 0
        while x < w {
            let bw = 48.0 + Double((i * 37) % 30)
            let bh = h * (0.40 + Double((i * 53) % 20) / 100)
            ctx.fill(Path(CGRect(x: x, y: h - bh, width: bw, height: bh)), with: .color(back))
            x += bw - 2; i += 1
        }
        x = -20; i = 0
        while x < w {
            let bw = 64.0 + Double((i * 29) % 26)
            let bh = h * (0.28 + Double((i * 41) % 14) / 100)
            let rect = CGRect(x: x, y: h - bh, width: bw, height: bh)
            ctx.fill(Path(rect), with: .color(frontC))
            ctx.stroke(Path(rect), with: .color(.white.opacity(0.35 + 0.45 * t)), lineWidth: 1.5)
            // Windows light up warm at dawn, then go dark as the day comes.
            var wy = rect.minY + 12
            var k = i
            while wy < rect.maxY - 26 {
                var wx = rect.minX + 10
                while wx < rect.maxX - 16 {
                    let lit = (k * 7) % 5 == 0
                    let colour = lit ? Color(red: 1, green: 0.84, blue: 0.5).opacity(0.9 * (1 - t))
                                     : Paper.ink.opacity(0.28)
                    ctx.fill(Path(roundedRect: CGRect(x: wx, y: wy, width: 9, height: 14), cornerRadius: 4),
                             with: .color(lit && t > 0.6 ? Paper.ink.opacity(0.28) : colour))
                    wx += 20; k += 1
                }
                wy += 24
            }
            x += bw; i += 1
        }
        // Paving.
        ctx.fill(Path(CGRect(x: 0, y: h - 10, width: w, height: 10)), with: .color(mix((0.42, 0.40, 0.46), (0.86, 0.76, 0.62), t)))
    }
}
