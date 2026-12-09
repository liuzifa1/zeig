import ArchiveFeature
import SwiftUI
import ZeigCore
import ZeigDesign
import ZeigStore

/// The Settings sheet, opened from every ⋯ menu (the sidebar's, beside the sidebar).
///
/// Laid out like Filz!'s: a Form in its own NavigationStack with a close button at the top
/// right, settings first and an About section with the app's version and the Backends and About pages at the end.
public struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var versionTaps = 0
    @State private var developerNotice = false
    // Developer's presentations, here on the form rather than on its section (see DeveloperSection).
    @State private var showsConsole = false
    @State private var isExportingLog = false
    @State private var showsWelcome = false

    public init() {}

    public var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section {
                    Picker("Default format", selection: $settings.defaultFormat) {
                        ForEach(BackendRouter(settings: settings.routing).creatableFormats) { format in
                            Text(format.displayName).tag(format)
                        }
                    }
                    Picker("Default level", selection: $settings.defaultLevel) {
                        ForEach(CompressionLevel.allCases) { Text($0.displayName).tag($0) }
                    }
                    // Developers only: outside developer mode 7-Zip always opens RAR
                    // (`AppSettings.routing` ignores the switch there too).
                    if settings.developerMode {
                        Toggle("Open RAR with rars", isOn: $settings.rarsOpensRar)
                    }
                } header: {
                    Text("Creating Archives")
                }

                Section {
                    NavigationLink("Storage") { StorageView() }
                }

                Section("Help") {
                    NavigationLink("App Guide") { AppGuideView() }
                    NavigationLink("Format Guide") { FormatGuideView() }
                }

                if settings.developerMode {
                    DeveloperSection(showsConsole: $showsConsole, isExporting: $isExportingLog, showsWelcome: $showsWelcome)
                }

                Section("About") {
                    LabeledContent("App", value: AppInfo.version)
                        .contentShape(Rectangle())
                        .onTapGesture(perform: versionTapped)
                    NavigationLink("Backends") { BackendsView() }
                    NavigationLink("About \(AppInfo.displayName)") { AboutAppView() }
                    NavigationLink("Privacy Policy") { PrivacyPolicyView() }
                    NavigationLink("Open Source Acknowledgements") { OpenSourceView() }
                }
            }
            .navigationTitle("Settings")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .sheet(isPresented: $showsConsole) { ConsoleView() }
            .sheet(isPresented: $showsWelcome) { WelcomeView { showsWelcome = false } }
            .logExporter(isPresented: $isExportingLog)
            .alert("Developer mode is on", isPresented: $developerNotice) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("How did you find it?")
            }
        }
    }

    /// Seven taps on the version turn on developer mode (like HNReader).
    private func versionTapped() {
        guard !settings.developerMode else { return }
        versionTaps += 1
        if versionTaps >= 7 {
            settings.developerMode = true
            developerNotice = true
            versionTaps = 0
        }
    }
}
