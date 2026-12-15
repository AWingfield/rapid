import SwiftUI
import Game

/// The speed-run castell: cut-paper castellers stack up in tiers as right answers land.
/// The view zooms out as the tower grows, so the first figures are big enough to see.
struct TowerView: View {
    /// Castellers earned: one per right answer.
    let height: Int
    /// Castellers knocked off by misses, held up by the pinya until a right answer climbs them back.
    let caught: Int
    /// Bumped on every miss, to wobble the tower.
    let wobbles: Int
    let fallen: Bool
    /// The enxaneta raises an arm.
    let topped: Bool

    /// A speed run's tower: misses knock castellers into the pinya and the fourth brings it down.
    init(run: SpeedRun, caught: Int, shirt: Color) {
        height = run.right; self.caught = caught; wobbles = run.wobbles; fallen = run.fallen
        topped = run.finished && run.cleared; self.shirt = shirt
    }

    /// Warm-ups and reviews: every right answer still adds a casteller, misses only wobble.
    init(practiceHeight: Int, misses: Int, caught: Int, shirt: Color) {
        height = min(practiceHeight, Self.total); self.caught = caught; wobbles = misses; fallen = false
        topped = practiceHeight >= Self.total; self.shirt = shirt
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Figures per tier, bottom to top. Adds up to 30.
    static let tiers = [6, 5, 5, 4, 3, 3, 2, 1, 1]

    var shirt: Color = Paper.coral
    /// When the run is cleared, the rest of the tower climbs up to the enxaneta.
    @State private var toppedFill = 0

    /// Castellers standing on the tower right now.
    private var standing: Int {
        let up = max(0, min(height, Self.total) - caught)
        return topped ? max(up, toppedFill) : up
    }

    var body: some View {
        let rows = Self.rows(height: standing)
        let inPinya = min(caught, 6)
        GeometryReader { geo in
            // Tiers stand on shoulders: each tier adds 62% of a figure's height.
            // Frame the built tiers plus one, at least four, at most all nine.
            let shown = min(Self.tiers.count, max(4, rows.count + 1))
            let figH = min((geo.size.height - 8) / (1 + 0.62 * Double(shown - 1)), geo.size.width / 7 * 2.6)
            let fig = figH / 2.6
            ZStack(alignment: .bottom) {
                Plaça().opacity(0.9)
                ZStack(alignment: .bottom) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { tier, row in
                        // A tier with people standing on it links arms; the top tier keeps them down.
                        let linked = tier < rows.count - 1 && row.count > 1
                        HStack(spacing: -fig * 0.18) {
                            ForEach(Array(row.enumerated()), id: \.element) { i, index in
                                Casteller(shirt: shirt, index: index,
                                          enxaneta: index == Self.total - 1,
                                          raisedArm: index == Self.total - 1 && topped,
                                          arms: .row(i, of: row.count, spacing: 0.82, linked: linked), part: .body)
                                    .frame(width: fig * (index == Self.total - 1 ? 0.75 : 1),
                                           height: figH * (index == Self.total - 1 ? 0.75 : 1))
                                    .transition(reduceMotion ? .opacity : .asymmetric(
                                        insertion: .offset(y: -figH * 1.4).combined(with: .opacity),
                                        // Knocked off: tumbles down and out to the side.
                                        removal: .offset(x: (index % 2 == 0 ? 1 : -1) * fig * 1.6, y: figH * 1.1)
                                            .combined(with: .opacity)))
                            }
                        }
                        .overlay(alignment: .bottomLeading) {
                            if linked { linkedArms(row, fig: fig, figH: figH) }
                        }
                        .offset(y: -CGFloat(tier) * figH * 0.62)
                        .zIndex(Double(-tier))
                    }
                }
                .padding(.bottom, 4)
                .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 0.6), value: standing)
                .phaseAnimator([0.0, -3, 3, -1.5, 0], trigger: wobbles) { content, angle in
                    content.rotationEffect(.degrees(reduceMotion ? 0 : angle), anchor: .bottom)
                }
                .rotationEffect(.degrees(fallen && !reduceMotion ? 14 : 0), anchor: .bottomLeading)
                .offset(y: fallen && !reduceMotion ? 40 : 0)
                .opacity(fallen ? 0.35 : 1)
                .animation(.easeIn(duration: 0.6), value: fallen)
                // The pinya: castellers who fell, caught and held at the base, waiting to climb back.
                HStack {
                    HStack(spacing: -fig * 0.5) {
                        ForEach(0..<inPinya, id: \.self) { i in
                            if i % 2 == 0 { caughtFigure(i, fig: fig, figH: figH) }
                        }
                    }
                    Spacer()
                    HStack(spacing: -fig * 0.5) {
                        ForEach(0..<inPinya, id: \.self) { i in
                            if i % 2 == 1 { caughtFigure(i, fig: fig, figH: figH) }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 2)
                .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.65), value: inPinya)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white, lineWidth: 3))
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Tower: \(standing) castellers"))
        .task(id: topped) {
            guard topped else { toppedFill = 0; return }
            toppedFill = max(0, min(height, Self.total) - caught)
            while toppedFill < Self.total {
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 10 : 70))
                if Task.isCancelled { return }
                toppedFill += 1
            }
        }
    }

    /// Linked arms over a full tier, drawn above all its bodies so each hand rests on the next shoulder.
    private func linkedArms(_ row: [Int], fig: CGFloat, figH: CGFloat) -> some View {
        Canvas { ctx, size in
            for (i, index) in row.enumerated() {
                var c = ctx
                c.translateBy(x: CGFloat(i) * fig * 0.82, y: size.height - figH)
                Casteller.draw(c, size: CGSize(width: fig, height: figH), shirt: shirt, index: index,
                               arms: .row(i, of: row.count, spacing: 0.82, linked: true), part: .arms)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A fallen casteller lying across the pinya's arms.
    private func caughtFigure(_ i: Int, fig: CGFloat, figH: CGFloat) -> some View {
        Casteller(shirt: shirt, index: Self.total + i, enxaneta: false, raisedArm: false)
            .frame(width: fig * 0.9, height: figH * 0.9)
            .rotationEffect(.degrees(i % 2 == 0 ? 72 : -72))
            .frame(width: figH * 0.75, height: fig * 1.1)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .offset(y: -figH * 1.2).combined(with: .opacity),
                // Climbs back up.
                removal: .offset(y: -figH * 1.5).combined(with: .opacity)))
    }

    static var total: Int { tiers.reduce(0, +) }

    static func rows(height: Int) -> [[Int]] {
        var out: [[Int]] = []
        var placed = 0
        for size in tiers where placed < height {
            let n = min(size, height - placed)
            out.append(Array(placed..<(placed + n)))
            placed += n
        }
        return out
    }
}

