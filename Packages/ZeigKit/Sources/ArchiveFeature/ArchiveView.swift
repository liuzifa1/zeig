import SwiftUI
import ZeigBackends
import ZeigCore
import ZeigDesign
import ZeigStore

/// What's in an archive, and the opened listing shared by its folder screens.
@MainActor
@Observable
final class ArchiveModel {
    let url: URL
    var listing: ArchiveListing?
    var tree = ArchiveTree(entries: [])
    var password: String?
    var failed = false
    let actions = ArchiveActions()
    /// Extract All's own operation: its button shows the progress and the result, so it
    /// doesn't share the overlay and the "Extracted" alert with the other actions.
    let extractAll = ArchiveActions()
    /// Getting a file out to preview it: its row shows the progress (tap it to stop), not the
    /// overlay, so it has its own operation.
    let previewing = OperationModel()
    /// The entry being got out for a preview, whose row shows the ring.
    var previewPath: String?

    init(url: URL) {
        self.url = url
    }

    func load(service: ArchiveService) async {
        guard listing == nil else { return }
        guard let (listing, password) = await actions.open(url, service: service) else {
            failed = true
            return
        }
        self.listing = listing
        self.password = password
        tree = ArchiveTree(entries: listing.entries)
    }

    var summary: String {
        guard let listing else { return url.lastPathComponent }
        let files = listing.entries.filter { !$0.isDirectory }
        let size = files.reduce(UInt64(0)) { $0.addingSaturating($1.size) }
        let count = files.count == 1 ? String(localized: "1 file") : String(localized: "\(files.count) files")
        let format = listing.format?.displayName ?? String(localized: "Archive")
        return "\(format) · \(count) · \(size.formattedByteCount)"
    }

    /// Extracts `entries` (everything when `nil`) next to the archive, for a long-press.
    func extract(_ entries: [ArchiveEntry]?, service: ArchiveService, library: FileLibrary, recent: RecentStore) async {
        await actions.extract(
            url, listing: listing, entries: entries, password: password,
            service: service, library: library, recent: recent
        )
    }
}

/// An archive's contents: browse its folders (each a `LibraryRoute.archiveFolder`), preview a
/// file (tap), extract one item (long-press), or extract everything into a new folder next to
/// the archive (`ExtractAllButton`). The model comes from the stack's navigator, which shares
/// it with the archive's folder screens.
struct ArchiveView: View {
    let model: ArchiveModel
    @Environment(AppSettings.self) private var settings
    @Environment(FileLibrary.self) private var library
    @Environment(RecentStore.self) private var recent
    @Environment(LibraryNavigator.self) private var navigator
    @State private var showsInfo = false

    private var service: ArchiveService { ArchiveService(settings: settings.routing) }

    var body: some View {
        ArchiveFolderList(model: model, path: "")
            .libraryTopBar(title: model.url.lastPathComponent) {
                ArchiveMenu(model: model, showsInfo: $showsInfo)
            }
            .pinnedTopBar {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.summary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    ExtractAllButton(actions: model.extractAll, isEnabled: model.listing != nil) {
                        Task { await extractAll() }
                    } open: { folder in
                        open(extracted: folder)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 10)
            }
            .alert("Extracted", isPresented: Binding(get: { model.actions.extracted != nil }, set: { if !$0 { model.actions.extracted = nil } })) {
                Button("Show Folder") {
                    if let folder = model.actions.extracted { open(extracted: folder) }
                    model.actions.extracted = nil
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text("The files are in “\(model.actions.extracted?.lastPathComponent ?? "")”.")
            }
            .sheet(isPresented: $showsInfo) {
                if let listing = model.listing { ArchiveInfoView(listing: listing).coversTopBar() }
            }
            .archiveActions(model.actions)
            .archiveActions(model.extractAll, showsProgress: false)
            .task {
                await model.load(service: service)
                if model.listing != nil { recent.record(library.relativePath(of: model.url), .opened) }
            }
            .environment(\.extractArchiveItems, ExtractItemsAction { entries in
                await model.extract(entries, service: service, library: library, recent: recent)
            })
    }

    /// Shows an extracted folder in this screen's place, with the folder it's in under it.
    private func open(extracted folder: URL) {
        navigator.showFolder(folder, replacingArchive: model.url)
    }

    private func extractAll() async {
        model.extractAll.extracted = nil
        await model.extractAll.extract(
            model.url, listing: model.listing, password: model.password,
            service: service, library: library, recent: recent
        )
    }
}

/// A folder inside an opened archive (`LibraryRoute.archiveFolder`). The archive's own screen,
/// under it in the stack, shows the alerts; this one shows the progress.
struct ArchiveFolderScreen: View {
    let model: ArchiveModel
    let path: String
    @Environment(AppSettings.self) private var settings
    @Environment(FileLibrary.self) private var library
    @Environment(RecentStore.self) private var recent
    @State private var showsInfo = false

    var body: some View {
        ArchiveFolderList(model: model, path: path)
            .libraryTopBar(title: path.split(separator: "/").last.map(String.init) ?? path) {
                ArchiveMenu(model: model, showsInfo: $showsInfo)
            }
            .overlay { OperationOverlay(model.actions.operation) }
            .animation(.default, value: model.actions.operation.isRunning)
            .sheet(isPresented: $showsInfo) {
                if let listing = model.listing { ArchiveInfoView(listing: listing).coversTopBar() }
            }
            .environment(\.extractArchiveItems, ExtractItemsAction { entries in
                await model.extract(entries, service: ArchiveService(settings: settings.routing), library: library, recent: recent)
            })
    }
}

/// An archive screen's ⋯ menu: test it, share it, its info. The top bar adds Settings after.
private struct ArchiveMenu: View {
    let model: ArchiveModel
    @Binding var showsInfo: Bool
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Section {
            Button("Test Archive", systemImage: "checkmark.seal") {
                guard let listing = model.listing else { return }
                Task { await model.actions.test(listing, password: model.password, service: ArchiveService(settings: settings.routing)) }
            }
            .disabled(model.listing == nil)
            ShareLink(item: model.url)
            Button("Info", systemImage: "info.circle") { showsInfo = true }
                .disabled(model.listing == nil)
        }
    }
}

/// Extract All, then while extracting a stop button with the progress around it (tap to
/// cancel), then Open Extracted. If that folder is gone by then, it offers Extract All again.
private struct ExtractAllButton: View {
    let actions: ArchiveActions
    let isEnabled: Bool
    let extract: () -> Void
    let open: (URL) -> Void

    private enum Phase: Hashable { case ready, running, done }

    private var phase: Phase {
        if actions.operation.isRunning { return .running }
        if let folder = actions.extracted, FileManager.default.fileExists(atPath: folder.path) { return .done }
        return .ready
    }

    var body: some View {
        Group {
            switch phase {
            case .running:
                Button { actions.operation.cancel() } label: {
                    ExtractProgressRing(operation: actions.operation)
                        .padding(9)
                        .frame(width: pageHeaderControlSize, height: pageHeaderControlSize)
                }
                .pageHeaderControl(in: Circle())
                .disabled(actions.operation.isCancelling)
                .accessibilityLabel("Stop extracting")
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            case .done:
                capsule("Open Extracted", systemImage: "folder") {
                    if let folder = actions.extracted { open(folder) }
                }
            case .ready:
                capsule("Extract All", systemImage: "arrow.down.doc", action: extract)
                    .disabled(!isEnabled)
            }
        }
        .animation(.snappy(duration: 0.3), value: phase)
    }

    private func capsule(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .fontWeight(.semibold)
                .lineLimit(1)
                // Full width; the archive's summary beside it gives way instead.
                .fixedSize()
                .padding(.horizontal, 16)
                .frame(height: pageHeaderControlSize)
        }
        .pageHeaderControl(in: Capsule())
        .transition(.scale(scale: 0.8).combined(with: .opacity))
    }
}

/// A stop symbol inside a ring that fills as the operation goes, or spins while the total
/// isn't known yet. Polls the operation's lock-protected numbers (see `OperationModel`).
private struct ExtractProgressRing: View {
    let operation: OperationModel
    var lineWidth: CGFloat = 3
    var symbolSize: CGFloat = 11

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
            let fraction = operation.fraction
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.3), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: fraction.map { max(0.02, $0) } ?? 0.25)
                    .stroke(.tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(fraction == nil ? spin(context.date) : -90))
                    .animation(.linear(duration: 0.15), value: fraction)
                Image(systemName: "stop.fill")
                    .font(.system(size: symbolSize, weight: .bold))
                    .foregroundStyle(.tint)
            }
        }
    }

    /// One turn a second.
    private func spin(_ date: Date) -> Double {
        date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1) * 360
    }
}

/// Lets a folder level inside an archive ask the archive screen to extract some entries.
private struct ExtractItemsAction {
    var action: @MainActor ([ArchiveEntry]) async -> Void
    @MainActor func callAsFunction(_ entries: [ArchiveEntry]) async { await action(entries) }
}

private extension EnvironmentValues {
    @Entry var extractArchiveItems = ExtractItemsAction { _ in }
}

/// One folder level of an open archive.
private struct ArchiveFolderList: View {
    let model: ArchiveModel
    let path: String
    @Environment(AppSettings.self) private var settings
    @Environment(\.extractArchiveItems) private var extractItems
    @State private var previewURL: URL?
    @State private var previewFolder: URL?
    @Environment(\.fontTheme) private var fonts
    @Environment(AudioPlayer.self) private var player
    @Environment(\.libraryLayout) private var layout

    var body: some View {
        List(model.tree.children(of: path)) { node in
            Group {
                if node.isDirectory {
                    NavigationLink(value: LibraryRoute.archiveFolder(model.url, path: node.path)) { row(node) }
                } else {
                    HStack(spacing: 12) {
                        Button { Task { await preview(node) } } label: { row(node) }
                            .buttonStyle(.plain)
                        if model.previewPath == node.path {
                            Button { model.previewing.cancel() } label: {
                                ExtractProgressRing(operation: model.previewing, lineWidth: 2.5, symbolSize: 8)
                                    .frame(width: 26, height: 26)
                            }
                            .buttonStyle(.borderless)
                            .disabled(model.previewing.isCancelling)
                            .accessibilityLabel("Stop opening \(node.name)")
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                        }
                    }
                    .animation(.snappy(duration: 0.3), value: model.previewPath == node.path)
                }
            }
            .contextMenu {
                Button(node.isDirectory ? "Extract Folder" : "Extract", systemImage: "arrow.down.doc") {
                    Task { await extractItems(model.tree.entries(for: node)) }
                }
            }
            .pinnedListRowMargin(besideSidebar: layout == .split)
        }
        .listStyle(.plain)
        .overlay {
            if model.listing == nil && !model.failed {
                ProgressView()
            } else if model.failed {
                ContentUnavailableView("Can't Open Archive", systemImage: "exclamationmark.triangle")
            } else if model.tree.children(of: path).isEmpty {
                ContentUnavailableView("Empty", systemImage: "doc.zipper")
            }
        }
        .filePreview($previewURL)
        .onChange(of: previewURL) { _, url in
            if url != nil { player.notePreview() }
            // The preview's copy is temporary; remove it when the preview closes.
            if url == nil, let folder = previewFolder {
                try? FileManager.default.removeItem(at: folder)
                previewFolder = nil
            }
        }
    }

    private func row(_ node: ArchiveTree.Node) -> some View {
        HStack(spacing: 12) {
            FileIcon(isDirectory: node.isDirectory, format: FormatDetector.format(forName: node.name), fileName: node.name)
            VStack(alignment: .leading, spacing: 2) {
                Text(node.name).font(fonts.font(.fileName)).lineLimit(2)
                Text(detail(node)).font(fonts.font(.subtitle)).foregroundStyle(.secondary)
            }
            // The icon's own label is text too: keep the separator under the name.
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            Spacer(minLength: 0)
            if node.entry?.isEncrypted == true {
                Image(systemName: "lock.fill").foregroundStyle(.secondary).accessibilityLabel("Encrypted")
            }
        }
        .contentShape(Rectangle())
    }

    private func detail(_ node: ArchiveTree.Node) -> String {
        var parts = node.isDirectory && node.size == 0 ? [] : [node.size.formattedByteCount]
        if let date = node.entry?.modified { parts.append(date.formatted(date: .abbreviated, time: .shortened)) }
        return parts.joined(separator: " · ")
    }

    /// Extracts one file to a temporary folder and opens it (audio in the player, which keeps
    /// the copy until it moves on; anything else in the preview sheet), asking for the
    /// password first if the entry is encrypted. Its row shows the progress in a ring that stops
    /// it when tapped: the file may be huge, and solid archives decompress everything before it
    /// too.
    private func preview(_ node: ArchiveTree.Node) async {
        guard let listing = model.listing, let entry = node.entry, model.previewPath == nil else { return }
        model.previewPath = node.path
        defer { model.previewPath = nil }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Preview-\(UUID().uuidString)")
        let service = ArchiveService(settings: settings.routing)
        do {
            let result = try await model.actions.withPassword(for: model.url, initial: model.password) { (password) throws(ArchiveError) in
                try await model.previewing.run(String(localized: "Opening \(node.name)…")) { (progress) throws(ArchiveError) in
                    try await service.extract(listing, entries: [entry], to: folder, password: password, progress: progress)
                }
            }
            guard let result else {
                try? FileManager.default.removeItem(at: folder)
                return
            }
            model.password = result.password
            let file = folder.appendingPathComponent(node.path)
            if AudioPlayer.canPlay(file), let queue = PlayQueue([file], startingAt: file, isPlayable: { _ in true }) {
                player.play(queue, from: model.url.lastPathComponent, temporaryFolder: folder)
            } else {
                previewFolder = folder
                previewURL = file
            }
        } catch .cancelled {
            try? FileManager.default.removeItem(at: folder)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            model.actions.alert = AlertContent(title: String(localized: "Can't preview \(node.name)"), message: error.message, detail: error.detail)
        }
    }
}

/// The archive's Info sheet: what's inside, how well it's compressed, how, and which engine
/// opened it. A medium-height sheet; scroll for the rest.
private struct ArchiveInfoView: View {
    let listing: ArchiveListing
    @Environment(\.dismiss) private var dismiss
    @Environment(\.fontTheme) private var fonts

    var body: some View {
        let stats = listing.statistics
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        FileIcon(isDirectory: false, format: listing.format, fileName: listing.url.lastPathComponent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(listing.url.lastPathComponent).font(fonts.font(.fileName, .headline)).lineLimit(2)
                            Text(listing.format.map { String(localized: "\($0.displayName) archive") } ?? String(localized: "Archive"))
                                .font(fonts.font(.subtitle, .subheadline))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Size") {
                    if let ratio = stats.ratio {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Compressed to \(percent(ratio))")
                                Spacer()
                                if let savings = stats.savings, savings > 0 {
                                    Text("saves \(percent(savings))").foregroundStyle(.green)
                                }
                            }
                            .font(fonts.font(.indicator))
                            ProgressView(value: min(ratio, 1))
                                .tint(ratio < 1 ? .green : .orange)
                        }
                    }
                    LabeledContent("Original", value: stats.originalSize.formattedByteCount)
                    LabeledContent("Archive", value: stats.archiveSize.formattedByteCount)
                }

                Section("Contents") {
                    LabeledContent("Files", value: "\(stats.fileCount)")
                    LabeledContent("Folders", value: "\(stats.folderCount)")
                    if stats.encryptedCount > 0 {
                        LabeledContent("Encrypted", value: stats.encryptedCount == stats.fileCount ? String(localized: "All files") : String(localized: "\(stats.encryptedCount) files"))
                    }
                    if let newest = stats.newest {
                        LabeledContent("Newest", value: newest.formatted(date: .abbreviated, time: .shortened))
                    }
                    if let oldest = stats.oldest, oldest != stats.newest {
                        LabeledContent("Oldest", value: oldest.formatted(date: .abbreviated, time: .shortened))
                    }
                }

                Section("Compression") {
                    if let name = listing.info.formatName {
                        LabeledContent("Format", value: name)
                    }
                    if let method = listing.info.method {
                        LabeledContent("Method", value: method)
                    }
                    if let solid = listing.info.isSolid {
                        LabeledContent("Solid", value: solid ? String(localized: "Yes") : String(localized: "No"))
                    }
                    if let volumes = listing.info.volumeCount, volumes > 1 {
                        LabeledContent("Parts", value: "\(volumes)")
                    }
                    if let comment = listing.info.comment {
                        LabeledContent("Comment") { Text(comment).textSelection(.enabled) }
                    }
                }

                Section {
                    LabeledContent("Opened with", value: listing.backend.displayName)
                } footer: {
                    if listing.usedFallback {
                        Text("The usual engine for this format couldn't open the file, so \(listing.backend.displayName) did.")
                    } else if listing.backend == .rars {
                        Text("Opened with rars, as set in Settings › Developer.")
                    }
                }
            }
            .environment(\.defaultMinListRowHeight, 36)
            .navigationTitle("Info")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .accessibilityLabel("Close")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }
}
