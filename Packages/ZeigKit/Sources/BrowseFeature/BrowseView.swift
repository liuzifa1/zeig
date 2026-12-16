import ArchiveFeature
import SwiftUI
import ZeigCore
import ZeigDesign
import ZeigStore
#if canImport(UIKit)
import UIKit
#endif

/// The Browse tab (tab bar layout): a stack whose root is the Browse page, Locations, Kinds and
/// Tags like the Files app's Browse. The app opens it already in the Zeig! folder (the
/// navigator starts there), so the Browse page is one step back.
public struct BrowseView: View {
    let navigator: LibraryNavigator

    public init(navigator: LibraryNavigator) {
        self.navigator = navigator
    }

    public var body: some View {
        LibraryStack(navigator: navigator) {
            BrowseHome()
        }
    }
}

/// The ids of the rows the Browse page and the sidebar share, for hiding them
/// (`AppSettings.hiddenSidebarRows`). Kinds use `FileKind.id`.
enum SidebarRow {
    static let recent = "recent"
    static let search = "search"
    static let zeig = "location.zeig"
    static func tag(_ name: String) -> String { "tag." + name }
}

/// The Browse page: Locations (the Zeig! folder), Kinds (archives, each archive format that
/// has files, folders, other files) and Tags, as sections that fold. Each row pushes its screen.
/// ⋯ → Edit lists every row with a check to show or hide it, and lets tags be reordered and
/// deleted; long-press a tag to rename or delete it.
struct BrowseHome: View {
    @Environment(FileLibrary.self) private var library
    @Environment(TagStore.self) private var tagStore
    @Environment(AppSettings.self) private var settings
    @State private var kinds = FileKind.groups(in: [])
    @State private var isEditing = false
    @SceneStorage("browse.locationsOpen") private var locationsOpen = true
    @SceneStorage("browse.kindsOpen") private var kindsOpen = true
    @SceneStorage("browse.tagsOpen") private var tagsOpen = true

    var body: some View {
        Group {
            if isEditing {
                SidebarEditList(includesTabs: false, kinds: kinds)
            } else {
                list
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        #endif
        .libraryTopBar(
            title: String(localized: "Browse"),
            // Only ✓ while editing; it takes the ⋯'s place, animated like selecting.
            selecting: isEditing ? TopBarSelection(toggleAll: nil) { setEditing(false) } : nil
        ) {
            Button("Edit", systemImage: "pencil") { setEditing(true) }
        }
        .task(id: library.changeCount) { kinds = FileKind.groups(in: library.allItems()) }
    }

    private var list: some View {
        List {
            if shows(SidebarRow.zeig) {
                Section(isExpanded: $locationsOpen) {
                    NavigationLink(value: LibraryRoute.folder(library.root)) { LocationLabel() }
                } header: {
                    CollapsibleHeader(title: String(localized: "Locations"), isExpanded: $locationsOpen)
                }
            }
            let visibleKinds = kinds.filter { shows($0.kind.id) }
            if !visibleKinds.isEmpty {
                Section(isExpanded: $kindsOpen) {
                    ForEach(visibleKinds, id: \.kind) { group in
                        NavigationLink(value: LibraryRoute.kind(group.kind)) {
                            KindLabel(kind: group.kind, count: group.count)
                        }
                    }
                } header: {
                    CollapsibleHeader(title: String(localized: "Kinds"), isExpanded: $kindsOpen)
                }
            }
            let visibleTags = tagStore.tags.filter { shows(SidebarRow.tag($0.name)) }
            if !visibleTags.isEmpty {
                Section(isExpanded: $tagsOpen) {
                    ForEach(visibleTags) { tag in
                        NavigationLink(value: LibraryRoute.tag(tag.name)) { TagLabel(tag: tag) }
                            .modifier(TagRowMenu(tag: tag))
                    }
                } header: {
                    CollapsibleHeader(title: String(localized: "Tags"), isExpanded: $tagsOpen)
                }
            }
        }
    }

    private func shows(_ row: String) -> Bool { !settings.hiddenSidebarRows.contains(row) }

    /// Editing on or off, animated like selecting a file list (the bar's ✓ and the list swap
    /// together).
    private func setEditing(_ on: Bool) {
        withAnimation(.topBar) { isEditing = on }
    }
}

/// A section title that folds its section, with the chevron at the trailing side (Files' Browse).
private struct CollapsibleHeader: View {
    let title: String
    @Binding var isExpanded: Bool

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.3)) { isExpanded.toggle() }
        } label: {
            HStack {
                Text(title)
                    .font(.title3.weight(.bold))
                    // Color.primary, not .primary: in a header, .primary resolves against the
                    // header's gray.
                    .foregroundStyle(Color.primary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isExpanded ? 0 : -90))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .textCase(nil)
        .accessibilityLabel(title)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint(isExpanded ? "Hides this section" : "Shows this section")
    }
}

/// The app's folder, as Files calls it: On My iPhone › Zeig!.
struct LocationLabel: View {
    var body: some View {
        Label {
            Text("Zeig!")
        } icon: {
            Image(systemName: "iphone").foregroundStyle(.tint)
        }
    }
}

/// A tag with its color dot.
struct TagLabel: View {
    let tag: FileTag

    var body: some View {
        Label {
            Text(tag.name)
        } icon: {
            TagDot(tag.color, size: 14)
        }
    }
}

/// A kind's symbol in the accent color, as Files draws its locations.
struct KindIcon: View {
    let kind: FileKind

    var body: some View {
        Image(systemName: symbol).foregroundStyle(.tint)
    }

    private var symbol: String {
        switch kind {
        case .archives: "doc.zipper"
        case .format(let format): FileSymbol.name(isDirectory: false, format: format, fileName: "")
        case .folders: "folder"
        case .otherFiles: "doc"
        }
    }
}

/// A kind with its icon and how many there are.
struct KindLabel: View {
    let kind: FileKind
    let count: Int

    var body: some View {
        LabeledContent {
            Text(count, format: .number)
                .monospacedDigit()
        } label: {
            Label { Text(kind.title) } icon: { KindIcon(kind: kind) }
        }
    }
}

/// Rename Tag… and Delete Tag on a tag row's long press. Deleting asks first: it takes the tag
/// off every file that has it.
struct TagRowMenu: ViewModifier {
    let tag: FileTag
    @Environment(TagStore.self) private var tagStore
    @Environment(FileLibrary.self) private var library
    @State private var isRenaming = false
    @State private var isConfirmingDelete = false
    @State private var newName = ""
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .contextMenu {
                Button("Rename Tag…", systemImage: "pencil") {
                    newName = tag.name
                    isRenaming = true
                }
                Button("Delete Tag", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            }
            .alert("Rename Tag", isPresented: $isRenaming) {
                TextField("Name", text: $newName)
                Button("Cancel", role: .cancel) {}
                Button("Rename") { run { try tagStore.rename(tag.name, to: newName, in: library) } }
            }
            .confirmationDialog("Delete “\(tag.name)”?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete Tag", role: .destructive) { run { try tagStore.delete(tag.name, in: library) } }
            } message: {
                Text("It's taken off every file that has it. The files stay.")
            }
            .alert("Can't change the tag", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }

    private func run(_ change: () throws -> Void) {
        do { try change() } catch { errorMessage = error.localizedDescription }
    }
}

/// Edit Sidebar (the sidebar) and Edit (the Browse page), like Files: every row, hidden ones
/// too, with a check to show or hide it; tags can be dragged into order and deleted (after a
/// confirmation, since it takes them off files).
struct SidebarEditList: View {
    /// The sidebar also lists Recent and Search; the Browse page doesn't (they're tabs there).
    let includesTabs: Bool
    let kinds: [(kind: FileKind, count: Int)]
    @Environment(FileLibrary.self) private var library
    @Environment(TagStore.self) private var tagStore
    @Environment(AppSettings.self) private var settings
    @State private var deleting: FileTag?
    @State private var errorMessage: String?

    var body: some View {
        List {
            if includesTabs {
                Section {
                    row(SidebarRow.recent) { Label("Recent", systemImage: "clock") }
                    row(SidebarRow.search) { Label("Search", systemImage: "magnifyingglass") }
                }
            }
            Section("Locations") {
                row(SidebarRow.zeig) { LocationLabel() }
            }
            Section("Kinds") {
                ForEach(kinds, id: \.kind) { group in
                    row(group.kind.id) { Label { Text(group.kind.title) } icon: { KindIcon(kind: group.kind) } }
                }
            }
            Section("Tags") {
                ForEach(tagStore.tags) { tag in
                    row(SidebarRow.tag(tag.name)) { TagLabel(tag: tag) }
                }
                .onMove { tagStore.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { offsets in deleting = offsets.first.map { tagStore.tags[$0] } }
            }
        }
        .modifier(AlwaysEditing())
        .confirmationDialog("Delete “\(deleting?.name ?? "")”?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Delete Tag", role: .destructive) {
                guard let tag = deleting else { return }
                do { try tagStore.delete(tag.name, in: library) } catch { errorMessage = error.localizedDescription }
            }
        } message: {
            Text("It's taken off every file that has it. The files stay.")
        }
        .alert("Can't delete the tag", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    /// A row with the show/hide check at its end.
    private func row(_ id: String, @ViewBuilder label: () -> some View) -> some View {
        let shown = !settings.hiddenSidebarRows.contains(id)
        return HStack {
            label()
            Spacer()
            Button {
                if shown { settings.hiddenSidebarRows.insert(id) } else { settings.hiddenSidebarRows.remove(id) }
            } label: {
                Image(systemName: shown ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(shown ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(shown ? "Shown" : "Hidden")
            .accessibilityHint(shown ? "Hides this row" : "Shows this row")
        }
    }
}

/// The edit list is always in edit mode (reorder handles, delete for tags). iOS only.
private struct AlwaysEditing: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        content.environment(\.editMode, .constant(.active))
        #else
        content
        #endif
    }
}

/// What the sidebar can show in the detail column.
public enum SidebarItem: Hashable {
    case recent
    case search
    /// A Browse screen: the Zeig! folder, a kind or a tag.
    case browse(LibraryRoute)
}

/// The sidebar beside the detail column (an open iPhone Duo, a wide iPad window), in place of
/// the tab bar, like Files: Recent and Search at the top, then Locations, Kinds and Tags, on
/// Files' tinted sidebar background with icons in the accent color. Its ⋯ menu has Edit Sidebar
/// and Settings (the console has its own button on each screen's top bar); the system adds the button that hides it.
public struct LibrarySidebar: View {
    @Binding var selection: SidebarItem?
    @Environment(FileLibrary.self) private var library
    @Environment(TagStore.self) private var tagStore
    @Environment(AppSettings.self) private var settings
    @State private var kinds = FileKind.groups(in: [])
    @State private var isEditing = false
    @SceneStorage("sidebar.locationsOpen") private var locationsOpen = true
    @SceneStorage("sidebar.kindsOpen") private var kindsOpen = true
    @SceneStorage("sidebar.tagsOpen") private var tagsOpen = true

    public init(selection: Binding<SidebarItem?>) {
        _selection = selection
    }

    public var body: some View {
        Group {
            if isEditing {
                SidebarEditList(includesTabs: true, kinds: kinds)
            } else {
                list
            }
        }
        #if os(iOS)
        .listStyle(.sidebar)
        #endif
        .scrollContentBackground(.hidden)
        .background(SidebarBackground().ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if isEditing {
                    Button("Done", systemImage: "checkmark") {
                        withAnimation(.topBar) { isEditing = false }
                    }
                    .accessibilityLabel("Done")
                } else {
                    Menu {
                        Section {
                            Button("Edit Sidebar", systemImage: "pencil") {
                                withAnimation(.topBar) { isEditing = true }
                            }
                        }
                        AppMenuItems()
                    } label: {
                        Label("More", systemImage: "ellipsis")
                    }
                }
            }
        }
        .task(id: library.changeCount) { kinds = FileKind.groups(in: library.allItems()) }
    }

    private var list: some View {
        List(selection: $selection) {
            if shows(SidebarRow.recent) {
                Label("Recent", systemImage: "clock").tag(SidebarItem.recent)
            }
            if shows(SidebarRow.search) {
                Label("Search", systemImage: "magnifyingglass").tag(SidebarItem.search)
            }
            if shows(SidebarRow.zeig) {
                Section("Locations", isExpanded: $locationsOpen) {
                    LocationLabel().tag(SidebarItem.browse(.folder(library.root)))
                }
            }
            let visibleKinds = kinds.filter { shows($0.kind.id) }
            if !visibleKinds.isEmpty {
                Section("Kinds", isExpanded: $kindsOpen) {
                    ForEach(visibleKinds, id: \.kind) { group in
                        KindLabel(kind: group.kind, count: group.count).tag(SidebarItem.browse(.kind(group.kind)))
                    }
                }
            }
            let visibleTags = tagStore.tags.filter { shows(SidebarRow.tag($0.name)) }
            if !visibleTags.isEmpty {
                Section("Tags", isExpanded: $tagsOpen) {
                    ForEach(visibleTags) { tag in
                        TagLabel(tag: tag)
                            .tag(SidebarItem.browse(.tag(tag.name)))
                            .modifier(TagRowMenu(tag: tag))
                    }
                }
            }
        }
    }

    private func shows(_ row: String) -> Bool { !settings.hiddenSidebarRows.contains(row) }
}

/// Files' sidebar color: a cool light gray in light mode, the grouped background in dark mode.
private struct SidebarBackground: View {
    #if os(iOS)
    /// `@Sendable`, so the provider isn't main-actor isolated: SwiftUI resolves colors on its
    /// render thread, and an isolated closure there crashed the app (Swift 6's runtime check).
    private static let color = UIColor { @Sendable traits in
        traits.userInterfaceStyle == .dark
            ? .secondarySystemBackground
            : UIColor(red: 0.918, green: 0.933, blue: 0.953, alpha: 1)
    }
    #endif

    var body: some View {
        #if os(iOS)
        Color(uiColor: Self.color)
        #else
        Color.secondary.opacity(0.08)
        #endif
    }
}
