import SwiftUI
import Game

/// A paper punch card, like a ticket: 10 holes punched in the track's own shape.
/// Hole 3 gets an ink stamp, hole 6 a coral seal, hole 10 a gold foil rosette.
struct PunchCardView: View {
    let track: Track
    let punched: Int
    /// The hole that was just punched, drawn with a pop.
    var highlight: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Missing when drawn for a share image.
    @Environment(AppModel.self) private var app: AppModel?
    @State private var popped = false

    var body: some View {
        card
            .modifier(StampJolt(trigger: popped, enabled: highlight != nil && !reduceMotion))
            .sensoryFeedback(trigger: popped) { (_: Bool, new: Bool) -> SensoryFeedback? in
                guard new, highlight != nil, app?.profile.hapticsOn ?? false else { return nil }
                return .impact(weight: .heavy, intensity: 1)
            }
            .onChange(of: popped) { _, new in
                if new && highlight != nil { Sound.shared.play(.punch, enabled: app?.profile.soundOn ?? false) }
            }
    }

    private static let kraft = LinearGradient(colors: [Color(red: 0.90, green: 0.83, blue: 0.72), Color(red: 0.84, green: 0.75, blue: 0.62)],
                                              startPoint: .top, endPoint: .bottom)

    private var card: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(verbatim: track.name).font(.headline)
                Spacer()
                if punched >= 10 {
                    Label("Full", systemImage: "seal.fill").labelStyle(.iconOnly)
                        .font(.title3).foregroundStyle(Foil.gold)
                }
                Text("\(punched) / 10").font(.subheadline.weight(.semibold).monospacedDigit())
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 10) {
                ForEach(1...10, id: \.self) { hole in
                    HoleView(track: track, hole: hole,
                             punched: hole < punched || (hole == punched && (highlight != hole || popped)),
                             isNew: hole == highlight && popped, reduceMotion: reduceMotion)
                }
            }
        }
        .foregroundStyle(Paper.ink)
        .padding(.vertical, 18).padding(.horizontal, 22)
        .background(TicketShape().fill(Self.kraft))
        .overlay(
            TicketShape().stroke(.white, lineWidth: 3)
        )
        // One shadow for the whole card, not one per hole and label: cheaper to draw while scrolling.
        .compositingGroup()
        .shadow(color: .black.opacity(0.08), radius: 1, y: 1)
        .shadow(color: .black.opacity(0.10), radius: 8, y: 4)
        .onAppear {
            guard highlight != nil else { popped = true; return }
            if reduceMotion { popped = true } else { withAnimation(.spring(response: 0.28, dampingFraction: 0.55).delay(0.9)) { popped = true } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(track.name) card, \(punched) of 10 holes"))
    }
}

/// The card gives a little jolt as the stamp lands.
private struct StampJolt: ViewModifier {
    let trigger: Bool
    let enabled: Bool
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: trigger) { view, y in
            view.offset(y: enabled ? y : 0)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(CGFloat(0), duration: 0.08)
                SpringKeyframe(CGFloat(5), duration: 0.06)
                SpringKeyframe(CGFloat(0), duration: 0.3)
            }
        }
    }
}

/// A rounded card with a half-circle notch on each side.
struct TicketShape: Shape {
    func path(in r: CGRect) -> Path {
        let c: CGFloat = 12, n: CGFloat = 9
        let y = r.minY + 44
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        p.addArc(center: CGPoint(x: r.maxX - c, y: r.minY + c), radius: c, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: y - n))
        p.addArc(center: CGPoint(x: r.maxX, y: y), radius: n, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        p.addArc(center: CGPoint(x: r.maxX - c, y: r.maxY - c), radius: c, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        p.addArc(center: CGPoint(x: r.minX + c, y: r.maxY - c), radius: c, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX, y: y + n))
        p.addArc(center: CGPoint(x: r.minX, y: y), radius: n, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.addArc(center: CGPoint(x: r.minX + c, y: r.minY + c), radius: c, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

/// A circle with a wavy, stamped edge.
struct Scallop: Shape {
    var points = 14
    var depth: CGFloat = 0.12
    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY), R = min(r.width, r.height) / 2
        var p = Path()
        let steps = points * 12
        for i in 0...steps {
            let a = Double(i) / Double(steps) * 2 * .pi
            let rr = R * (1 - depth / 2 + depth / 2 * cos(Double(points) * a))
            let pt = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }
}

enum Foil {
    static let gold = LinearGradient(colors: [Color(red: 0.98, green: 0.89, blue: 0.58), Color(red: 0.85, green: 0.62, blue: 0.16), Color(red: 0.96, green: 0.82, blue: 0.45)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)
    static let coral = LinearGradient(colors: [Color(red: 0.86, green: 0.40, blue: 0.32), Paper.coral],
                                      startPoint: .top, endPoint: .bottom)
}

private struct HoleView: View {
    let track: Track
    let hole: Int
    let punched: Bool
    let isNew: Bool
    let reduceMotion: Bool

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                if punched {
                    punchedFace
                        .transition(reduceMotion ? .opacity : .scale(scale: 2.6).combined(with: .opacity))
                } else {
                    // An empty slot: a dashed ring with the track's shape pressed faintly into the card.
                    Circle().strokeBorder(Paper.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                        .frame(width: 32, height: 32)
                    Image(systemName: track.symbol)
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Paper.ink.opacity(0.18))
                }
            }
            .frame(width: 50, height: 50)
            Text(verbatim: Self.compact(track.holes[hole - 1]))
                .font(.system(size: 11, weight: punched ? .bold : .medium).monospacedDigit())
                .foregroundStyle(Paper.ink.opacity(punched ? 1 : 0.75))
                .lineLimit(1)
                .fixedSize()
        }
    }

    /// 1,000 → 1k, 7,500 → 7.5k. Other numbers stay exact (1,140).
    static func compact(_ n: Int) -> String {
        guard n >= 1000, n % 500 == 0 else { return n.formatted() }
        let k = Double(n) / 1000
        return k == k.rounded() ? "\(Int(k))k" : String(format: "%.1fk", k)
    }

    private var punchedFace: some View {
        ZStack {
                stamp
                // The punched hole: you see the dark backing through the card.
                Circle()
                    .fill(hole == 10 ? AnyShapeStyle(Color(red: 0.55, green: 0.38, blue: 0.08)) : AnyShapeStyle(Paper.sky))
                    .frame(width: 30, height: 30)
                    .overlay(Circle().stroke(.black.opacity(0.25), lineWidth: 2).blur(radius: 1.5).offset(y: 1).mask(Circle()))
                Image(systemName: track.symbol)
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(hole == 10 ? AnyShapeStyle(Foil.gold) : AnyShapeStyle(Paper.card))
        }
    }

    @ViewBuilder private var stamp: some View {
        switch hole {
        case 3:
            // Ink stamp: a rubber-stamp ring, a little crooked.
            ZStack {
                Scallop(points: 18, depth: 0.08).stroke(Paper.ink.opacity(0.75), lineWidth: 2)
                Circle().stroke(Paper.ink.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [2, 2])).padding(5)
            }
            .frame(width: 46, height: 46)
            .rotationEffect(.degrees(-14))
        case 6:
            // Colour stamp: a coral seal cut from paper.
            Scallop(points: 12, depth: 0.14).fill(Foil.coral)
                .overlay(Scallop(points: 12, depth: 0.14).stroke(.white, lineWidth: 2))
                .frame(width: 48, height: 48)
                .rotationEffect(.degrees(10))
                .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
        case 10:
            // Gold seal: foil rosette with two ribbon tails.
            ZStack {
                HStack(spacing: 4) {
                    Ribbon().fill(Paper.coral).frame(width: 9, height: 16).rotationEffect(.degrees(24))
                    Ribbon().fill(Paper.coral).frame(width: 9, height: 16).rotationEffect(.degrees(-24))
                }
                .offset(y: 15)
                Scallop(points: 16, depth: 0.12).fill(Foil.gold)
                    .overlay(Scallop(points: 16, depth: 0.12).stroke(.white, lineWidth: 2))
                    .frame(width: 50, height: 50)
                    .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
            }
        default:
            EmptyView()
        }
    }
}

/// A ribbon tail with a notched end.
private struct Ribbon: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY - r.width * 0.5))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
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
        case .crosswords: "square.grid.3x3.fill"
        case .dailies: "newspaper.fill"
        case .jocs: "birthday.cake.fill"
        case .secret: "questionmark"
        }
    }
}
