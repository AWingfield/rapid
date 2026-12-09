import SwiftUI
import Engine
import Game

/// Placeholder home. The plaça with the full tower arrives in milestone 3.
struct HomeView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(spacing: 20) {
                Text(verbatim: "Ràpid")
                    .font(.system(size: 44, weight: .heavy, design: .serif))
                    .foregroundStyle(Paper.ink)
                    .padding(.top, 24)

                VStack(spacing: 6) {
                    Text("\(app.clearedLevels.count) levels on the tower").font(.headline)
                    Text("\(app.items.values.filter(\.isMet).count) words met").font(.callout).foregroundStyle(Paper.softInk)
                }
                .foregroundStyle(Paper.ink)
                .frame(maxWidth: .infinity)
                .padding(20)
                .paperCut()

                PaperButton(title: "Play level \(app.currentLevel)") { app.play() }
                if app.dueCount > 0 {
                    PaperButton(title: "Review \(app.dueCount) words", prominent: false) { app.startReview() }
                }

                VStack(alignment: .leading, spacing: 16) {
                    Toggle("Relaxed mode (no timer)", isOn: $app.profile.relaxedMode)
                    VStack(alignment: .leading) {
                        Text("Timer: \(app.profile.timerScale, format: .number.precision(.fractionLength(1)))× time")
                        Slider(value: $app.profile.timerScale, in: 1...2, step: 0.1)
                            .accessibilityLabel(Text("Timer scale"))
                    }
                    Picker("New words", selection: $app.profile.pace) {
                        Text("Chill").tag(Pace.chill)
                        Text("Normal").tag(Pace.normal)
                        Text("Intense").tag(Pace.intense)
                    }
                    .pickerStyle(.segmented)
                    Toggle("Haptics", isOn: $app.profile.hapticsOn)
                }
                .tint(Paper.coral)
                .foregroundStyle(Paper.ink)
                .padding(20)
                .paperCut()
            }
            .padding(20)
        }
        .onChange(of: app.profile) { _, _ in app.saveProfile() }
    }
}
