import SwiftUI
import Game

/// What a shared picture shows. No name, no missed words, no personal data.
enum ShareSubject {
    case score(title: String, score: String, level: Int, height: Int)
    case punch(Punch)
    case summit(String)
    case badge(Track)
    /// A finished crossword: the grid's shape, filled in, with no answers.
    /// `day` is El diari's date, when it was one.
    case crossword(size: CrosswordSize, cells: [GridCell], words: Int, hints: Int, day: String? = nil)
    /// A shift in the forn: the shelf of loaves, no words shown.
    case fornada(results: [Loaf], golden: Int)

    /// Short alt text and file title.
    var line: String {
        switch self {
        case .score(_, _, let level, _): "Level \(level)"
        case .punch(let p): "\(p.track.name): hole \(p.hole)"
        case .summit(let name): name
        case .badge(let t): "\(t.name): full card"
        case .crossword(let size, _, _, _, let day): day.map { "El diari, \(DiariView.longDate($0))" } ?? "Crossword: \(size.name)"
        case .fornada(let r, let g): "Fornada \(g)/\(r.count)"
        }
    }

    /// The text that goes with the picture in messages.
    var message: String {
        switch self {
        case .score(let title, let score, let level, _):
            title == "Caigut" ? "Level \(level) knocked my tower down. Learning Catalan on Ràpid."
                              : "\(score) on level \(level). Learning Catalan on Ràpid. Can you beat it?"
        case .punch(let p): "\(Self.brag(p.track, hole: p.hole)). Learning Catalan on Ràpid."
        case .summit(let name): "\(name): every level of the castell. Learning Catalan on Ràpid."
        case .badge(let t): "\(Self.brag(t, hole: 10)). Full card on Ràpid."
        case .fornada(let r, let g):
            g == r.count ? "All golden: \(g) Catalan words spelled, accents and all. On Ràpid."
                         : "\(g) of \(r.count) Catalan words spelled clean, accents and all. On Ràpid."
        case .crossword(_, _, let words, let hints, let day):
            if let day {
                hints == 0 ? "The Catalan crossword for \(DiariView.longDate(day)), \(words) words, no hints. On Ràpid. Can you do it?"
                           : "The Catalan crossword for \(DiariView.longDate(day)), \(words) words. On Ràpid. Can you do it?"
            } else {
                hints == 0 ? "A Catalan crossword, \(words) words, no hints. Learning Catalan on Ràpid."
                           : "A Catalan crossword, \(words) words. Learning Catalan on Ràpid."
            }
        }
    }

    /// "50 answers under 2 seconds": the number the hole stands for, in plain words.
    static func brag(_ t: Track, hole: Int) -> String {
        let n = t.holes[max(0, min(9, hole - 1))]
        return "\(n.formatted()) \(Self.noun(t, n))"
    }

    static func noun(_ t: Track, _ n: Int) -> String {
        switch t {
        case .sessions: n == 1 ? "session played" : "sessions played"
        case .daysPlayed: n == 1 ? "day played" : "days played"
        case .topStrength: "words at top strength"
        case .perfectRuns: n == 1 ? "perfect speed run" : "perfect speed runs"
        case .fastAnswers: "answers under 2 seconds"
        case .levelsCleared: n == 1 ? "tower level cleared" : "tower levels cleared"
        case .correctAnswers: "right answers"
        case .festivals: n == 1 ? "festival" : "seasons and festivals"
        case .rescued: "words rescued"
        case .crosswords: n == 1 ? "crossword solved" : "crosswords solved"
        case .dailies: n == 1 ? "daily crossword" : "daily crosswords"
        case .jocs: n == 1 ? "shift in the forn" : "shifts in the forn"
        case .secret: "secret holes"
        }
    }
}

/// The story-sized picture (1080 × 1920), drawn on the phone.
/// Built for Instagram and WhatsApp stories: one hero, one big brag line, the name, and nothing
/// important in the top 250 or bottom 340 pixels where the apps put their own buttons.
struct ShareCard: View {
    let subject: ShareSubject

    static let cream = Color(red: 0.99, green: 0.95, blue: 0.86)
    static let night = Color(red: 0.13, green: 0.17, blue: 0.24)

    var body: some View {
        ZStack {
            ShareBackdrop(gold: isGold)
            VStack(spacing: 0) {
                Color.clear.frame(height: 250)           // top safe zone
                header
                Spacer(minLength: 30)
                hero
                Spacer(minLength: 30)
                brag
                Spacer(minLength: 40)
                footer
                Color.clear.frame(height: 340)           // bottom safe zone
            }
            .padding(.horizontal, 80)
        }
        .frame(width: 1080, height: 1920)
        .environment(\.colorScheme, .light)
    }

    private var isGold: Bool {
        switch subject {
        case .summit, .badge: true
        case .punch(let p): p.hole == 10
        case .score, .crossword, .fornada: false
        }
    }

    private var header: some View {
        HStack(spacing: 22) {
            Text(verbatim: "Ràpid")
                .font(.system(size: 64, weight: .heavy, design: .serif))
                .foregroundStyle(.white)
                .padding(.horizontal, 34).padding(.vertical, 10)
                .background(Rectangle().fill(Paper.coral))
                .overlay(Rectangle().stroke(.white, lineWidth: 6))
                .rotationEffect(.degrees(-3))
                .compositingGroup()
                .shadow(color: .black.opacity(0.3), radius: 0, x: 6, y: 6)
            Text(verbatim: "I'm learning Catalan")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Self.cream)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var hero: some View {
        switch subject {
        case .score(let title, let score, let level, let height):
            ZStack(alignment: .bottomTrailing) {
                VStack(spacing: 6) {
                    Text(verbatim: "LEVEL \(level)")
                        .font(.system(size: 44, weight: .heavy)).tracking(8)
                        .foregroundStyle(Paper.coral)
                    Text(verbatim: score)
                        .font(.system(size: 230, weight: .heavy, design: .serif).monospacedDigit())
                        .minimumScaleFactor(0.5).lineLimit(1)
                        .foregroundStyle(Paper.ink)
                    TowerView(practiceHeight: height, misses: 0, caught: 0, shirt: Paper.coral)
                        .frame(height: 520)
                }
                .padding(44)
                .background(PaperSheet())
                .rotationEffect(.degrees(-2))
                StampBadge(text: title, colour: title == "Caigut" ? Paper.wrong : Paper.right)
                    .rotationEffect(.degrees(12))
                    .offset(x: 28, y: -70)  // over the photo's corner, clear of the title and the level
            }
        case .punch(let p):
            VStack(spacing: 34) {
                BigNumber(p.track.holes[max(0, min(9, p.hole - 1))])
                PunchCardView(track: p.track, punched: p.hole, highlight: nil)
                    .modifier(SharePunchCard(tilt: -4))
            }
        case .badge(let t):
            VStack(spacing: 34) {
                BigNumber(t.holes[9])
                PunchCardView(track: t, punched: 10, highlight: nil)
                    .modifier(SharePunchCard(tilt: 3))
            }
        case .crossword(let size, let cells, _, _, let day):
            VStack(spacing: 24) {
                Text(verbatim: day == nil ? "MOTS ENCREUATS" : "EL DIARI")
                    .font(.system(size: 44, weight: .heavy)).tracking(8)
                    .foregroundStyle(Paper.coral)
                if let day {
                    Text(verbatim: DiariView.longDate(day))
                        .font(.system(size: 40, weight: .bold, design: .serif))
                        .foregroundStyle(Paper.ink)
                }
                ShareGridShape(side: size.side, cells: Set(cells))
                    .frame(width: 640, height: 640)
            }
            .padding(48)
            .background(PaperSheet())
            .rotationEffect(.degrees(-2))
        case .fornada(let results, _):
            VStack(spacing: 30) {
                Text(verbatim: "FORNADA")
                    .font(.system(size: 44, weight: .heavy)).tracking(8)
                    .foregroundStyle(Bakery.green)
                VStack(spacing: 26) {
                    LoafShelf(loaves: Array(results.prefix(4)).map { Optional($0) }, loafWidth: 140)
                    LoafShelf(loaves: Array(results.dropFirst(4).prefix(4)).map { Optional($0) }, loafWidth: 140)
                }
                .frame(width: 700)
            }
            .padding(48)
            .background(PaperSheet())
            .rotationEffect(.degrees(2))
        case .summit(let name):
            VStack(spacing: 20) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 420))
                    .foregroundStyle(LinearGradient(colors: [Color(red: 1, green: 0.88, blue: 0.5), Paper.gold, Color(red: 0.7, green: 0.48, blue: 0.1)],
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.35), radius: 0, x: 10, y: 12)
                Text(verbatim: name)
                    .font(.system(size: 170, weight: .heavy, design: .serif))
                    .foregroundStyle(Self.cream)
                    .textLift(scale: 3)
            }
        }
    }

    private var brag: some View {
        let text: String = switch subject {
        case .score(let title, _, _, _): title == "Caigut" ? "The tower fell. Next time." : "Can you beat it?"
        case .punch(let p): ShareSubject.noun(p.track, p.track.holes[max(0, min(9, p.hole - 1))])
        case .badge(let t): ShareSubject.noun(t, t.holes[9]) + ". Full card."
        case .crossword(_, _, let words, let hints, _): hints == 0 ? "\(words) words, no hints" : "\(words) words solved"
        case .fornada(let r, let g): g == r.count ? "All golden" : "\(g) of \(r.count) golden"
        case .summit: "Every level of the castell"
        }
        return Text(verbatim: text)
            .font(.system(size: 72, weight: .heavy, design: .serif))
            .multilineTextAlignment(.center)
            .foregroundStyle(Self.cream)
            .textLift(scale: 3)
            .frame(maxWidth: .infinity)
    }

    private var footer: some View {
        HStack(spacing: 18) {
            Image(systemName: "bolt.fill").font(.system(size: 40)).foregroundStyle(Paper.coral)
            Text(verbatim: "Learn Catalan free on iPhone").font(.system(size: 40, weight: .bold))
        }
        .foregroundStyle(Self.night)
        .padding(.horizontal, 48).padding(.vertical, 26)
        .background(Capsule().fill(Self.cream))
        .overlay(Capsule().stroke(.white, lineWidth: 5))
        .compositingGroup()
        .shadow(color: .black.opacity(0.25), radius: 0, x: 5, y: 6)
    }
}

/// The shape of a finished grid: every used square filled with ink, no letters.
private struct ShareGridShape: View {
    let side: Int
    let cells: Set<GridCell>
    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 6
            let w = (geo.size.width - gap * CGFloat(side - 1)) / CGFloat(side)
            ForEach(Array(cells), id: \.self) { c in
                RoundedRectangle(cornerRadius: w * 0.14)
                    .fill(Paper.right)
                    .overlay(RoundedRectangle(cornerRadius: w * 0.14).stroke(.white, lineWidth: 3))
                    .frame(width: w, height: w)
                    .rotationEffect(.degrees(Double(((c.row * 7 + c.col * 13) % 5) - 2) * 0.8))
                    .position(x: CGFloat(c.col) * (w + gap) + w / 2, y: CGFloat(c.row) * (w + gap) + w / 2)
            }
        }
    }
}

/// A huge cream number with a hard paper shadow.
private struct BigNumber: View {
    let n: Int
    init(_ n: Int) { self.n = n }
    var body: some View {
        Text(verbatim: n.formatted())
            .font(.system(size: 260, weight: .heavy, design: .serif).monospacedDigit())
            .minimumScaleFactor(0.5).lineLimit(1)
            .foregroundStyle(ShareCard.cream)
            .textLift(scale: 4)
    }
}

/// A cream sheet of paper with a white die-cut edge and a hard shadow.
private struct PaperSheet: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 36)
            .fill(ShareCard.cream)
            .overlay(RoundedRectangle(cornerRadius: 36).stroke(.white, lineWidth: 10))
            .shadow(color: .black.opacity(0.35), radius: 0, x: 12, y: 16)
    }
}

/// A rubber-stamp word: Carregat! or Caigut.
private struct StampBadge: View {
    let text: String
    let colour: Color
    var body: some View {
        Text(verbatim: text)
            .font(.system(size: 76, weight: .heavy, design: .serif))
            .foregroundStyle(.white)
            .padding(.horizontal, 36).padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 14).fill(colour))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white, lineWidth: 7))
            .compositingGroup()
            .shadow(color: .black.opacity(0.3), radius: 0, x: 6, y: 8)
    }
}

/// Dusk over the plaça in cut paper: sky, sun rays, rooftops with white edges, paper grain.
struct ShareBackdrop: View {
    var gold = false
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let sky: [Color] = gold
                ? [Color(red: 0.20, green: 0.16, blue: 0.30), Color(red: 0.55, green: 0.28, blue: 0.32), Paper.gold]
                : [Paper.sky, Color(red: 0.42, green: 0.30, blue: 0.40), Paper.coral, Color(red: 0.93, green: 0.62, blue: 0.36)]
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            // Sun rays from behind the hero.
            let c = CGPoint(x: w / 2, y: h * 0.47)
            for i in 0..<18 {
                let a = Double(i) / 18 * 2 * .pi
                var p = Path()
                p.move(to: c)
                p.addLine(to: CGPoint(x: c.x + cos(a - 0.07) * 2000, y: c.y + sin(a - 0.07) * 2000))
                p.addLine(to: CGPoint(x: c.x + cos(a + 0.07) * 2000, y: c.y + sin(a + 0.07) * 2000))
                p.closeSubpath()
                ctx.fill(p, with: .color(.white.opacity(gold ? 0.09 : 0.06)))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 420, y: c.y - 420, width: 840, height: 840)),
                     with: .radialGradient(Gradient(colors: [.white.opacity(0.22), .clear]), center: c, startRadius: 0, endRadius: 420))
            // Rooftops, two layers, cut paper with white edges.
            for layer in 0..<2 {
                let base = h - (layer == 0 ? 330 : 190)
                let colour = layer == 0 ? Color(red: 0.30, green: 0.22, blue: 0.30).opacity(0.85) : ShareCard.night
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                var x = -20.0; var i = layer * 3
                while x < w + 40 {
                    let bw = 110.0 + Double((i * 37) % 70)
                    let bh = 60.0 + Double((i * 53) % 120)
                    path.addLine(to: CGPoint(x: x, y: base - bh))
                    if i % 4 == 1 {   // a little bell tower
                        path.addLine(to: CGPoint(x: x + bw * 0.35, y: base - bh))
                        path.addLine(to: CGPoint(x: x + bw * 0.35, y: base - bh - 90))
                        path.addLine(to: CGPoint(x: x + bw * 0.5, y: base - bh - 130))
                        path.addLine(to: CGPoint(x: x + bw * 0.65, y: base - bh - 90))
                        path.addLine(to: CGPoint(x: x + bw * 0.65, y: base - bh))
                    }
                    path.addLine(to: CGPoint(x: x + bw, y: base - bh))
                    x += bw; i += 1
                }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                ctx.stroke(path, with: .color(.white.opacity(0.9)), lineWidth: 8)
                ctx.fill(path, with: .color(colour))
            }
            // Paper grain.
            var g = SplitMix(seed: 11)
            for _ in 0..<1400 {
                let x = Double(g.next() % 10_800) / 10
                let y = Double(g.next() % 19_200) / 10
                ctx.fill(Path(CGRect(x: x, y: y, width: 2, height: 2)), with: .color(.white.opacity(0.05)))
            }
        }
    }
}

/// UI tests only: every share picture, scaled to fit, for screenshots.
struct ShareGallery: View {
    let index: Int
    static let subjects: [ShareSubject] = [
        .score(title: "Carregat!", score: "28 / 30", level: 5, height: 28),
        .punch(Punch(track: .fastAnswers, hole: 2)),
        .badge(.topStrength),
        .summit("Carregat"),
        .crossword(size: .mini, cells: [GridCell(3, 0), GridCell(3, 1), GridCell(3, 2), GridCell(3, 3), GridCell(3, 4),
                                         GridCell(1, 2), GridCell(2, 2), GridCell(4, 2), GridCell(5, 2),
                                         GridCell(0, 4), GridCell(1, 4), GridCell(2, 4), GridCell(4, 4)],
                   words: 9, hints: 0),
        .crossword(size: .mitja, cells: (0..<11).map { GridCell(5, $0) } + (0..<9).map { GridCell($0 + 1, 3) }
                       + (2..<8).map { GridCell($0, 8) } + (0..<5).map { GridCell(8, $0 + 4) },
                   words: 14, hints: 2, day: "2026-12-11"),
        .fornada(results: [.golden, .golden, .pale, .ensaimada, .golden, .dark, .golden, .golden], golden: 6),
    ]
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 1080, geo.size.height / 1920)
            ShareCard(subject: Self.subjects[index % Self.subjects.count])
                .scaleEffect(s)
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .accessibilityIdentifier("share.gallery")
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
                ShareLink(item: image, subject: Text(verbatim: "Ràpid"), message: Text(verbatim: subject.message),
                          preview: SharePreview(Text(verbatim: subject.line), image: image)) {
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

/// A punch card on a share image: laid out at its in-app width, then scaled up whole,
/// so it keeps the same shape as in the app. One hard shadow under the whole card.
private struct SharePunchCard: ViewModifier {
    var tilt: Double
    private let appWidth: CGFloat = 360
    private let scale: CGFloat = 2.2
    func body(content: Content) -> some View {
        ScaleBox(scale: scale) {
            content.frame(width: appWidth).scaleEffect(scale)
        }
        .compositingGroup()
        .rotationEffect(.degrees(tilt))
        .shadow(color: .black.opacity(0.4), radius: 0, x: 10, y: 14)
    }
}

/// Takes up the space of its child scaled by `scale`, and lays the child out at its natural size in the middle.
/// Pair it with `.scaleEffect(scale)` on the child.
private struct ScaleBox: Layout {
    var scale: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(.unspecified)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        let size = child.sizeThatFits(.unspecified)
        child.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(size))
    }
}
