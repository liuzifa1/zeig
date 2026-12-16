import SwiftUI
import ZeigBackends
import ZeigCore
import ZeigDesign
import ZeigStore

/// Settings → Developer (tap the App version seven times): the console (full sheet, and the
/// picture-in-picture window), the log's export, capturing native output, the Font Lab, the
/// welcome guide (to see it again), test archives (big enough to watch the progress ring and
/// the Live Activity), and turning developer mode off again. (Open RAR with rars,
/// also for developers only, sits under Creating Archives with the other RAR choice.)
///
/// What it presents (the console, the guide, the log exporter) is shown by `SettingsView`, from
/// these bindings. A modifier on a `Form` section applies to every row in it, so a `.sheet` here
/// presented once per row: one tap tried four sheets at once, UIKit refused the extras, and
/// Settings closed with the guide.
struct DeveloperSection: View {
    @Environment(AppSettings.self) private var settings
    @Environment(FileLibrary.self) private var library
    @Binding var showsConsole: Bool
    @Binding var isExporting: Bool
    @Binding var showsWelcome: Bool

    var body: some View {
        @Bindable var settings = settings
        Section {
            Button("Open Console") { showsConsole = true }
            #if os(iOS)
            if ConsolePictureInPicture.isSupported {
                // Every press goes to `toggle()`, whatever the switch shows: if the window isn't
                // up, it brings it up. The switch follows what iOS confirms.
                Toggle("Picture in picture", isOn: Binding(
                    get: { ConsolePictureInPicture.shared.state.showsOn },
                    set: { _ in ConsolePictureInPicture.shared.toggle() }
                ))
                if ConsolePictureInPicture.shared.state.failed {
                    Text("Picture in picture didn't start. Try again.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }
            #endif
            Toggle("Capture native output", isOn: $settings.capturesNativeOutput)
            NavigationLink("Font Lab") { FontLabView() }
            Button("Show Welcome Guide") { showsWelcome = true }
            Button("Add Sample Files") {
                guard let samples = FileLibrary.bundledSamples else { return }
                do { try library.addSamples(from: samples) } catch { ZeigLog.error("library", "couldn't add the sample files: \(error)") }
            }
        } header: {
            Text("Developer")
        }
        Section {
            Menu("Make Test Archive") {
                ForEach(TestData.sizes, id: \.self) { size in
                    Button(TestData.label(size: size)) { makeTestArchive(size: size) }
                }
            }
        } footer: {
            Text("A 7z of made-up data in the Zeig! folder, to watch compressing and extracting with: the progress ring, the progress sheet and the Live Activity (go to the Home Screen while it runs).")
        }
        Section {
            Button("Export Log…") { isExporting = true }
            ShareLink(item: ZeigLog.export()) { Text("Share Log") }
            Button("Clear Log", role: .destructive) { ZeigLog.clear() }
            Button("Turn Off Developer Mode", role: .destructive) {
                #if os(iOS)
                ConsolePictureInPicture.shared.stop()
                #endif
                settings.capturesNativeOutput = false
                settings.developerMode = false
            }
        }
    }

    /// Makes made-up data (`TestData`) in a temporary folder and compresses it into the Zeig!
    /// folder as a background job, so both steps show in the progress ring and the Live
    /// Activity; the archive is then there to extract.
    private func makeTestArchive(size: UInt64) {
        let name = TestData.name(size: size)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("TestData-\(UUID().uuidString)", isDirectory: true)
        let source = folder.appendingPathComponent(name + ".txt")
        let destination = FileNaming.unique(library.root.appendingPathComponent(name + ".7z"))
        let request = PackRequest(destination: destination, sources: [source], format: .sevenZip, level: .fast)
        let service = ArchiveService(settings: settings.routing)
        let operation = OperationModel()
        let library = library
        ZeigLog.info("developer", "making a \(TestData.label(size: size)) test archive")
        Task {
            defer { try? FileManager.default.removeItem(at: folder) }
            do throws(ArchiveError) {
                _ = try await operation.runJob(.compressing, name: destination.lastPathComponent, result: { $0.files.first }) { (progress) throws(ArchiveError) in
                    try await Self.writeTestData(size: size, to: source, progress: progress)
                    return try await service.create(request, progress: progress)
                }
                library.noteChange()
            } catch .cancelled {
                library.noteChange()
            } catch {
                OperationCenter.shared.post(String(localized: "Can't make the test archive"), error.detail.map { error.message + "\n\n" + $0 } ?? error.message)
            }
        }
    }

    /// Off the main actor: writing a gigabyte takes a few seconds.
    private nonisolated static func writeTestData(size: UInt64, to url: URL, progress: ArchiveProgress) async throws(ArchiveError) {
        let failure = await Task.detached { () -> ArchiveError? in
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try TestData.write(size: size, to: url) { progress.report($0, $1) }
                return nil
            } catch is CancellationError {
                return .cancelled
            } catch {
                return .io(detail: error.localizedDescription)
            }
        }.value
        if let failure { throw failure }
    }
}

/// Developer → Font Lab: a face and a size for each kind of text, with a live preview.
/// Changes apply to the whole app at once.
struct FontLabView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.fontTheme) private var fonts

    var body: some View {
        Form {
            Section("Preview") {
                FontPreview()
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }
            ForEach(FontRole.allCases) { role in
                Section {
                    NavigationLink {
                        FontPicker(role: role)
                    } label: {
                        LabeledContent("Font", value: fonts.face(role).name)
                    }
                    VStack(alignment: .leading) {
                        LabeledContent("Size", value: fonts.scale(role).formatted(.percent.precision(.fractionLength(0))))
                        Slider(value: scaleBinding(role), in: 0.7...1.5, step: 0.05)
                    }
                } header: {
                    Text(role.name)
                } footer: {
                    Text(role.explanation)
                }
            }
            Section {
                Button("Reset All Fonts") {
                    settings.fontFaceIDs = [:]
                    settings.fontScales = [:]
                }
                .disabled(settings.fontFaceIDs.isEmpty && settings.fontScales.isEmpty)
            }
        }
        .navigationTitle("Font Lab")
        .inlineNavigationTitle()
    }

    private func scaleBinding(_ role: FontRole) -> Binding<Double> {
        Binding(
            get: { settings.fontScales[role.rawValue] ?? 1 },
            set: { settings.fontScales[role.rawValue] = abs($0 - 1) < 0.001 ? nil : $0 }
        )
    }
}

/// A miniature Browse screen and a guide paragraph in the current fonts.
private struct FontPreview: View {
    @Environment(\.fontTheme) private var fonts

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Browse").font(fonts.font(.title))
                Text("12 items · 48 MB").font(fonts.font(.subtitle, .subheadline)).foregroundStyle(.secondary)
            }
            ForEach([("Holiday Photos", "folder.fill", "Oct 27, 2026"), ("backup.tar.xz", "doc.zipper", "1.2 GB · Oct 26, 2026")], id: \.0) { name, symbol, detail in
                HStack(spacing: 12) {
                    Image(systemName: symbol).font(.title3).foregroundStyle(.tint).frame(width: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).font(fonts.font(.fileName))
                        Text(detail).font(fonts.font(.subtitle)).foregroundStyle(.secondary)
                    }
                }
            }
            HStack {
                Text("All Files (3)").font(fonts.font(.indicator))
                ExperimentalBadge()
            }
            Text("A solid archive compresses all files as one stream: smaller for many similar files, but slower to open one file.")
                .font(fonts.font(.guide))
                .foregroundStyle(.secondary)
        }
    }
}

/// Every face for one role: the built-in ones, then each installed family, searchable.
private struct FontPicker: View {
    let role: FontRole
    @Environment(AppSettings.self) private var settings
    @Environment(\.fontTheme) private var fonts
    @State private var query = ""

    var body: some View {
        let families = FontFace.installedFamilies.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }
        List {
            Section("Built in") {
                ForEach(FontFace.builtIn) { row($0) }
            }
            Section("Installed (\(families.count))") {
                ForEach(families, id: \.self) { row(.installed(family: $0)) }
            }
        }
        .searchable(text: $query, prompt: "Font families")
        .navigationTitle(role.name)
        .inlineNavigationTitle()
    }

    private func row(_ face: FontFace) -> some View {
        Button {
            settings.fontFaceIDs[role.rawValue] = face == .system ? nil : face.id
        } label: {
            HStack {
                Text(face.name)
                    .font(face.font(role.defaultStyle == .largeTitle ? .title2 : .body, weight: role.defaultWeight))
                    .foregroundStyle(.primary)
                Spacer()
                if fonts.face(role) == face {
                    Image(systemName: "checkmark").foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
