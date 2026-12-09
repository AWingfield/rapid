import SwiftUI
import UniformTypeIdentifiers
import Engine
import Game

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var exportURL: URL?
    @State private var importing = false
    @State private var pendingImport: Data?
    @State private var importError: String?

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            Form {
                Section {
                    Picker("New words", selection: $app.profile.pace) {
                        Text("Chill").tag(Pace.chill)
                        Text("Normal").tag(Pace.normal)
                        Text("Intense").tag(Pace.intense)
                    }
                    .accessibilityIdentifier("settings.pace")
                    Toggle("No timer", isOn: $app.profile.relaxedMode)
                        .accessibilityIdentifier("settings.relaxed")
                    if !app.profile.relaxedMode {
                        VStack(alignment: .leading) {
                            Text("More time: \(app.profile.timerScale, format: .number.precision(.fractionLength(1)))×")
                            Slider(value: $app.profile.timerScale, in: 1...2, step: 0.1)
                                .accessibilityLabel(Text("More time"))
                                .accessibilityIdentifier("settings.timer")
                        }
                    }
                } header: { Text("Play") } footer: {
                    Text("No timer is fine for learning. Speed runs still use the clock.")
                }

                Section("Feel") {
                    Toggle("Sound", isOn: $app.profile.soundOn)
                    Toggle("Haptics", isOn: $app.profile.hapticsOn)
                }

                Section {
                    if app.notifications.consent == .yes {
                        Toggle("Reminders", isOn: $app.notifications.enabled)
                            .accessibilityIdentifier("settings.reminders")
                        if app.notifications.enabled {
                            DatePicker("Time", selection: sendTime, displayedComponents: .hourAndMinute)
                            Toggle("Festivals", isOn: $app.notifications.festivals)
                        }
                    } else {
                        Button("Turn on reminders") { Task { await app.reminders.requestPermission() } }
                            .accessibilityIdentifier("settings.reminders.on")
                    }
                } header: { Text("Reminders") } footer: {
                    Text("At most one a day. Never between 21:30 and 08:30.")
                }

                Section {
                    if let exportURL {
                        ShareLink(item: exportURL) { Label("Export progress", systemImage: "square.and.arrow.up") }
                            .accessibilityIdentifier("settings.export")
                    }
                    Button { importing = true } label: { Label("Import progress", systemImage: "square.and.arrow.down") }
                        .accessibilityIdentifier("settings.import")
                } header: { Text("Your progress") } footer: {
                    Text("Your progress stays on this phone. Export it to move it to a new one.")
                }

                Section("About") {
                    if let url = Report.mailURL() {
                        Link("Report a mistake", destination: url)
                    }
                    if let repo = repoURL {
                        Link("Source code", destination: repo)
                    }
                    NavigationLink("Credits") { CreditsView() }
                        .accessibilityIdentifier("settings.credits")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("settings.done")
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                pendingImport = try? Data(contentsOf: url)
            }
            .confirmationDialog("Replace your progress?", isPresented: .constant(pendingImport != nil), titleVisibility: .visible) {
                Button("Replace", role: .destructive) {
                    guard let data = pendingImport else { return }
                    pendingImport = nil
                    do { try app.importData(data); dismiss() } catch { importError = String(localized: "That file didn't work.") }
                }
                Button("Cancel", role: .cancel) { pendingImport = nil }
            } message: {
                Text("This replaces everything on this phone with the file.")
            }
            .alert(importError ?? "", isPresented: .constant(importError != nil)) {
                Button("OK") { importError = nil }
            }
        }
        .tint(Paper.coral)
        .onChange(of: app.profile) { _, _ in app.saveProfile() }
        .onChange(of: app.notifications) { _, _ in app.saveNotifications() }
        .task { exportURL = makeExportFile() }
    }

    private var sendTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: app.notifications.sendMinute / 60, minute: app.notifications.sendMinute % 60,
                                  second: 0, of: Date()) ?? Date()
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            app.notifications.sendMinute = (c.hour ?? 18) * 60 + (c.minute ?? 0)
            app.notifications.followPlayTime = false
        }
    }

    private var repoURL: URL? {
        guard let s = Bundle.main.object(forInfoDictionaryKey: "RepoURL") as? String,
              s.hasPrefix("https://"), !s.contains("$(") else { return nil }
        return URL(string: s)
    }

    private func makeExportFile() -> URL? {
        guard let data = app.exportData() else { return nil }
        let day = Date().formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rapid-progress-\(day).json")
        do { try data.write(to: url, options: .atomic); return url } catch { return nil }
    }
}

private struct CreditsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Code: MIT licence.")
                Text("Word deck: CC BY-SA 4.0. You can share and change it if you credit it and use the same licence.")
                Text("Word ranking from wordfreq 3.1 by Robyn Speer, CC BY-SA 4.0.")
                Text("Spaced repetition by FSRS (swift-fsrs, MIT).")
            }
            .font(.callout)
            .foregroundStyle(Paper.ink)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Paper.background)
        .navigationTitle("Credits")
    }
}
