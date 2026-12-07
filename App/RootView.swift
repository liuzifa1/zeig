import ArchiveFeature
import BrowseFeature
import RecentFeature
import SearchFeature
import SettingsFeature
import SwiftUI
import ZeigCore
import ZeigDesign
import ZeigStore

/// The app's two layouts, the Settings, Console, welcome and player sheets, and files other
/// apps send. A minimized player is reopened from the top bar's Now Playing button.
///
/// - **Narrow** (iPhone, a folded iPhone Duo, a narrow iPad window): a tab bar with Browse,
///   Recent, and Search in the tab bar's own search slot (`Tab(role: .search)`;
///   `.tabViewSearchActivation(.searchTabSelection)` keeps it a separate glass button on 26+).
/// - **Wide** (an open iPhone Duo, a wide iPad window): like Files, a sidebar (Recent, Search,
///   Locations, Kinds, Tags) and the chosen screen beside it. Hiding the sidebar brings the tab
///   bar back (in the Duo's side column), with a button in the top bar to show the sidebar again.
///
/// Swapping the layouts rebuilds the views, so everything that says where you are lives here,
/// above both: one `LibraryNavigator` per tab (path and back/forward history), the chosen tab
/// or sidebar item, and the search. Folding or unfolding a Duo keeps your place.
///
/// The app opens in the Zeig! folder; Browse's own page (Locations, Kinds) is one step back.
/// The search field is attached by `SearchView`, never on the `TabView` (see `SearchSession`).
/// "Open in Zeig" from another app moves or copies the file into the app's folder and shows it
/// on Browse, inside its folders.
struct RootView: View {
    enum AppTab: Hashable {
        case browse, recent, search
    }

    @State private var selection = AppTab.browse
    @State private var search = SearchSession()
    @State private var browse = LibraryNavigator(rootTitle: "Browse")
    @State private var recents = LibraryNavigator(rootTitle: "Recent")
    @State private var searching = LibraryNavigator(rootTitle: "Search")
    @State private var hasOpenedFolder = false
    /// The sidebar was hidden (wide windows): the tab bar shows instead.
    @State private var sidebarHidden = false
    @State private var showsSettings = false
    @State private var showsConsole = false
    @State private var openError: String?
    /// The top bar's console and Now Playing buttons (see `TopBarButtons`).
    @State private var topBarButtons = TopBarButtons()
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(FileLibrary.self) private var library
    @Environment(RecentStore.self) private var recent
    @Environment(AppSettings.self) private var settings
    @Environment(AudioPlayer.self) private var player

    private var isWide: Bool { sizeClass == .regular }
    private var showsSidebar: Bool { isWide && !sidebarHidden }

    var body: some View {
        Group {
            if showsSidebar { sidebarLayout } else { tabLayout }
        }
        .environment(\.showSidebar, isWide && sidebarHidden ? ShowSidebarAction {
            withAnimation(.snappy) { sidebarHidden = false }
        } : nil)
        .environment(\.showSettings, ShowSettingsAction { showsSettings = true })
        .environment(\.showConsole, ShowConsoleAction { showsConsole = true })
        .environment(\.topBarButtons, topBarButtons)
        .onChange(of: wantedButtons, initial: true) { old, new in
            updateTopBarButtons(animated: old != new)
        }
        .onAppear {
            // A fresh install gets the sample files, so there's something to try at once.
            // People who already used the app (they've seen the welcome) don't.
            if !settings.hasAddedSamples {
                settings.hasAddedSamples = true
                if !settings.hasSeenWelcome, let samples = FileLibrary.bundledSamples {
                    do {
                        try library.addSamples(from: samples)
                    } catch {
                        ZeigLog.error("library", "couldn't add the sample files: \(error)")
                    }
                }
            }
            // Start in the Zeig! folder, with Browse's page one step back.
            if !hasOpenedFolder {
                hasOpenedFolder = true
                browse.show([.folder(library.root)])
            }
            // The picture-in-picture window's "back to app" button opens the full console.
            ConsolePictureInPicture.shared.onRestore = {
                showsSettings = false
                showsConsole = true
            }
        }
        .onChange(of: showsSidebar, initial: true) { _, sidebar in
            // Beside the sidebar, Browse's first screen is the sidebar's choice, so there must
            // be one, and back stops there.
            browse.pinnedDepth = sidebar ? 1 : 0
            if sidebar, browse.path.isEmpty { browse.show([.folder(library.root)]) }
        }
        .task(id: settings.developerMode) {
            // Ready ahead of the tap: a controller made at the moment of the press often can't
            // start yet.
            if settings.developerMode { ConsolePictureInPicture.shared.prepare() }
        }
        .onChange(of: settings.capturesNativeOutput, initial: true) { _, capture in
            if capture && settings.developerMode {
                NativeOutputCapture.start()
            } else if NativeOutputCapture.isRunning {
                NativeOutputCapture.stop()
            }
        }
        .sheet(isPresented: $showsSettings, onDismiss: { updateTopBarButtons() }) {
            SettingsView()
        }
        .sheet(isPresented: $showsConsole) {
            ConsoleView()
        }
        .sheet(
            isPresented: Binding(get: { player.isShowingPlayer }, set: { player.isShowingPlayer = $0 }),
            onDismiss: { updateTopBarButtons() }
        ) {
            AudioPlayerView()
        }
        // A sheet like Filz!'s setup: it can't be swiped away, so Get Started is the way out.
        .sheet(isPresented: Binding(
            get: { !settings.hasSeenWelcome },
            set: { if !$0 { settings.hasSeenWelcome = true } }
        )) {
            WelcomeView { settings.hasSeenWelcome = true }
        }
        .onOpenURL(perform: open)
        .alert("Can't open the file", isPresented: Binding(get: { openError != nil }, set: { if !$0 { openError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(openError ?? "")
        }
    }

    // MARK: Top bar buttons

    private var wantedButtons: TopBarButtons {
        TopBarButtons(console: settings.developerMode, nowPlaying: player.isActive)
    }

    /// Brings the top bar's buttons up to date, adding none while Settings or the player covers
    /// the bar: the sheets' `onDismiss` calls this again once they're gone, so the button comes in
    /// where it can be seen.
    private func updateTopBarButtons(animated: Bool = true) {
        let next = topBarButtons.next(wanted: wantedButtons, isCovered: showsSettings || player.isShowingPlayer)
        guard next != topBarButtons else { return }
        if animated {
            withAnimation(.bouncy(duration: 0.45, extraBounce: 0.15)) { topBarButtons = next }
        } else {
            topBarButtons = next
        }
    }

    // MARK: Layouts

    private var tabLayout: some View {
        TabView(selection: $selection) {
            Tab("Browse", systemImage: "folder", value: AppTab.browse) {
                BrowseView(navigator: browse)
            }
            Tab("Recent", systemImage: "clock", value: AppTab.recent) {
                RecentView(navigator: recents)
            }
            Tab(value: AppTab.search, role: .search) {
                SearchView(session: search, navigator: searching, fieldInTabBar: true)
            }
        }
        .modifier(SearchTabActivation())
        .environment(\.libraryLayout, .tabs)
    }

    private var sidebarLayout: some View {
        // The system's hide-sidebar button sets the visibility to detail only: that swaps in the
        // tab layout (Files does the same), rather than a detail column with nothing beside it.
        NavigationSplitView(columnVisibility: Binding(
            get: { .all },
            set: { if $0 == .detailOnly { withAnimation(.snappy) { sidebarHidden = true } } }
        )) {
            LibrarySidebar(selection: sidebarSelection)
        } detail: {
            Group {
                switch selection {
                case .browse:
                    LibraryStack(navigator: browse) { EmptyView() }
                case .recent:
                    RecentView(navigator: recents)
                case .search:
                    SearchView(session: search, navigator: searching, fieldInTabBar: false)
                }
            }
        }
        .environment(\.libraryLayout, .split)
    }

    /// The sidebar's choice, which is the tab, or for Browse its first screen.
    private var sidebarSelection: Binding<SidebarItem?> {
        Binding {
            switch selection {
            case .recent: .recent
            case .search: .search
            case .browse: browse.path.first.map { .browse($0) }
            }
        } set: { item in
            switch item {
            case .recent: selection = .recent
            case .search: selection = .search
            case .browse(let route):
                selection = .browse
                if browse.path.first != route { browse.show([route]) }
            case nil: break
            }
        }
    }

    // MARK: Open in Zeig

    private func open(_ url: URL) {
        guard url.isFileURL else { return }
        do {
            let adopted = try library.adoptOpenedFile(url)
            recent.record(library.relativePath(of: adopted), .imported)
            guard let item = library.item(for: adopted) else { return }
            showsSettings = false
            selection = .browse
            browse.show(LibraryRoute.path(to: item, in: library))
        } catch {
            openError = error.localizedDescription
        }
    }
}

/// On iOS 26+, keeps the search tab a separate glass button and focuses the field when it's
/// selected.
private struct SearchTabActivation: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.tabViewSearchActivation(.searchTabSelection)
        } else {
            content
        }
    }
}
