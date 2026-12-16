import SwiftUI
import ZeigCore
import ZeigStore

/// A screen any tab can push.
public enum LibraryRoute: Hashable {
    /// A folder of the library (its top is "Zeig!").
    case folder(URL)
    /// Every file of one kind, from anywhere in the library (Browse's Kinds).
    case kind(FileKind)
    /// Every file with a tag (Browse's Tags), by the tag's name.
    case tag(String)
    /// An archive's contents.
    case archive(URL)
    /// A folder inside an archive (`path` within it).
    case archiveFolder(URL, path: String)

    /// The archive this screen shows, for the archive screens.
    var archiveURL: URL? {
        switch self {
        case .archive(let url), .archiveFolder(let url, _): url
        case .folder, .kind, .tag: nil
        }
    }

    /// The name in the back and forward buttons' lists.
    public func title(libraryRoot: URL) -> String {
        switch self {
        case .folder(let url):
            url.standardizedFileURL.path == libraryRoot.standardizedFileURL.path ? "Zeig!" : url.lastPathComponent
        case .kind(let kind): kind.title
        case .tag(let name): name
        case .archive(let url): url.lastPathComponent
        case .archiveFolder(_, let path): path.split(separator: "/").last.map(String.init) ?? path
        }
    }

    /// The screens from the top of the library to `item`: its folders, then the item itself
    /// (for "Open in Zeig", which shows a file where it lives).
    @MainActor
    public static func path(to item: FileItem, in library: FileLibrary) -> [LibraryRoute] {
        var folders: [URL] = []
        var folder = item.url.deletingLastPathComponent()
        while library.isInside(folder), folder.standardizedFileURL.path != library.root.standardizedFileURL.path {
            folders.insert(folder, at: 0)
            folder = folder.deletingLastPathComponent()
        }
        let opened = LibraryOpen.route(for: item).map { [$0] } ?? []
        return [.folder(library.root)] + folders.map { .folder($0) } + opened
    }
}

/// One stack's navigation: its path and back/forward history (`NavigationHistory`), shared by
/// the stack, the top bar's back and forward buttons, and anything that pushes. The app keeps
/// one per tab, above the views, so the place in each survives the layout changing (the iPhone
/// Duo folding, an iPad window resizing).
@MainActor
@Observable
public final class LibraryNavigator {
    public private(set) var history: NavigationHistory<LibraryRoute>
    /// The title of the stack's own root screen ("Browse", "Recent", "Search"), for the back
    /// button's list.
    public let rootTitle: String
    /// Screens at the start of the path shown as the stack's root rather than pushed: 1 for
    /// Browse beside the sidebar, where the sidebar picks the first screen. Back stops there.
    public var pinnedDepth = 0
    /// Opened archives, shared by an archive's screen and its folders' screens, so a folder
    /// doesn't open the archive (and ask for its password) again.
    @ObservationIgnored private var archives: [URL: ArchiveModel] = [:]

    public init(rootTitle: String, path: [LibraryRoute] = []) {
        self.rootTitle = rootTitle
        history = NavigationHistory(path: path)
    }

    public var path: [LibraryRoute] {
        get { history.path }
        set {
            history.setPath(newValue)
            forgetClosedArchives()
        }
    }

    /// What the `NavigationStack` pushes: the path after the pinned screens.
    public var stackPath: [LibraryRoute] {
        get { Array(path.dropFirst(pinnedDepth)) }
        set { path = Array(path.prefix(pinnedDepth)) + newValue }
    }

    /// The screen shown as the stack's root, when `pinnedDepth` is 1.
    public var pinnedRoot: LibraryRoute? { pinnedDepth > 0 ? path.first : nil }

    public var canGoBack: Bool { history.canGoBack(minimumDepth: pinnedDepth) }
    public var canGoForward: Bool { history.canGoForward }

    public func push(_ route: LibraryRoute) { path.append(route) }

    public func back() {
        history.back(minimumDepth: pinnedDepth)
        forgetClosedArchives()
    }

    public func goForward() { history.goForward() }

    /// The back button's long-press list: the screens below this one, nearest first, with the
    /// depth to go back to.
    public func backList(libraryRoot: URL) -> [(depth: Int, title: String)] {
        guard path.count > pinnedDepth else { return [] }
        return stride(from: path.count - 1, through: pinnedDepth, by: -1).map { depth in
            (depth, depth == 0 ? rootTitle : path[depth - 1].title(libraryRoot: libraryRoot))
        }
    }

    /// The forward button's long-press list, nearest first, with how many steps each is.
    public func forwardList(libraryRoot: URL) -> [(steps: Int, title: String)] {
        history.forward.reversed().enumerated().map { ($0.offset + 1, $0.element.title(libraryRoot: libraryRoot)) }
    }

    public func back(toDepth depth: Int) {
        history.back(toDepth: max(depth, pinnedDepth))
        forgetClosedArchives()
    }

    public func goForward(count: Int) { history.goForward(count: count) }

    /// Shows `routes` from the start (a sidebar choice, "Open in Zeig").
    public func show(_ routes: [LibraryRoute]) {
        path = routes
    }

    /// Shows `folder` with the folder it's in under it, so back is its "..": pushes the folder
    /// when the screen on top is already its parent, else the parent and then the folder. With
    /// `archive`, the archive's screens make way first (Open Extracted replaces the archive).
    public func showFolder(_ folder: URL, replacingArchive archive: URL? = nil) {
        var routes = path
        if let archive, let first = routes.firstIndex(where: { $0.archiveURL == archive }), first >= pinnedDepth {
            routes.removeSubrange(first...)
        }
        let parent = folder.deletingLastPathComponent()
        if routes.last != .folder(parent) { routes.append(.folder(parent)) }
        routes.append(.folder(folder))
        path = routes
    }

    func archiveModel(for url: URL) -> ArchiveModel {
        if let model = archives[url] { return model }
        let model = ArchiveModel(url: url)
        archives[url] = model
        return model
    }

    /// Drops archives no screen in the path or the forward list shows any more.
    private func forgetClosedArchives() {
        let open = Set((history.path + history.forward).compactMap(\.archiveURL))
        archives = archives.filter { open.contains($0.key) }
    }
}

/// A tab's navigation stack: `root` (Browse's page, Recent, Search) or, beside the sidebar,
/// the screen the sidebar picked, then the pushed screens. Puts the navigator in the
/// environment for everything inside.
public struct LibraryStack<Root: View>: View {
    @Bindable var navigator: LibraryNavigator
    let root: Root
    @Environment(\.libraryLayout) private var layout

    public init(navigator: LibraryNavigator, @ViewBuilder root: () -> Root) {
        self.navigator = navigator
        self.root = root()
    }

    public var body: some View {
        NavigationStack(path: $navigator.stackPath) {
            Group {
                if let pinned = navigator.pinnedRoot {
                    // A new identity per screen: otherwise SwiftUI keeps the old screen's state
                    // (its folder) when the sidebar picks another.
                    LibraryDestination(pinned).id(pinned)
                } else {
                    root
                }
            }
            // Pushed screens get the navigator and layout directly: beside a sidebar, the detail
            // column's pushes don't see the environment set around this stack (found on the
            // iPhone Duo, where it crashed).
            .navigationDestination(for: LibraryRoute.self) {
                LibraryDestination($0)
                    .environment(navigator)
                    .environment(\.libraryLayout, layout)
            }
            .keepsSwipeBack()
        }
        .environment(navigator)
    }
}

/// The screen for a `LibraryRoute`.
public struct LibraryDestination: View {
    let route: LibraryRoute
    @Environment(LibraryNavigator.self) private var navigator

    public init(_ route: LibraryRoute) {
        self.route = route
    }

    public var body: some View {
        switch route {
        case .folder(let url):
            FolderView(.folder(url))
        case .kind(let kind):
            FolderView(.kind(kind))
        case .tag(let name):
            FolderView(.tag(name))
        case .archive(let url):
            ArchiveView(model: navigator.archiveModel(for: url))
        case .archiveFolder(let url, let path):
            ArchiveFolderScreen(model: navigator.archiveModel(for: url), path: path)
        }
    }
}

/// What tapping an item does: folders and archives push, other files open in Quick Look.
public enum LibraryOpen {
    public static func route(for item: FileItem) -> LibraryRoute? {
        if item.isDirectory { return .folder(item.url) }
        if item.isArchive { return .archive(item.url) }
        return nil
    }
}
