import SwiftUI
import Game

/// What a shared picture shows. No name, no missed words, no personal data.
enum ShareSubject {
    case score(title: String, score: String, level: Int, height: Int)
    case punch(Punch)
    case summit(String)
    case badge(Track)

    var line: String {
        switch self {
        case .score(_, _, let level, _): "Level \(level)"
        case .punch(let p): "\(p.track.name): hole \(p.hole)"
        case .summit(let name): name
        case .badge(let t): "\(t.name): full card"
        }
    }
}

/// The story-sized picture, drawn on the phone: a dusk plaça, a big cream headline, the tower.
struct ShareCard: View {
    let subject: ShareSubject

    static let dusk = LinearGradient(
        colors: [Paper.sky, Color(red: 0.42, green: 0.30, blue: 0.40), Paper.coral, Paper.gold],
        startPoint: .top, endPoint: .bottom)
    static let cream = Color(red: 0.99, green: 0.95, blue: 0.86)

    var body: some View {
        ZStack {
            Self.dusk
            // A low sun behind everything.
            Circle().fill(Self.cream.opacity(0.22)).frame(width: 900).offset(y: 520).blur(radius: 6)
            Circle().fill(Self.cream.opacity(0.18)).frame(width: 560).offset(y: 520)
            VStack(spacing: 40) {
                stamp
                    .padding(.top, 120)
                Group {
                    switch subject {
                    case .score(let title, let score, _, let height):
                        VStack(spacing: 10) {
                            Text(verbatim: title).font(.system(size: 170, weight: .heavy, design: .serif))
                                .minimumScaleFactor(0.5).lineLimit(1)
                            Text(verbatim: score).font(.system(size: 110, weight: .bold).monospacedDigit())
                                .opacity(0.9)
                        }
                        .foregroundStyle(Self.cream)
                        .shadow(color: .black.opacity(0.25), radius: 0, x: 6, y: 6)
                        Spacer(minLength: 0)
                        TowerView(practiceHeight: height, misses: 0, caught: 0, shirt: Paper.coral)
                            .frame(width: 900, height: 820)
                            .shadow(color: .black.opacity(0.3), radius: 30, y: 20)
                    case .punch(let p):
                        Spacer(minLength: 0)
                        PunchCardView(track: p.track, punched: p.hole, highlight: nil).frame(width: 900)
                            .rotationEffect(.degrees(-4))
                            .shadow(color: .black.opacity(0.35), radius: 30, y: 24)
                        Spacer(minLength: 0)
                    case .summit(let name):
                        Spacer(minLength: 0)
                        Image(systemName: "trophy.fill").font(.system(size: 340)).foregroundStyle(Paper.gold)
                            .shadow(color: .black.opacity(0.3), radius: 0, x: 8, y: 8)
                        Text(verbatim: name).font(.system(size: 150, weight: .heavy, design: .serif))
                            .foregroundStyle(Self.cream)
                        Spacer(minLength: 0)
                    case .badge(let t):
                        Spacer(minLength: 0)
                        PunchCardView(track: t, punched: 10, highlight: nil).frame(width: 900)
                            .rotationEffect(.degrees(3))
                            .shadow(color: .black.opacity(0.35), radius: 30, y: 24)
                        Spacer(minLength: 0)
                    }
                }
                Text(verbatim: subject.line).font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(Self.cream.opacity(0.9))
                Text(verbatim: "Learning Catalan on Ràpid")
                    .font(.system(size: 44, weight: .bold, design: .serif))
                    .foregroundStyle(Paper.ink)
                    .padding(.horizontal, 44).padding(.vertical, 22)
                    .background(Capsule().fill(Self.cream))
                    .padding(.bottom, 110)
            }
            .padding(.horizontal, 80)
        }
        .frame(width: 1080, height: 1920)
    }

    /// A cut-paper "Ràpid" label at the top.
    private var stamp: some View {
        Text(verbatim: "Ràpid")
            .font(.system(size: 72, weight: .heavy, design: .serif))
            .foregroundStyle(.white)
            .padding(.horizontal, 40).padding(.vertical, 14)
            .background(Rectangle().fill(Paper.coral))
            .overlay(Rectangle().stroke(.white, lineWidth: 6))
            .rotationEffect(.degrees(-3))
            .shadow(color: .black.opacity(0.25), radius: 0, x: 6, y: 6)
    }
}

extension EnvironmentValues {
    /// Called when a Share button is tapped, so a running story can pause under the share sheet.
    @Entry var shareStarted: () -> Void = {}
}

/// A small Share button. Draws the picture when tapped and opens the share sheet.
struct ShareButton: View {
    let subject: ShareSubject
    @State private var image: Image?
    @Environment(\.shareStarted) private var shareStarted

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview(Text(verbatim: "Ràpid"), image: image)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .simultaneousGesture(TapGesture().onEnded { shareStarted() })
            } else {
                ProgressView()
            }
        }
        .font(.callout.weight(.semibold))
        .foregroundStyle(Paper.ink)
        .accessibilityIdentifier("share")
        .task { image = render() }
    }

    @MainActor private func render() -> Image? {
        let r = ImageRenderer(content: ShareCard(subject: subject))
        r.scale = 1
        guard let ui = r.uiImage else { return nil }
        return Image(uiImage: ui)
    }
}
