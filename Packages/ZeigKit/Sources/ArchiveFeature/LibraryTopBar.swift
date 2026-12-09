import SwiftUI
import ZeigCore
import ZeigDesign
import ZeigStore

/// Where a stack is shown, which moves some of the top bar's controls.
public enum LibraryLayout: Sendable {
    /// A tab of the tab bar (iPhone, a narrow window): everything is in each screen's bar.
    case tabs
    /// The detail beside the sidebar (an open iPhone Duo, a wide iPad window): the app-wide
    /// items (Settings, the console) are in the sidebar's ⋯ menu instead.
    case split
}

public extension EnvironmentValues {
    @Entry var libraryLayout: LibraryLayout = .tabs
    /// Set when the window is wide but the sidebar is hidden (the tab bar shows instead): the
    /// top bar then offers a button that brings the sidebar back.
    @Entry var showSidebar: ShowSidebarAction? = nil
    /// Which of the top bar's optional buttons show (see `TopBarButtons`).
    @Entry var topBarButtons = TopBarButtons()
}

/// Brings the sidebar back (see `EnvironmentValues.showSidebar`).
public struct ShowSidebarAction {
    let action: @MainActor () -> Void

    public init(_ action: @escaping @MainActor () -> Void) {
        self.action = action
    }

    @MainActor public func callAsFunction() { action() }
}

public extension View {
    /// The top bar every screen of a library stack shares, like Files on iOS 27:
    /// - back and forward in one capsule at the leading side (long-press for the list), on
    ///   every screen, the stack's root too;
    /// - a large title that becomes inline as the content scrolls up, over the soft scroll-edge
    ///   blur, with `subtitle` under it (iOS 26+);
    /// - at the trailing side, each in a capsule of its own: the progress ring while something
    ///   is being compressed or extracted (it opens the progress sheet), Now Playing while the
    ///   audio player has something loaded (it reopens the minimized player), then the console
    ///   in developer mode (`topBarButtons`; the bar animates them with `Animation.topBar`);
    /// - one ⋯ menu at the trailing side: `menu` (what this screen offers), then Settings
    ///   unless it's in the sidebar.
    ///
    /// While `selecting`, Select All takes back/forward's place and ✓ the ⋯'s (and the
    /// optional buttons go), animated by whoever changes it (`FolderModel.isSelecting`).
    /// `showsMenu: false` leaves the ⋯ out (Search beside the sidebar: nothing to offer).
    func libraryTopBar<Menu: View>(
        title: String,
        subtitle: String? = nil,
        selecting: TopBarSelection? = nil,
        showsMenu: Bool = true,
        @ViewBuilder menu: () -> Menu
    ) -> some View {
        modifier(LibraryTopBar(title: title, subtitle: subtitle, selecting: selecting, showsMenu: showsMenu, menu: menu()))
    }
}

/// The top bar while selecting or editing: Select All (or Deselect All) at the leading side
/// when `toggleAll` is set, ✓ Done at the trailing side.
public struct TopBarSelection {
    public var allSelected: Bool
    public var toggleAll: (@MainActor () -> Void)?
    public var done: @MainActor () -> Void

    public init(allSelected: Bool = false, toggleAll: (@MainActor () -> Void)?, done: @escaping @MainActor () -> Void) {
        self.allSelected = allSelected
        self.toggleAll = toggleAll
        self.done = done
    }
}

private struct LibraryTopBar<Menu: View>: ViewModifier {
    let title: String
    let subtitle: String?
    let selecting: TopBarSelection?
    let showsMenu: Bool
    let menu: Menu
    @Environment(\.libraryLayout) private var layout
    @Environment(\.showSidebar) private var showSidebar
    @Environment(\.showConsole) private var showConsole
    @Environment(\.topBarButtons) private var buttons

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.large)
            .modifier(Subtitle(text: subtitle))
            .navigationBarBackButtonHidden(true)
            .softTopScrollEdge()
            .toolbar {
                if let selecting {
                    // The same ids as back/forward's neighbor and the ⋯, so the bar turns one
                    // into the other rather than dropping one and adding the other.
                    if let toggleAll = selecting.toggleAll {
                        ToolbarItem(id: "leading", placement: .topBarLeading) {
                            Button(selecting.allSelected ? "Deselect All" : "Select All", action: toggleAll)
                        }
                    }
                    ToolbarItem(id: "more", placement: .confirmationAction) {
                        Button("Done", systemImage: "checkmark", action: selecting.done)
                            .accessibilityLabel("Done")
                    }
                } else {
                    if let showSidebar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Show Sidebar", systemImage: "sidebar.left") { showSidebar() }
                        }
                    }
                    ToolbarItemGroup(placement: .topBarLeading) {
                        HistoryButtons()
                    }
                    // The ids keep the bar from matching items by position: without them, Now
                    // Playing coming in took over the console's slot and the console came back as
                    // if new. A new button grows out of the button to its right: Now Playing out
                    // of the console when it's there, out of the ⋯ when it isn't.
                    if buttons.operations {
                        ToolbarItem(id: "operations", placement: .primaryAction) {
                            OperationsButton()
                                .transition(.scale.combined(with: .opacity))
                        }
                        StandaloneSpacer()
                    }
                    if buttons.nowPlaying {
                        ToolbarItem(id: "nowPlaying", placement: .primaryAction) {
                            NowPlayingButton()
                                .transition(.scale.combined(with: .opacity))
                        }
                        StandaloneSpacer()
                    }
                    if buttons.console {
                        ToolbarItem(id: "console", placement: .primaryAction) {
                            Button("Console", systemImage: "terminal") { showConsole() }
                                .accessibilityLabel("Console")
                                .transition(.scale.combined(with: .opacity))
                        }
                        StandaloneSpacer()
                    }
                    if showsMenu {
                        ToolbarItem(id: "more", placement: .primaryAction) {
                            SwiftUI.Menu {
                                menu
                                if layout == .tabs { AppMenuItems() }
                            } label: {
                                Label("More", systemImage: "ellipsis")
                            }
                        }
                    }
                }
            }
            // The bar animates its own buttons, however they changed (a job ending, a sheet
            // going away): `RootView` just sets them.
            .animation(.topBar, value: buttons)
        #else
        content.navigationTitle(title)
        #endif
    }
}

#if os(iOS)
/// Splits the trailing buttons so the one before it gets a glass capsule of its own rather than
/// sharing the ⋯ menu's (iOS 26+; earlier bars have no shared capsules).
private struct StandaloneSpacer: ToolbarContent {
    var body: some ToolbarContent {
        if #available(iOS 26, *) {
            ToolbarSpacer(.fixed, placement: .primaryAction)
        }
    }
}
#endif

/// `navigationSubtitle` exists from iOS 26; earlier, screens show no subtitle.
private struct Subtitle: ViewModifier {
    let text: String?

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26, *), let text {
            content.navigationSubtitle(text)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// Back and forward. A tap goes one step; a long press lists the screens to jump to, like
/// Safari and Files.
struct HistoryButtons: View {
    @Environment(LibraryNavigator.self) private var navigator
    @Environment(FileLibrary.self) private var library

    var body: some View {
        Menu {
            ForEach(navigator.backList(libraryRoot: library.root), id: \.depth) { entry in
                Button(entry.title) { navigator.back(toDepth: entry.depth) }
            }
        } label: {
            Label("Back", systemImage: "chevron.backward")
        } primaryAction: {
            navigator.back()
        }
        .disabled(!navigator.canGoBack)

        Menu {
            ForEach(navigator.forwardList(libraryRoot: library.root), id: \.steps) { entry in
                Button(entry.title) { navigator.goForward(count: entry.steps) }
            }
        } label: {
            Label("Forward", systemImage: "chevron.forward")
        } primaryAction: {
            navigator.goForward()
        }
        .disabled(!navigator.canGoForward)
    }
}

/// The app-wide item at the end of every ⋯ menu (or in the sidebar's): Settings. The console
/// has its own button in the top bar (developer mode).
public struct AppMenuItems: View {
    @Environment(\.showSettings) private var showSettings

    public init() {}

    public var body: some View {
        Section {
            Button("Settings", systemImage: "gearshape") { showSettings() }
        }
    }
}
