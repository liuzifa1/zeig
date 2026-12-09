import ArchiveFeature
import SwiftUI
import ZeigCore
import ZeigDesign
import ZeigStore

/// The Search tab's field state, owned by the app (kept across tab switches).
///
/// Where the field is attached matters on iOS 26+ (learned in HNReader):
/// - On the Search tab's `NavigationStack` (outside it), as `SearchView` does: the field lives
///   only in the tab bar.
/// - Inside the stack: the page also gets its own navigation-bar field.
/// - On the `TabView`: every tab's navigation bar gets a hidden search drawer that breaks the
///   other tabs' list bounce under their headers.
/// On iOS 18 the field goes in the page's navigation bar as usual.
@MainActor
@Observable
public final class SearchSession {
    public var query = ""
    public var isPresented = false

    public init() {}

    /// `true` where the field belongs in the tab bar (iOS 26+).
    public static var fieldBelongsToTabView: Bool {
        #if os(iOS)
        if #available(iOS 26, *) { return true }
        #endif
        return false
    }
}

/// What the switch under the title filters by.
enum SearchScope: String, CaseIterable, Identifiable {
    case all, archives
    var id: String { rawValue }
}

/// The Search tab: file names anywhere in the app's folder, with a Photos-style switch between
/// all files and archives only, each with its count.
///
/// In the tab layout it lives in the tab bar's search slot (`Tab(role: .search)`) with the
/// field in the tab bar (iOS 26+); beside the sidebar, the field is in its own bar. It has the
/// shared top bar (back and forward, a large title that collapses, the ⋯ menu), and the switch
/// is pinned under it (`pinnedTopBar`), with results scrolling under both behind the soft edge.
public struct SearchView: View {
    @Bindable var session: SearchSession
    let navigator: LibraryNavigator
    /// The field goes in the tab bar (tab layout, 26+) rather than in the page's bar.
    let fieldInTabBar: Bool

    public init(session: SearchSession, navigator: LibraryNavigator, fieldInTabBar: Bool) {
        self.session = session
        self.navigator = navigator
        self.fieldInTabBar = fieldInTabBar
    }

    public var body: some View {
        LibraryStack(navigator: navigator) {
            SearchResults(session: session)
                .modifier(InlineSearchField(session: session, enabled: !fieldInTabBar))
        }
        .modifier(TabBarSearchField(session: session, enabled: fieldInTabBar))
        // SwiftUI's way of hiding the tab bar (while selecting) would end the search here.
        .hidesTabBarThroughUIKit()
    }
}

/// The Search stack's root: the switch and the results.
private struct SearchResults: View {
    @Bindable var session: SearchSession
    @Environment(FileLibrary.self) private var library
    @Environment(LibraryNavigator.self) private var navigator
    @Environment(\.libraryLayout) private var layout
    @State private var scope = SearchScope.all
    @State private var everything: [FileItem] = []
    @Environment(AudioPlayer.self) private var player
    @State private var previewURL: URL?
    @State private var selection: Set<String> = []

    private var query: String { session.query.trimmingCharacters(in: .whitespaces) }

    private var scopes: [SearchScope] { SearchScope.allCases }

    private func matches(_ scope: SearchScope) -> [FileItem] {
        guard !query.isEmpty else { return [] }
        return everything
            .filter { item in
                switch scope {
                case .all: true
                case .archives: item.isArchive
                }
            }
            .filter { $0.name.localizedStandardContains(query) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func title(_ scope: SearchScope) -> String {
        switch scope {
        case .all: String(localized: "All Files")
        case .archives: String(localized: "Archives")
        }
    }

    var body: some View {
        Group {
            let results = matches(scope)
            List(results, selection: $selection) { item in
                FileRow(item: item, detail: detail(item)).tag(item.id)
                    .pinnedListRowMargin(besideSidebar: layout == .split)
            }
            .listStyle(.plain)
            .contextMenu(forSelectionType: String.self) { ids in
                if let item = results.first(where: { ids.contains($0.id) }) {
                    Button("Open", systemImage: "arrow.up.forward") { open(item) }
                    ShareLink(item: item.url)
                }
            } primaryAction: { ids in
                selection = []
                if let item = results.first(where: { ids.contains($0.id) }) { open(item) }
            }
            .overlay {
                if query.isEmpty {
                    ContentUnavailableView("Search Your Files", systemImage: "magnifyingglass", description: Text("Find files and archives by name."))
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .pinnedTopBar {
                ScopeSwitcher(selection: $scope, options: scopes) { option in
                    query.isEmpty ? title(option) : "\(title(option)) (\(matches(option).count))"
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 10)
            }
            // The ⋯ (with Settings) stays, so switching to this tab doesn't take it away. Beside
            // the sidebar Settings is in the sidebar's menu, and there'd be nothing in it.
            .libraryTopBar(title: String(localized: "Search"), showsMenu: layout == .tabs) {
                EmptyView()
            }
            .filePreview($previewURL)
            .onChange(of: previewURL) { _, url in if url != nil { player.notePreview() } }
            .task(id: library.changeCount) { everything = library.allItems() }
        }
    }

    private func detail(_ item: FileItem) -> String {
        let folder = (item.relativePath as NSString).deletingLastPathComponent
        if item.isDirectory { return folder.isEmpty ? String(localized: "Folder") : String(localized: "In \(folder)", comment: "Where a file is: In Photos") }
        return folder.isEmpty ? item.size.formattedByteCount : String(localized: "In \(folder) · \(item.size.formattedByteCount)")
    }

    /// Folders and archives push; audio plays, with the other audio results after it; other
    /// files open in Quick Look.
    private func open(_ item: FileItem) {
        if let route = LibraryOpen.route(for: item) {
            navigator.push(route)
        } else if AudioPlayer.canPlay(item.url),
                  let queue = PlayQueue(matches(scope).filter { !$0.isDirectory }.map(\.url), startingAt: item.url, isPlayable: AudioPlayer.canPlay) {
            player.play(queue)
        } else {
            previewURL = item.url
        }
    }
}

/// iOS 26+, tab layout: the field attached outside the navigation stack, so it lives in the
/// tab bar.
private struct TabBarSearchField: ViewModifier {
    @Bindable var session: SearchSession
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled, SearchSession.fieldBelongsToTabView {
            content
                .searchable(text: $session.query, isPresented: $session.isPresented, prompt: "File names")
                .searchPresentationToolbarBehavior(.avoidHidingContent)
        } else {
            content
        }
    }
}

/// iOS 18, or beside the sidebar: the field in this page's navigation bar.
private struct InlineSearchField: ViewModifier {
    @Bindable var session: SearchSession
    let enabled: Bool

    func body(content: Content) -> some View {
        if !enabled, SearchSession.fieldBelongsToTabView {
            content
        } else {
            content
                .searchable(text: $session.query, isPresented: $session.isPresented, prompt: "File names")
        }
    }
}
