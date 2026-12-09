import SwiftUI
import UniformTypeIdentifiers
import ZeigBackends
import ZeigCore
import ZeigDesign
import ZeigStore

/// A screen of files: a folder of the library, every file of a kind, or the Recent list, under
/// the shared top bar (`libraryTopBar`): back and forward, the large title with the count and
/// size under it, and the ⋯ menu (`FolderMenu`). While selecting, Select All and Done take the
/// bar, and the selection toolbar the tab bar's place.
public struct FolderView: View {
    @State private var model: FolderModel
    @Environment(FileLibrary.self) private var library
    @Environment(RecentStore.self) private var recent

    public init(_ source: FolderModel.Source) {
        _model = State(initialValue: FolderModel(source))
    }

    public var body: some View {
        @Bindable var model = model
        FolderContent(model: model)
            .libraryTopBar(
                title: model.isSelecting ? selectionTitle : model.title(libraryRoot: library.root),
                // Kept while selecting: a two-finger drag turns selecting on mid-gesture, and
                // dropping the line would shift the rows up under the fingers, which ends the
                // drag after a row or two.
                subtitle: model.summary,
                selecting: model.isSelecting ? TopBarSelection(
                    allSelected: model.allSelected,
                    toggleAll: { model.toggleSelectAll() },
                    done: { model.isSelecting = false }
                ) : nil
            ) {
                FolderMenu(model: model)
            }
            .confirmationDialog("Clear the Recent list?", isPresented: $model.isConfirmingClear, titleVisibility: .visible) {
                Button("Clear Recent", role: .destructive) { recent.clear() }
            } message: {
                Text("The files themselves stay where they are.")
            }
            .onAppear {
                guard model.listsRecent else { return }
                recent.prune { library.item(atRelativePath: $0) != nil }
                model.extraSelectionAction = .init(title: String(localized: "Remove from Recent"), systemImage: "minus.circle") { items in
                    for item in items { recent.remove(item.relativePath) }
                    model.isSelecting = false
                }
            }
    }

    private var selectionTitle: String {
        model.selection.count == 1 ? String(localized: "1 Item") : String(localized: "\(model.selection.count) Items")
    }
}

/// A folder screen's ⋯ menu, like Files': what you can add or do here (Select, New Folder,
/// Import, Paste; Clear Recent in Recent), then View as Icons or List, then a Sort By submenu
/// showing the current order (choose the current key again to flip it). The top bar adds
/// Settings after it.
public struct FolderMenu: View {
    let model: FolderModel
    @Environment(FileLibrary.self) private var library
    @Environment(RecentStore.self) private var recent
    @Environment(AppSettings.self) private var settings

    public init(model: FolderModel) {
        self.model = model
    }

    public var body: some View {
        @Bindable var settings = settings
        Section {
            Button("Select", systemImage: "checkmark.circle") { model.isSelecting = true }
                .disabled(model.rows.isEmpty)
            Button("New Folder", systemImage: "folder.badge.plus") { model.isCreatingFolder = true }
            Button("Import from Files…", systemImage: "square.and.arrow.down") { model.isImporting = true }
            if FilePasteboard.hasFiles {
                Button("Paste", systemImage: "doc.on.clipboard") {
                    Task { await paste() }
                }
            }
        }
        Section {
            Picker("View as", selection: $settings.fileViewStyle) {
                Label("Icons", systemImage: "square.grid.2x2").tag(FileViewStyle.icons)
                Label("List", systemImage: "list.bullet").tag(FileViewStyle.list)
            }
            .pickerStyle(.inline)
        }
        if model.isSortable {
            Section {
                Menu {
                    ForEach(FileSort.Key.allCases, id: \.self) { key in
                        // A toggle shows the check; turning the current one "off" flips its order.
                        Toggle(isOn: Binding(
                            get: { settings.fileSort.key == key },
                            set: { _ in settings.fileSort = settings.fileSort.choosing(key) }
                        )) {
                            Text(key.title)
                            if settings.fileSort.key == key { Text(settings.fileSort.directionTitle) }
                        }
                    }
                } label: {
                    Text("Sort By")
                    Text(settings.fileSort.key.title)
                    Image(systemName: "arrow.up.arrow.down")
                }
            }
        }
        if model.listsRecent {
            Section {
                Button("Clear Recent", systemImage: "trash", role: .destructive) { model.isConfirmingClear = true }
                    .disabled(recent.entries.isEmpty)
            }
        }
    }

    private func paste() async {
        do {
            let copies = try await FilePasteboard.paste(into: model.folder ?? library.root, library: library)
            for copy in copies { recent.record(library.relativePath(of: copy), .imported) }
        } catch {
            model.actions.alert = AlertContent(title: String(localized: "Can't paste"), message: error.localizedDescription)
        }
    }
}

extension FileSort.Key {
    var title: String {
        switch self {
        case .name: String(localized: "Name")
        case .kind: String(localized: "Kind")
        case .date: String(localized: "Date")
        case .size: String(localized: "Size")
        }
    }
}

extension FileSort {
    /// The current key's order, under its name in the menu.
    var directionTitle: String {
        switch key {
        case .name, .kind: ascending ? String(localized: "A to Z") : String(localized: "Z to A")
        case .date: ascending ? String(localized: "Oldest first") : String(localized: "Newest first")
        case .size: ascending ? String(localized: "Smallest first") : String(localized: "Largest first")
        }
    }
}

/// A folder's items (or Recent's, or a kind's), as a list or a grid of icons (the ⋯ menu's View
/// as), with everything you can do to them:
/// - tap opens (folders and archives push, other files open in Quick Look);
/// - in the list, the chevron expands a folder inline;
/// - long-press opens the Files-style menu (`FileMenu`), for one item or the selection;
/// - two-finger drag (list) or Select in the ⋯ menu start selecting; the selection toolbar
///   (`SelectionToolbar`) then takes the tab bar's place;
/// - Move (menu or toolbar) opens the system's move sheet, which can also move files out of
///   the app's folder;
/// - swipe left to delete (list). Every delete is immediate (`FolderModel.delete`), as in
///   Files. In Recent the swipe also has Remove (from the list only), the full swipe.
public struct FolderContent: View {
    @Bindable var model: FolderModel
    /// Chevrons that expand folders inline (tapping a folder pushes it).
    var showsDisclosure: Bool
    @Environment(FileLibrary.self) private var library
    @Environment(RecentStore.self) private var recent
    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @State private var newName = ""

    public init(model: FolderModel, showsDisclosure: Bool = true) {
        self.model = model
        self.showsDisclosure = showsDisclosure
    }

    private var folderURL: URL { model.folder ?? library.root }
    /// Where Compress puts archives: this folder, or in Recent and kinds the selection's own
    /// folder.
    private var compressFolder: URL? {
        if case .folder = model.source { return folderURL }
        return nil
    }
    @Environment(\.fontTheme) private var fonts

    /// What the list depends on, beyond the model: files changing, Recent's entries, the order.
    private struct ReloadKey: Hashable {
        var changeCount: Int
        var source: FolderModel.Source
        var recent: [RecentEntry]
        var sort: FileSort
    }
    private var service: ArchiveService { ArchiveService(settings: settings.routing) }

    public var body: some View {
        content
            .overlay {
                if model.rows.isEmpty {
                    switch model.source {
                    case .recent:
                        ContentUnavailableView {
                            Label("Nothing Yet", systemImage: "clock")
                        } description: {
                            Text("Archives you open, create or extract show up here.")
                        }
                    case .kind(let kind):
                        ContentUnavailableView {
                            Label("No \(kind.title)", systemImage: "magnifyingglass")
                        } description: {
                            Text("Nothing in Zeig! is of this kind yet.")
                        }
                    case .tag(let name):
                        ContentUnavailableView {
                            Label("Nothing Tagged “\(name)”", systemImage: "tag")
                        } description: {
                            Text("Long-press a file and choose Tags… to tag it.")
                        }
                    case .folder:
                        ContentUnavailableView {
                            Label("No Files", systemImage: "folder")
                        } description: {
                            Text("Import files from the ⋯ menu, or add them in the Files app under On My iPhone › Zeig!.")
                        }
                    }
                }
            }
            .task(id: ReloadKey(
                changeCount: library.changeCount, source: model.source,
                recent: model.listsRecent ? recent.entries : [], sort: settings.fileSort
            )) {
                model.reload(library, recent: recent, sort: settings.fileSort)
            }
            .onChange(of: scenePhase) { _, phase in
                // Files may have been added in the Files app meanwhile.
                if phase == .active { model.reload(library, recent: recent, sort: settings.fileSort) }
            }
            .fileImporter(isPresented: $model.isImporting, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
                importFiles(result)
            }
            .alert("New Folder", isPresented: $model.isCreatingFolder) {
                TextField("Name", text: $newName)
                Button("Cancel", role: .cancel) { newName = "" }
                Button("Create") { createFolder() }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch settings.fileViewStyle {
        case .list: list
        case .icons: grid
        }
    }

    /// The icon view: a grid of large thumbnails with the name and size or date under each.
    /// No chevrons (folders push) and no swipes; long-press for the menu, Select to select.
    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100, maximum: 140), spacing: 12, alignment: .top)], spacing: 20) {
                ForEach(model.sections, id: \.title) { section in
                    Section {
                        ForEach(section.rows.filter { $0.depth == 0 }) { row in
                            FileTile(item: row.item, detail: row.detail, selection: model.isSelecting ? model.selection.contains(row.id) : nil, rename: renameAction(for: row.item))
                                .onTapGesture { tap(row.item) }
                                .contextMenu {
                                    FileMenu(items: menuItems(for: row.item), model: model, folder: compressFolder, service: service)
                                }
                        }
                    } header: {
                        if let title = section.title {
                            Text(title)
                                .font(fonts.font(.indicator, .subheadline))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .fileActions(model: model, folder: compressFolder)
    }

    private func tap(_ item: FileItem) {
        if model.isSelecting {
            if model.selection.contains(item.id) { model.selection.remove(item.id) } else { model.selection.insert(item.id) }
        } else {
            model.open(item)
        }
    }

    /// While `item` is being renamed: what its field calls when editing ends.
    private func renameAction(for item: FileItem) -> ((String?) -> Void)? {
        guard model.renaming?.id == item.id else { return nil }
        return { name in model.finishRename(item, to: name, library: library, recent: recent) }
    }

    /// Long-pressing a selected item acts on the whole selection, as in the list.
    private func menuItems(for item: FileItem) -> [FileItem] {
        model.isSelecting && model.selection.contains(item.id) ? model.selectedItems : [item]
    }

    private var list: some View {
        List(selection: $model.selection) {
            ForEach(model.sections, id: \.title) { section in
                if let title = section.title {
                    Section {
                        rows(section.rows)
                    } header: {
                        Text(title)
                            .font(fonts.font(.indicator, .subheadline))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    rows(section.rows)
                }
            }
        }
        .listStyle(.plain)
        // Recent's day headers: the page header already sits above the list, and the default
        // top margin doubled the gap between its subtitle and the first day.
        .contentMargins(.top, model.listsRecent ? 0 : nil, for: .scrollContent)
        .environment(\.defaultMinListHeaderHeight, 24)
        .contextMenu(forSelectionType: FileItem.ID.self) { ids in
            FileMenu(items: model.items(ids), model: model, folder: compressFolder, service: service)
        } primaryAction: { ids in
            guard !model.isSelecting, ids.count == 1, let item = model.items(ids).first else { return }
            model.selection = []
            model.open(item)
        }
        .fileActions(model: model, folder: compressFolder)
    }

    private func rows(_ rows: [FolderRow]) -> some View {
        ForEach(rows) { row in
            FileRow(
                item: row.item,
                detail: row.detail,
                depth: row.depth,
                disclosure: showsDisclosure && row.item.isDirectory
                    ? (model.expanded.contains(row.id), {
                        // Animated so the children slide in and out under the folder, as in Files.
                        withAnimation(.snappy(duration: 0.3)) {
                            model.toggleExpanded(row.item, library: library, recent: recent, sort: settings.fileSort)
                        }
                    })
                    : nil,
                reservesDisclosureColumn: showsDisclosure,
                rename: renameAction(for: row.item)
            )
            .tag(row.id)
            .swipeActions {
                // Delete asks first, so it can't have the destructive role: that removes the row
                // at once, and removing it again after the answer crashes the list. The extra
                // action (Remove from Recent) takes effect at once, so its role matches.
                if let extra = model.extraSelectionAction, model.offersExtraAction(for: [row.item]) {
                    Button(extra.title, systemImage: extra.systemImage, role: .destructive) { extra.perform([row.item]) }
                        .tint(.gray)
                }
                Button("Delete", systemImage: "trash") { model.confirmingDelete = [row.item] }
                    .tint(.red)
            }
        }
    }

    // MARK: Actions

    private func importFiles(_ result: Result<[URL], Error>) {
        do {
            let copies = try library.importFiles(try result.get(), into: folderURL)
            for copy in copies { recent.record(library.relativePath(of: copy), .imported) }
        } catch {
            model.actions.alert = AlertContent(title: String(localized: "Can't import"), message: error.localizedDescription)
        }
    }

    private func createFolder() {
        defer { newName = "" }
        do {
            let created = try library.createFolder(named: newName, in: folderURL)
            // Otherwise it wouldn't show up in Recent, where it was made.
            if model.listsRecent { recent.record(library.relativePath(of: created), .created) }
        } catch {
            model.actions.alert = AlertContent(title: "Can't create the folder", message: error.localizedDescription)
        }
    }
}

public extension View {
    /// What a file list needs around it, for `FolderModel` to work: selecting (edit mode, the
    /// toolbar in the tab bar's place), Compress, Get Info, Rename, Move, opening files and
    /// pushing screens, and the archive operations' progress and alerts. Attach it to the
    /// `List`. `folder` is where Compress puts the archive; `nil` for the selection's own folder.
    func fileActions(model: FolderModel, folder: URL? = nil) -> some View {
        modifier(FileActions(model: model, folder: folder))
    }
}

private struct FileActions: ViewModifier {
    @Bindable var model: FolderModel
    let folder: URL?
    @Environment(FileLibrary.self) private var library
    @Environment(RecentStore.self) private var recent
    @Environment(LibraryNavigator.self) private var navigator
    @Environment(AudioPlayer.self) private var player

    func body(content: Content) -> some View {
        content
            .modifier(EditModeFromSelection(isSelecting: $model.isSelecting))
            .modifier(SelectionToolbarPlacement(model: model, folder: folder))
            // Here, on the list, not next to a screen's `fileImporter`: two file dialogs on one
            // view can block each other.
            .fileMover(
                isPresented: $model.isShowingMoveSheet,
                files: model.moving?.map(\.url) ?? []
            ) { result in
                moved(result)
            } onCancellation: {
                model.moving = nil
            }
            .sheet(item: $model.packSources) { sources in
                PackSheet(sources: sources) { model.isSelecting = false }
                    .coversTopBar()
            }
            .sheet(item: $model.infoItem) { FileInfoSheet(item: $0).coversTopBar() }
            .sheet(isPresented: Binding(get: { model.tagging != nil }, set: { if !$0 { model.tagging = nil } })) {
                TagSheet(urls: model.tagging?.map(\.url) ?? []) {
                    model.tagging = nil
                    model.isSelecting = false
                }
                .coversTopBar()
            }
            .alert("Extracted", isPresented: Binding(get: { model.actions.extracted != nil }, set: { if !$0 { model.actions.extracted = nil } })) {
                Button("Show Folder") {
                    if let folder = model.actions.extracted { navigator.showFolder(folder) }
                    model.actions.extracted = nil
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text("The files are in “\(model.actions.extracted?.lastPathComponent ?? "")”.")
            }
            // The model asks for a push; the stack's navigator does it (and keeps the history).
            .onChange(of: model.pushed) { _, route in
                guard let route else { return }
                model.pushed = nil
                navigator.push(route)
            }
            .onChange(of: model.playing) { _, queue in
                guard let queue else { return }
                model.playing = nil
                player.play(queue)
            }
            .filePreview($model.previewURL)
            .onChange(of: model.previewURL) { _, url in if url != nil { player.notePreview() } }
            // An alert, not a confirmation dialog: on iPhone that's a popover pointing at the
            // list as a whole, not at the file going away.
            .alert(
                deleteTitle,
                isPresented: Binding(get: { model.confirmingDelete != nil }, set: { if !$0 { model.confirmingDelete = nil } }),
                presenting: model.confirmingDelete
            ) { items in
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) { model.delete(items, library: library, recent: recent) }
            } message: { _ in
                Text("This can't be undone.")
            }
            .archiveActions(model.actions)
    }

    private var deleteTitle: String {
        guard let items = model.confirmingDelete else { return "" }
        return items.only.map { String(localized: "Delete “\($0.name)”?") } ?? String(localized: "Delete \(items.count) items?")
    }

    /// After the system move sheet: keep Recent pointing at the files, or drop the ones that
    /// left the app's folder.
    private func moved(_ result: Result<[URL], Error>) {
        let items = model.moving ?? []
        model.moving = nil
        switch result {
        case .success(let destinations):
            for (item, destination) in zip(items, destinations) {
                if library.isInside(destination) {
                    recent.move(item.relativePath, to: library.relativePath(of: destination))
                } else {
                    recent.remove(item.relativePath)
                }
            }
            ZeigLog.info("files", "moved \(destinations.count) item(s)")
            model.isSelecting = false
            // The move happened outside the library's own methods.
            library.noteChange()
        case .failure(let error):
            model.actions.alert = AlertContent(title: String(localized: "Can't move"), message: error.localizedDescription)
        }
    }
}

/// The selection toolbar at the bottom, in the tab bar's place (as in Files). iOS only: macOS
/// builds this package just for tests.
private struct SelectionToolbarPlacement: ViewModifier {
    let model: FolderModel
    let folder: URL?

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .toolbar {
                if model.isSelecting {
                    SelectionToolbar(model: model, folder: folder)
                }
            }
            .hidesTabBar(model.isSelecting)
        #else
        content
        #endif
    }
}

/// Puts the list in edit mode while selecting, and back. The list's two-finger drag sets edit
/// mode itself, which turns `isSelecting` on through the same binding.
private struct EditModeFromSelection: ViewModifier {
    @Binding var isSelecting: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        content.environment(\.editMode, Binding(
            get: { isSelecting ? .active : .inactive },
            set: { isSelecting = $0.isEditing }
        ))
        #else
        content
        #endif
    }
}

/// Icon (or thumbnail), name, and size or date. In file lists, folders get a chevron that
/// expands them inline, and rows under expanded folders are indented.
public struct FileRow: View {
    let item: FileItem
    var detail: String?
    var depth: Int
    /// (is expanded, toggle) for folders that can expand inline.
    var disclosure: (Bool, () -> Void)?
    /// Keep the chevron's column for every row, so file icons line up with folder icons, as in
    /// Files. Lists without chevrons (Search) leave it out.
    var reservesDisclosureColumn: Bool
    /// Set while the name is edited in place: the row shows a field instead of the name, and
    /// this gets the new name (`nil` to keep the old one) when editing ends.
    var rename: ((String?) -> Void)?
    @Environment(\.fontTheme) private var fonts

    public init(
        item: FileItem, detail: String? = nil, depth: Int = 0,
        disclosure: (Bool, () -> Void)? = nil, reservesDisclosureColumn: Bool = false,
        rename: ((String?) -> Void)? = nil
    ) {
        self.item = item
        self.detail = detail
        self.depth = depth
        self.disclosure = disclosure
        self.reservesDisclosureColumn = reservesDisclosureColumn
        self.rename = rename
    }

    public var body: some View {
        HStack(spacing: 10) {
            if let disclosure {
                let expanded = disclosure.0
                Button(action: disclosure.1) {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tint)
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .frame(width: 22, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(expanded ? "Collapse \(item.name)" : "Expand \(item.name)")
            } else if reservesDisclosureColumn {
                Color.clear.frame(width: 22)
            }
            FileThumbnail(url: item.url, isDirectory: item.isDirectory, format: item.format, modified: item.modified)
            Group {
                if let rename {
                    RenameField(name: item.name, isDirectory: item.isDirectory, finish: rename)
                        .font(fonts.font(.fileName))
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(item.name)
                                .font(fonts.font(.fileName))
                                .lineLimit(2)
                            TagDots(tags: item.tags)
                        }
                        Text(detail ?? defaultDetail)
                            .font(fonts.font(.subtitle))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            // The icon's own label is text too: keep the separator under the name.
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            Spacer(minLength: 0)
        }
        .padding(.leading, CGFloat(depth) * 24)
        .contentShape(Rectangle())
        .animation(.snappy(duration: 0.2), value: disclosure?.0)
    }

    private var defaultDetail: String {
        let date = item.modified.formatted(date: .abbreviated, time: .shortened)
        return item.isDirectory ? date : "\(item.size.formattedByteCount) · \(date)"
    }
}

/// One item in the icon view: a large thumbnail (or tile), the name in up to two lines, and
/// the size or date. While selecting, a check circle in the thumbnail's corner.
struct FileTile: View {
    let item: FileItem
    var detail: String?
    /// Selected or not while selecting; `nil` when not selecting.
    var selection: Bool?
    /// Set while the name is edited in place (see `FileRow.rename`).
    var rename: ((String?) -> Void)?
    @Environment(\.fontTheme) private var fonts

    static let thumbnailSize: CGFloat = 72

    var body: some View {
        VStack(spacing: 6) {
            FileThumbnail(url: item.url, isDirectory: item.isDirectory, format: item.format, modified: item.modified, size: Self.thumbnailSize)
                .overlay(alignment: .bottomTrailing) {
                    if let selection {
                        Image(systemName: selection ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(selection ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary), selection ? AnyShapeStyle(.tint) : AnyShapeStyle(.background))
                            .background(Circle().fill(.background).padding(2))
                            .offset(x: 6, y: 6)
                    }
                }
                .frame(height: Self.thumbnailSize + 4)
            if let rename {
                RenameField(name: item.name, isDirectory: item.isDirectory, finish: rename)
                    .font(fonts.font(.fileName, .footnote))
                    .multilineTextAlignment(.center)
            } else {
                Text(item.name)
                    .font(fonts.font(.fileName, .footnote))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            TagDots(tags: item.tags)
            Text(detail ?? shortDetail)
                .font(fonts.font(.subtitle, .caption2))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selection == true ? .isSelected : [])
    }

    /// Size for files, the date for folders, as Files shows under icons.
    private var shortDetail: String {
        item.isDirectory ? item.modified.formatted(date: .abbreviated, time: .omitted) : item.size.formattedByteCount
    }
}

/// Renaming in place, like Files: the name in a field with the keyboard up, the part before the
/// extension selected, and × to clear it. Return renames, and so does leaving the field; an
/// empty or unchanged name keeps the old one.
struct RenameField: View {
    let name: String
    let isDirectory: Bool
    let finish: (String?) -> Void
    @State private var text: String
    @State private var selection: TextSelection?
    @State private var finished = false
    @FocusState private var focused: Bool

    init(name: String, isDirectory: Bool, finish: @escaping (String?) -> Void) {
        self.name = name
        self.isDirectory = isDirectory
        self.finish = finish
        _text = State(initialValue: name)
    }

    var body: some View {
        HStack(spacing: 8) {
            TextField("Name", text: $text, selection: $selection)
                .focused($focused)
                .submitLabel(.done)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .onSubmit(done)
            if !text.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Clear name")
            }
        }
        .task {
            focused = true
            // After the field has focus, which would otherwise put the cursor at the end.
            try? await Task.sleep(for: .milliseconds(100))
            selection = TextSelection(range: text.startIndex..<text.index(text.startIndex, offsetBy: selectedLength))
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { done() }
        }
    }

    /// The name without its extension, as Files selects it; a folder's whole name.
    private var selectedLength: Int {
        guard text == name else { return text.count }
        let base = (name as NSString).deletingPathExtension
        return isDirectory || base.isEmpty ? name.count : base.count
    }

    private func done() {
        guard !finished else { return }
        finished = true
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        finish(trimmed.isEmpty || trimmed == name ? nil : trimmed)
    }
}
