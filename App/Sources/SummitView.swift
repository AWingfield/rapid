import SwiftUI
import StoreKit

/// Carregat: the enxaneta climbs and raises a hand. Descarregat: every word fresh at once.
struct SummitView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let descarregat: Bool
    @State private var shown = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle().fill(Paper.gold.opacity(0.25)).frame(width: 260, height: 260)
                    .scaleEffect(shown ? 1 : 0.6)
                Image(systemName: "trophy.fill").font(.system(size: 120))
                    .foregroundStyle(LinearGradient(colors: [Color(red: 0.96, green: 0.86, blue: 0.54), Color(red: 0.79, green: 0.54, blue: 0.07)],
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                Casteller(shirt: CosmeticSwatch.shirtColour(app.equipped(.shirt)), index: 3, enxaneta: true, raisedArm: true)
                    .frame(width: 44, height: 114)
                    .offset(x: 110, y: shown ? 40 : 140)
                    .opacity(shown ? 1 : 0)
            }
            .accessibilityHidden(true)
            Text(verbatim: descarregat ? "Descarregat" : "Carregat!")
                .font(.system(size: 48, weight: .heavy, design: .serif))
            Text("You've reached the top. More words are coming soon.")
                .font(.title3).multilineTextAlignment(.center).foregroundStyle(Paper.softInk)
                .fixedSize(horizontal: false, vertical: true)
            ShareButton(subject: .summit(descarregat ? "Descarregat" : "Carregat"))
            Spacer()
            PaperButton(title: "Done") { app.summitDone() }
                .accessibilityIdentifier("summit.done")
        }
        .foregroundStyle(Paper.ink)
        .padding(24)
        .onAppear {
            Sound.shared.play(.cleared, enabled: app.profile.soundOn)
            withAnimation(reduceMotion ? .easeIn(duration: 0.3) : .spring(response: 0.8, dampingFraction: 0.6).delay(0.3)) { shown = true }
        }
        .task {
            guard !app.launch.uiTesting else { return }
            try? await Task.sleep(for: .seconds(2.5))
            requestReview()
        }
    }
}
