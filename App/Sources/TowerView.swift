import SwiftUI
import Game

/// Placeholder castell: paper figures stack up in tiers as right answers land.
/// Final cut-paper castellers arrive in milestone 5.
struct TowerView: View {
    let run: SpeedRun
    let event: SpeedRun.Event?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Figures per tier, bottom to top. Adds up to 30.
    static let tiers = [6, 5, 5, 4, 3, 3, 2, 1, 1]

    var body: some View {
        let rows = Self.rows(height: run.right)
        VStack(spacing: 2) {
            ForEach(Array(rows.enumerated().reversed()), id: \.offset) { _, row in
                HStack(spacing: 3) {
                    ForEach(row, id: \.self) { index in
                        Casteller(index: index)
                            .transition(reduceMotion ? .opacity : .offset(y: -120).combined(with: .opacity))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 0.6), value: run.right)
        .phaseAnimator([0.0, -3, 3, -1.5, 0], trigger: run.wobbles) { content, angle in
            content.rotationEffect(.degrees(reduceMotion ? 0 : angle), anchor: .bottom)
        }
        .rotationEffect(.degrees(run.fallen && !reduceMotion ? 14 : 0), anchor: .bottomLeading)
        .offset(y: run.fallen && !reduceMotion ? 40 : 0)
        .opacity(run.fallen ? 0.35 : 1)
        .animation(.easeIn(duration: 0.6), value: run.fallen)
        .accessibilityElement()
        .accessibilityLabel(Text("Tower: \(run.right) castellers"))
    }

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

private struct Casteller: View {
    let index: Int
    var body: some View {
        VStack(spacing: 1) {
            Circle().fill(Color(red: 0.85, green: 0.70, blue: 0.58)).frame(width: 8, height: 8)
            RoundedRectangle(cornerRadius: 2).fill(Paper.shirt).frame(width: 12, height: 9)
            Rectangle().fill(.black.opacity(0.75)).frame(width: 12, height: 2)
            Rectangle().fill(.white).frame(width: 10, height: 5)
        }
        .padding(1.5)
        .background(RoundedRectangle(cornerRadius: 3).fill(.white))
        .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
    }
}
