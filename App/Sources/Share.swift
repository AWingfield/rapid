import SwiftUI
import Game

/// What a shared picture shows. No name, no missed words, no personal data.
enum ShareSubject {
    case score(title: String, score: String, level: Int)
    case punch(Punch)
    case summit(String)
    case badge(Track)

    var line: String {
        switch self {
        case .score(let title, let score, let level): "\(title) \(score) · Level \(level)"
        case .punch(let p): "\(p.track.name): hole \(p.hole)"
        case .summit(let name): name
        case .badge(let t): "\(t.name): full card"
        }
    }
}

/// The story-sized picture, drawn on the phone.
struct ShareCard: View {
    let subject: ShareSubject

    var body: some View {
        ZStack {
            Paper.background
            VStack(spacing: 60) {
                Spacer()
                Group {
                    switch subject {
                    case .score(let title, let score, _):
                        VStack(spacing: 24) {
                            Text(verbatim: title).font(.system(size: 150, weight: .heavy, design: .serif))
                            Text(verbatim: score).font(.system(size: 120, weight: .bold).monospacedDigit())
                        }
                    case .punch(let p):
                        PunchCardView(track: p.track, punched: p.hole, highlight: p.hole).frame(width: 860)
                    case .summit(let name):
                        VStack(spacing: 30) {
                            Image(systemName: "trophy.fill").font(.system(size: 300)).foregroundStyle(Paper.gold)
                            Text(verbatim: name).font(.system(size: 130, weight: .heavy, design: .serif))
                        }
                    case .badge(let t):
                        PunchCardView(track: t, punched: 10, highlight: nil).frame(width: 860)
                    }
                }
                .foregroundStyle(Paper.ink)
                Text(verbatim: subject.line).font(.system(size: 54, weight: .semibold)).foregroundStyle(Paper.softInk)
                Spacer()
                Text(verbatim: "Ràpid").font(.system(size: 64, weight: .heavy, design: .serif)).foregroundStyle(Paper.coral)
                    .padding(.bottom, 90)
            }
            .padding(80)
        }
        .frame(width: 1080, height: 1920)
    }
}

/// A small Share button. Draws the picture when tapped and opens the share sheet.
struct ShareButton: View {
    let subject: ShareSubject
    @State private var image: Image?

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview(Text(verbatim: "Ràpid"), image: image)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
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
