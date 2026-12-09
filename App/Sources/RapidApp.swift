import SwiftUI

@main
struct RapidApp: App {
    @State private var app = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .task { app.bootstrap() }
        }
    }
}

/// Picks the screen. A new install goes straight to the first card.
struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ZStack {
            Paper.background.ignoresSafeArea()
            switch app.screen {
            case .loading:
                ProgressView().tint(Paper.ink)
            case .failed(let message):
                Text(message).font(.body).foregroundStyle(Paper.ink).padding()
            case .round(let round):
                RoundView(round: round)
                    .id(ObjectIdentifier(round))
            case .result(let result):
                ResultView(result: result)
            case .home:
                HomeView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: app.screenKey)
    }
}
