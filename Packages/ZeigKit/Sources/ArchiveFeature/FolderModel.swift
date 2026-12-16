import Foundation
import Observation
import SwiftUI
import ZeigCore
import ZeigDesign
import ZeigStore

/// One row of a folder list: an item, indented by how deep it sits under expanded folders.
public struct FolderRow: Identifiable, Hashable {
    public var item: FileItem
    /// 0 for items of the folder itself, 1 for items of an expanded subfolder, …
    public var depth: Int
    /// The second line instead of size and date (Recent's "Opened 2 hours ago").
    public var detail: String?
    /// The list section it's in (Recent's day groups); `nil` lists everything in one.
    public var section: String?
    public var id: String { item.id }

    public init(item: FileItem, depth: Int, detail: String? = nil, section: String? = nil) {
        self.item = item
        self.depth = depth
        self.detail = detail
        self.section = section
    }
}

/// The state of one folder screen, shared by the list (`FolderContent`) and whatever hosts it
/// (Browse's header, a pushed folder's toolbar).
///
/// Like the Files app:
/// - **Tapping a folder pushes it** (`pushed`, which the screen hands to its navigator).
/// - **Inline expansion**: a folder's chevron shows its contents indented under it (`expanded`).
/// - **What it lists** (`source`): a folder of the library, the Recent list (grouped by day), or
///   every file of a kind (Browse's Kinds). All get the same menus, swipes and selection toolbar.
/// - **Order**: folders and kinds follow the ⋯ menu's sort; Recent stays newest first.
/// - **Selection**: `isSelecting` mirrors the list's edit mode, so the + menu, the header's
///   Select button and the list's two-finger drag all enter the same mode.
@MainActor
@Observable
public final class FolderModel {
    /// What a folder screen lists.
    public enum Source: Hashable {
        /// A folder of the library; `nil` is its top.
        case folder(URL?)
        /// The Recent entries, newest first, by day.
        case recent
        /// Every item of a kind, from anywhere in the library.
        case kind(FileKind)
        /// Every item with a tag, by its name.
        case tag(String)
    }

    public let source: Source
    public private(set) var rows: [FolderRow] = []
    /// Relative paths of folders shown expanded inline.
    public var expanded: Set<String> = []

    /// Every change animates, wherever it comes from (Select, Done, the list's two-finger drag,
    /// an action that ends selecting): the rows' circles slide in and out, and the bar's
    /// back/forward and ⋯ turn into Select All and ✓ and back.
    public var isSelecting: Bool {
        get { selecting }
        set {
            guard newValue != selecting else { return }
            withAnimation(Self.selectingAnimation) { selecting = newValue }
        }
    }
    private var selecting = false {
        didSet { if !selecting { selection = [] } }
    }
    static let selectingAnimation = Animation.topBar
    public var selection: Set<FileItem.ID> = []

    // Sheets, alerts and pushes the list presents.
    public var isImporting = false
    /// Recent's Clear Recent, from the + menu; the Recent tab asks first.
    public var isConfirmingClear = false
    /// Files waiting for Delete to be confirmed: deleting can't be undone, so every way to it
    /// (long-press menu, swipe, selection toolbar) asks first, and `delete` runs on the answer.
    public var confirmingDelete: [FileItem]?
    public var isCreatingFolder = false
    public var packSources: PackSources?
    /// The item whose name is being edited in place (its row or tile shows a field).
    public var renaming: FileItem?
    /// What the system's move sheet is moving. Separate from `isShowingMoveSheet` because
    /// SwiftUI turns the sheet's flag off before the completion handler runs, and the handler
    /// still needs these to keep Recent pointing at the files.
    public var moving: [FileItem]? {
        didSet { isShowingMoveSheet = moving != nil }
    }
    public var isShowingMoveSheet = false
    public var infoItem: FileItem?
    /// The items the tag sheet is open for.
    public var tagging: [FileItem]?
    public var previewURL: URL?
    /// Audio to play, for the list to hand to the player (like `pushed`).
    public var playing: PlayQueue?
    /// A screen to push: a folder or an archive.
    public var pushed: LibraryRoute?
    public let actions = ArchiveActions()
    /// One more action for the list's own items (Recent's Remove from Recent): in the selection
    /// toolbar's ⋯ menu, the long-press menu and the swipe actions. Not offered for items
    /// shown under an expanded folder, which aren't the list's own.
    public var extraSelectionAction: ExtraSelectionAction?

    /// See `extraSelectionAction`.
    public struct ExtraSelectionAction {
        public var title: String
        public var systemImage: String
        public var perform: @MainActor ([FileItem]) -> Void

        public init(title: String, systemImage: String, perform: @escaping @MainActor ([FileItem]) -> Void) {
            self.title = title
            self.systemImage = systemImage
            self.perform = perform
        }
    }

    public init(_ source: Source) {
        self.source = source
    }

    /// The folder shown, when it is one (`nil` for its top). Also where new folders and
    /// imported files go: the top of the library for Recent and kinds.
    public var folder: URL? {
        if case .folder(let url) = source { return url }
        return nil
    }

    public var listsRecent: Bool { source == .recent }

    public var kind: FileKind? {
        if case .kind(let kind) = source { return kind }
        return nil
    }

    /// Whether the ⋯ menu's sort applies (not to Recent, which is by day).
    public var isSortable: Bool { !listsRecent }

    // MARK: Navigation

    /// Tap: folders and archives push, audio plays (with the list's other audio after it),
    /// other files open in Quick Look.
    public func open(_ item: FileItem) {
        if item.isDirectory {
            open(folder: item.url)
        } else if item.isArchive {
            pushed = .archive(item.url)
        } else if AudioPlayer.canPlay(item.url) {
            play(from: item)
        } else {
            previewURL = item.url
        }
    }

    /// The audio files in the list, in the order it shows them.
    public var audioFiles: [URL] {
        rows.map(\.item).filter { !$0.isDirectory && AudioPlayer.canPlay($0.url) }.map(\.url)
    }

    /// Plays the list's audio from `item` on.
    public func play(from item: FileItem) {
        playing = PlayQueue(audioFiles, startingAt: item.url, isPlayable: AudioPlayer.canPlay)
    }

    public func open(folder: URL) {
        pushed = .folder(folder)
    }

    // MARK: Contents

    /// Lists the folder (or Recent, or the kind) again, with the expanded folders' contents
    /// under them, in `sort`'s order (except Recent).
    public func reload(_ library: FileLibrary, recent: RecentStore, sort: FileSort = FileSort(), now: Date = .now) {
        // Forget expansions of folders that are gone.
        expanded = expanded.filter { library.item(atRelativePath: $0) != nil }
        var rows: [FolderRow] = []
        // In Recent a file can be both an entry and inside an expanded folder that's another
        // entry; the list needs unique rows, so it shows up only the first time.
        var shown: Set<String> = []
        func add(_ item: FileItem, depth: Int, detail: String? = nil, section: String? = nil) {
            guard shown.insert(item.id).inserted else { return }
            rows.append(FolderRow(item: item, depth: depth, detail: detail, section: section))
            if item.isDirectory, expanded.contains(item.id) {
                for child in sort.sorted(library.contents(of: item.url)) { add(child, depth: depth + 1, section: section) }
            }
        }
        switch source {
        case .recent:
            for entry in recent.entries {
                guard let item = library.item(atRelativePath: entry.relativePath) else { continue }
                let when = entry.date.formatted(.relative(presentation: .named, unitsStyle: .wide))
                add(item, depth: 0, detail: entry.action.detail(when), section: RecentDay.title(for: entry.date, now: now))
            }
        case .folder(let folder):
            for item in sort.sorted(library.contents(of: folder)) { add(item, depth: 0) }
        case .kind(let kind):
            for item in sort.sorted(library.allItems().filter(kind.matches)) {
                add(item, depth: 0, detail: Self.whereDetail(item))
            }
        case .tag(let name):
            for item in sort.sorted(library.items(taggedWith: name)) {
                add(item, depth: 0, detail: Self.whereDetail(item))
            }
        }
        self.rows = rows
        selection.formIntersection(rows.map(\.id))
    }

    /// The rows by section, in order (Recent's day groups; one untitled section otherwise).
    public var sections: [(title: String?, rows: [FolderRow])] {
        var sections: [(title: String?, rows: [FolderRow])] = []
        for row in rows {
            // By title, not just runs of rows: the list needs each section once.
            if let index = sections.firstIndex(where: { $0.title == row.section }) {
                sections[index].rows.append(row)
            } else {
                sections.append((row.section, [row]))
            }
        }
        return sections
    }

    /// Whether `extraSelectionAction` applies: only to the list's own items.
    public func offersExtraAction(for items: [FileItem]) -> Bool {
        guard extraSelectionAction != nil, !items.isEmpty else { return false }
        let topLevel = Set(rows.filter { $0.depth == 0 }.map(\.id))
        return items.allSatisfy { topLevel.contains($0.id) }
    }

    /// After a rename: folders shown expanded stay expanded under their new path.
    public func folderMoved(from oldPath: String, to newPath: String) {
        expanded = Set(expanded.map { path in
            if path == oldPath { return newPath }
            if path.hasPrefix(oldPath + "/") { return newPath + "/" + path.dropFirst(oldPath.count + 1) }
            return path
        })
    }

    public func toggleExpanded(_ item: FileItem, library: FileLibrary, recent: RecentStore, sort: FileSort) {
        if expanded.contains(item.id) { expanded.remove(item.id) } else { expanded.insert(item.id) }
        reload(library, recent: recent, sort: sort)
    }

    /// A kind list's second line: where the item is, then its size ("In Photos · 2 MB").
    static func whereDetail(_ item: FileItem) -> String {
        let folder = (item.relativePath as NSString).deletingLastPathComponent
        let place = folder.isEmpty ? String(localized: "In Zeig!") : String(localized: "In \(folder)", comment: "Where a file is: In Photos")
        return item.isDirectory ? place : "\(place) · \(item.size.formattedByteCount)"
    }

    /// Ends renaming `item` in place: `name` is the new name, `nil` keeps the old one. Recent
    /// and expanded folders follow.
    public func finishRename(_ item: FileItem, to name: String?, library: FileLibrary, recent: RecentStore) {
        guard renaming?.id == item.id else { return }
        renaming = nil
        guard let name else { return }
        do {
            let renamed = try library.rename(item.url, to: name)
            let newPath = library.relativePath(of: renamed)
            recent.move(item.relativePath, to: newPath)
            if item.isDirectory { folderMoved(from: item.relativePath, to: newPath) }
        } catch {
            actions.alert = AlertContent(title: String(localized: "Can't rename"), message: error.localizedDescription)
        }
    }

    /// Deletes for good, once `confirmingDelete` has been answered.
    public func delete(_ items: [FileItem], library: FileLibrary, recent: RecentStore) {
        do {
            try library.delete(items.map(\.url))
            for item in items { recent.remove(item.relativePath) }
            ZeigLog.info("files", "deleted \(items.count) item(s)")
            isSelecting = false
        } catch {
            actions.alert = AlertContent(title: String(localized: "Can't delete"), message: error.localizedDescription)
        }
    }

    /// New Folder with Items, then asks for the folder's name. Recent follows the files.
    public func newFolder(containing items: [FileItem], library: FileLibrary, recent: RecentStore) {
        do {
            let created = try library.newFolder(containing: items.map(\.url))
            for item in items {
                recent.move(item.relativePath, to: library.relativePath(of: created.appendingPathComponent(item.name)))
            }
            isSelecting = false
            renaming = library.item(for: created)
        } catch {
            actions.alert = AlertContent(title: String(localized: "Can't create the folder"), message: error.localizedDescription)
        }
    }

    /// The folder's own items (not expanded children), for the header's summary.
    public var topLevelItems: [FileItem] { rows.filter { $0.depth == 0 }.map(\.item) }

    public func items(_ ids: Set<FileItem.ID>) -> [FileItem] {
        rows.map(\.item).filter { ids.contains($0.id) }
    }

    public var selectedItems: [FileItem] { items(selection) }

    public var allSelected: Bool { !rows.isEmpty && selection.count == rows.count }

    public func toggleSelectAll() {
        selection = allSelected ? [] : Set(rows.map(\.id))
    }

    /// The subtitle under the title: "3 items · 12 MB", or Recent's "12 files".
    public var summary: String {
        let items = topLevelItems
        if listsRecent { return items.count == 1 ? String(localized: "1 file") : String(localized: "\(items.count) files") }
        let size = items.filter { !$0.isDirectory }.reduce(UInt64(0)) { $0.addingSaturating($1.size) }
        let count = items.count == 1 ? String(localized: "1 item") : String(localized: "\(items.count) items")
        return size > 0 ? "\(count) · \(size.formattedByteCount)" : count
    }

    /// The title: the folder's name ("Zeig!" at the top of the library), "Recent", or the kind.
    public func title(libraryRoot: URL) -> String {
        switch source {
        case .folder(let url): LibraryRoute.folder(url ?? libraryRoot).title(libraryRoot: libraryRoot)
        case .recent: String(localized: "Recent")
        case .kind(let kind): kind.title
        case .tag(let name): name
        }
    }
}

/// What the create sheet compresses, and where the archive goes.
public struct PackSources: Identifiable {
    public let id = UUID()
    public var urls: [URL]
    public var folder: URL

    public init(urls: [URL], folder: URL) {
        self.urls = urls
        self.folder = folder
    }
}
