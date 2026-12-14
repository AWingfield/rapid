import SwiftUI

@main
struct RapidApp: App {
    @State private var app = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var wasInBackground = false

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .preferredColorScheme(.light)
                .task { app.bootstrap() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                wasInBackground = true
                app.reminders.reschedule()
            case .active where wasInBackground:
                wasInBackground = false
                app.appOpened()
            default: break
            }
        }
    }
}

/// Picks the screen. A new install goes straight to the first card.
struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ZStack {
            PaperFinish(id: app.equipped(.finish)).ignoresSafeArea()
            if let n = app.launch.shareGallery {
                ShareGallery(index: n)
            } else {
            switch app.screen {
            case .loading:
                ProgressView().tint(Paper.ink)
            case .failed(let message):
                Text(message).font(.body).foregroundStyle(Paper.ink).padding()
            case .round(let round):
                RoundView(round: round)
                    .id(ObjectIdentifier(round))
            case .summary(let result):
                SummaryView(result: result)
            case .levelUp(let result):
                LevelUpView(result: result)
            case .gather(let result):
                GatherView(result: result)
            case .summit(let descarregat):
                SummitView(descarregat: descarregat)
            case .home:
                HomeView()
            case .crossword(let model):
                CrosswordView(model: model)
                    .id(ObjectIdentifier(model))
            case .crosswordDone(let result):
                CrosswordSummaryView(result: result)
            case .diari:
                DiariView()
            case .fornada(let model):
                FornadaView(model: model)
                    .id(ObjectIdentifier(model))
            case .fornadaDone(let result):
                FornadaSummaryView(result: result)
            }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: app.screenKey)
    }
}
