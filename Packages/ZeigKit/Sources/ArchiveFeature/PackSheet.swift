import SwiftUI
import ZeigBackends
import ZeigCore
import ZeigDesign
import ZeigStore

/// The create sheet: name, format, level and password, with the format's advanced settings on
/// a page of their own (`PackAdvancedSettings`). Each has a one-line explanation and an ⓘ for
/// the full one.
struct PackSheet: View {
    let sources: PackSources
    /// Called when creating starts and the sheet closes (the folder leaves selection mode).
    let onCreated: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(FileLibrary.self) private var library
    @Environment(RecentStore.self) private var recent
    @Environment(\.dismiss) private var dismiss

    @State private var format: ArchiveFormat = .zip
    @State private var level: CompressionLevel = .normal
    @State private var stem = ""
    @State private var password = ""
    @State private var showsPassword = false
    @State private var advanced: [String: String] = [:]
    @State private var guide: GuideTopic?
    @State private var isCreating = false
    @State private var showsRarNote = false
    @State private var loaded = false

    private var router: BackendRouter { BackendRouter(settings: settings.routing) }

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                formatSection
                Section("Compression") {
                    Picker("Level", selection: $level) {
                        ForEach(CompressionLevel.allCases) { Text($0.displayName).tag($0) }
                    }
                    explanation(
                        level == .store ? String(localized: "Copies files as they are. Best for photos and videos.") : String(localized: "Higher levels are smaller but slower."),
                        topic: "compression-level"
                    )
                }
                if format.supportsPassword { passwordSection }
                if !FormatOptions.options(for: format).isEmpty { advancedSection }
            }
            .navigationTitle("New Archive")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                        .accessibilityLabel("Cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create", systemImage: "checkmark", action: create)
                        .accessibilityLabel("Create")
                        .disabled(!canCreate)
                }
            }
            .guideSheet($guide)
        }
        .onAppear(perform: loadDefaults)
        .onChange(of: format) { _, new in
            advanced = settings.advanced(for: new)
            if new == .rar, !settings.hasSeenRarNote { showsRarNote = true }
        }
        // Once, the first time RAR is picked: what to expect from other RAR apps.
        .alert("About RAR Compatibility", isPresented: $showsRarNote) {
            Button("OK") { settings.hasSeenRarNote = true }
        } message: {
            Text("RAR archives made by Zeig! may not open fully in some RAR apps, especially older versions. For important files, keep the originals until you've opened the archive where you need it.")
        }
    }

    // MARK: Sections

    private var nameSection: some View {
        Section {
            HStack(spacing: 2) {
                TextField("Name", text: $stem)
                    .autocorrectionDisabled()
                Text("." + format.fileExtension)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            Text(sources.urls.count == 1 ? "From “\(sources.urls[0].lastPathComponent)”." : "From \(sources.urls.count) items.")
        }
    }

    private var formatSection: some View {
        Section("Format") {
            Picker("Format", selection: $format) {
                Section("Common") {
                    ForEach(ArchiveFormat.common) { Text($0.displayName).tag($0) }
                }
                Section("More formats") {
                    ForEach(router.creatableFormats.filter { !ArchiveFormat.common.contains($0) }) { format in
                        Text(format.displayName).tag(format)
                    }
                }
            }
            if format == .rar {
                explanation(String(localized: "Some RAR apps, older ones especially, may not open every archive fully. Keep the originals of important files."), topic: "rar-creation")
            } else if format.isSingleFile {
                explanation(
                    singleFileProblem ?? String(localized: "Compresses one file, without folders."),
                    topic: "single-file",
                    warning: singleFileProblem != nil
                )
            } else {
                explanation(formatSummary, topic: "choosing-format")
            }
        }
    }

    private var passwordSection: some View {
        Section {
            HStack {
                Group {
                    if showsPassword {
                        TextField("Password (optional)", text: $password)
                    } else {
                        SecureField("Password (optional)", text: $password)
                    }
                }
                // No `.newPassword`: that makes iOS offer a strong password and to save it in
                // Passwords, and the offer swallows what's typed. An archive's password isn't
                // an account's, and Zeig says it doesn't keep it.
                .autocorrectionDisabled()
                Button {
                    showsPassword.toggle()
                } label: {
                    Image(systemName: showsPassword ? "eye.slash" : "eye")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(showsPassword ? "Hide password" : "Show password")
            }
        } header: {
            Text("Password")
        } footer: {
            Text("Zeig! doesn't keep the password. If it's forgotten, the files can't be recovered.")
        }
    }

    private var advancedSection: some View {
        Section {
            NavigationLink("Advanced settings") {
                PackAdvancedSettings(format: format, hasPassword: !password.isEmpty, advanced: $advanced)
            }
        } footer: {
            Text("Most people never change these.")
        }
    }

    private func explanation(_ text: String, topic: GuideTopic.ID, warning: Bool = false) -> some View {
        GuideExplanation(text: text, topic: topic, warning: warning, guide: $guide)
    }

    // MARK: Logic

    private var formatSummary: String {
        switch format {
        case .zip: String(localized: "Opens everywhere, no extra app needed.")
        case .sevenZip: String(localized: "Smaller than ZIP; needs 7-Zip or a similar app to open.")
        case .tarGzip, .tarXz, .tarBzip2, .tarZstd, .tarLz4: String(localized: "The usual format on Mac and Linux. Can't be encrypted.")
        case .tar: String(localized: "Packs files without compressing them.")
        case .iso: String(localized: "A disc image that computers can mount like a drive.")
        default: String(localized: "Opens in most archive apps.")
        }
    }

    private var singleFileProblem: String? {
        let isFolder = sources.urls.first.map { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true } ?? false
        guard sources.urls.count != 1 || isFolder else { return nil }
        let tarVersion = ArchiveFormat.allCases.first { FormatDetector.compressor(of: $0) == format }
        let name = format.displayName
        return tarVersion.map { String(localized: "\(name) holds exactly one file. For folders, use \($0.displayName).") }
            ?? String(localized: "\(name) holds exactly one file.")
    }

    private var canCreate: Bool {
        !stem.trimmingCharacters(in: .whitespaces).isEmpty && !isCreating
            && !(format.isSingleFile && singleFileProblem != nil)
    }

    private func loadDefaults() {
        guard !loaded else { return }
        loaded = true
        format = router.creator(for: settings.defaultFormat) != nil ? settings.defaultFormat : .zip
        level = settings.defaultLevel
        advanced = settings.advanced(for: format)
        stem = FileNaming.split(FileNaming.archiveName(for: sources.urls, format: .zip)).stem
    }

    /// Closes the sheet at once and creates the archive as a background job (the top bar's
    /// ring, the progress sheet, the Live Activity). What went wrong, if anything, comes up as
    /// an alert from `OperationCenter`, since this sheet is gone by then.
    private func create() {
        guard !isCreating else { return }
        isCreating = true
        let name = stem.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/", with: "-")
        let destination = FileNaming.unique(sources.folder.appendingPathComponent(name + "." + format.fileExtension))
        let request = PackRequest(
            destination: destination, sources: sources.urls, format: format, level: level,
            password: password, advanced: advanced
        )
        let service = ArchiveService(settings: settings.routing)
        let operation = OperationModel()
        let (settings, library, recent, format, advanced) = (settings, library, recent, format, advanced)
        settings.remember(advanced, for: format)
        onCreated()
        dismiss()
        Task {
            do throws(ArchiveError) {
                let result = try await operation.runJob(.compressing, name: destination.lastPathComponent, result: { $0.files.first }) { (progress) throws(ArchiveError) in
                    try await service.create(request, progress: progress)
                }
                library.noteChange()
                if let first = result.files.first { recent.record(library.relativePath(of: first), .created) }
                if case .failed(let error) = result.verification {
                    OperationCenter.shared.post(
                        String(localized: "7-Zip couldn't read the archive back"),
                        String(localized: "Zeig! checks every RAR archive it makes with 7-Zip, and this check failed, so other apps may not open it. It has been kept so you can try it; your original files weren't changed.")
                            + "\n\n" + (error.detail ?? error.message)
                    )
                }
            } catch .cancelled {
                library.noteChange()
            } catch {
                OperationCenter.shared.post(String(localized: "Can't create \(destination.lastPathComponent)"), error.detail.map { error.message + "\n\n" + $0 } ?? error.message)
            }
        }
    }
}

/// New Archive → Advanced settings: the options of one format.
private struct PackAdvancedSettings: View {
    let format: ArchiveFormat
    let hasPassword: Bool
    @Binding var advanced: [String: String]
    @State private var guide: GuideTopic?

    var body: some View {
        Form {
            ForEach(FormatOptions.options(for: format)) { option in
                optionRow(option)
            }
        }
        .navigationTitle("Advanced Settings")
        .inlineNavigationTitle()
        .guideSheet($guide)
    }

    @ViewBuilder
    private func optionRow(_ option: FormatOption) -> some View {
        let binding = Binding(get: { advanced[option.id] ?? option.defaultValue }, set: { advanced[option.id] = $0 })
        let disabled = option.needsPassword && !hasPassword
        VStack(alignment: .leading, spacing: 6) {
            Group {
                switch option.kind {
                case .choice(let choices):
                    Picker(option.title, selection: binding) {
                        ForEach(choices) { Text($0.label).tag($0.value) }
                    }
                case .toggle:
                    Toggle(option.title, isOn: Binding(get: { binding.wrappedValue == "on" }, set: { binding.wrappedValue = $0 ? "on" : "off" }))
                case .text(let placeholder):
                    LabeledContent(option.title) {
                        TextField(placeholder, text: binding)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            // Only the control: the explanation and its ⓘ stay usable.
            .disabled(disabled)
            GuideExplanation(text: disabled ? String(localized: "Needs a password.") + " " + option.summary : option.summary, topic: option.guide, guide: $guide)
        }
    }
}

/// A short explanation with an ⓘ that opens the guide topic.
private struct GuideExplanation: View {
    let text: String
    let topic: GuideTopic.ID
    var warning = false
    @Binding var guide: GuideTopic?
    @Environment(\.fontTheme) private var fonts

    var body: some View {
        // Centered on the whole text, not its first line, so the ⓘ sits beside a long
        // explanation rather than above its middle.
        HStack(alignment: .center) {
            Text(text)
                .font(fonts.font(.guide))
                .foregroundStyle(warning ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
            Spacer(minLength: 4)
            Button {
                guide = GuideTopic.topic(topic)
            } label: {
                Image(systemName: "info.circle")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("More about this")
        }
    }
}

private extension View {
    /// Shows the guide topic an ⓘ asked for.
    func guideSheet(_ guide: Binding<GuideTopic?>) -> some View {
        sheet(item: guide) { topic in
            NavigationStack {
                GuideTopicView(topic: topic)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close", systemImage: "xmark") { guide.wrappedValue = nil }
                                .accessibilityLabel("Close")
                        }
                    }
            }
        }
    }
}
