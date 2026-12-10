import SwiftUI
import Game

/// A paper punch card: 10 holes in the track's own shape, stamps on holes 3, 6 and 10.
struct PunchCardView: View {
    let track: Track
    let punched: Int
    /// The hole that was just punched, drawn with a pop.
    var highlight: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var popped = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(verbatim: track.name).font(.headline)
                Spacer()
                Text("\(punched) / 10").font(.subheadline.monospacedDigit()).foregroundStyle(Paper.ink)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 12) {
                ForEach(1...10, id: \.self) { hole in
                    HoleView(track: track, hole: hole, punched: hole < punched || (hole == punched && (highlight != hole || popped)),
                             isNew: hole == highlight && popped)
                }
            }
        }
        .foregroundStyle(Paper.ink)
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 12).fill(Paper.kraft.opacity(0.35)))
        .background(RoundedRectangle(cornerRadius: 12).fill(Paper.card))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white, lineWidth: 3))
        .shadow(color: .black.opacity(0.1), radius: 6, y: 3)
        .onAppear {
            if reduceMotion { popped = true } else { withAnimation(.spring(response: 0.3, dampingFraction: 0.5).delay(0.9)) { popped = true } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(track.name) card, \(punched) of 10 holes"))
    }
}

private struct HoleView: View {
    let track: Track
    let hole: Int
    let punched: Bool
    let isNew: Bool

    var stampColour: Color? {
        switch hole { case 3: Paper.ink; case 6: Paper.coral; case 10: Paper.gold; default: nil }
    }

    var body: some View {
        ZStack {
            Circle().fill(Paper.background).frame(width: 34, height: 34)
            if punched {
                Image(systemName: track.symbol)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Paper.ink.opacity(0.8))
                    .scaleEffect(isNew ? 1.25 : 1)
                if let c = stampColour {
                    Circle().stroke(c, lineWidth: 3).frame(width: 40, height: 40).rotationEffect(.degrees(-12))
                }
            } else {
                Circle().strokeBorder(Paper.ink.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    .frame(width: 34, height: 34)
                Text("\(track.holes[hole - 1])").font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Paper.ink.opacity(0.85))
                    .minimumScaleFactor(0.5)
            }
        }
        .frame(height: 44)
    }
}

extension Track {
    /// The punch shape for this track.
    var symbol: String {
        switch self {
        case .sessions: "circle.fill"
        case .daysPlayed: "sun.max.fill"
        case .topStrength: "star.fill"
        case .perfectRuns: "diamond.fill"
        case .fastAnswers: "bolt.fill"
        case .levelsCleared: "square.stack.3d.up.fill"
        case .correctAnswers: "checkmark"
        case .festivals: "camera.macro"
        case .rescued: "lifepreserver.fill"
        case .secret: "questionmark"
        }
    }
}
