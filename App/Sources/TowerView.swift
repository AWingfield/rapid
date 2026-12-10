import SwiftUI
import Game

/// The speed-run castell: cut-paper castellers stack up in tiers as right answers land.
/// The view zooms out as the tower grows, so the first figures are big enough to see.
struct TowerView: View {
    /// Castellers on the tower: one per right answer.
    let height: Int
    /// Bumped on every miss, to wobble the tower.
    let wobbles: Int
    let fallen: Bool
    /// The enxaneta raises an arm.
    let topped: Bool

    /// A speed run's tower: misses wobble it and the fifth brings it down.
    init(run: SpeedRun, shirt: Color) {
        height = run.right; wobbles = run.wobbles; fallen = run.fallen
        topped = run.finished && run.cleared; self.shirt = shirt
    }

    /// Warm-ups and reviews: every right answer still adds a casteller, misses only wobble.
    init(practiceHeight: Int, misses: Int, shirt: Color) {
        height = min(practiceHeight, Self.total); wobbles = misses; fallen = false
        topped = practiceHeight >= Self.total; self.shirt = shirt
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Figures per tier, bottom to top. Adds up to 30.
    static let tiers = [6, 5, 5, 4, 3, 3, 2, 1, 1]

    var shirt: Color = Paper.coral

    var body: some View {
        let rows = Self.rows(height: height)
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
                        HStack(spacing: -fig * 0.18) {
                            ForEach(row, id: \.self) { index in
                                Casteller(shirt: shirt, index: index,
                                          enxaneta: index == Self.total - 1,
                                          raisedArm: index == Self.total - 1 && topped)
                                    .frame(width: fig * (index == Self.total - 1 ? 0.75 : 1),
                                           height: figH * (index == Self.total - 1 ? 0.75 : 1))
                                    .transition(reduceMotion ? .opacity : .offset(y: -figH * 1.4).combined(with: .opacity))
                            }
                        }
                        .offset(y: -CGFloat(tier) * figH * 0.62)
                        .zIndex(Double(-tier))
                    }
                }
                .padding(.bottom, 4)
                .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 0.6), value: height)
                .phaseAnimator([0.0, -3, 3, -1.5, 0], trigger: wobbles) { content, angle in
                    content.rotationEffect(.degrees(reduceMotion ? 0 : angle), anchor: .bottom)
                }
                .rotationEffect(.degrees(fallen && !reduceMotion ? 14 : 0), anchor: .bottomLeading)
                .offset(y: fallen && !reduceMotion ? 40 : 0)
                .opacity(fallen ? 0.35 : 1)
                .animation(.easeIn(duration: 0.6), value: fallen)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white, lineWidth: 3))
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Tower: \(height) castellers"))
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

