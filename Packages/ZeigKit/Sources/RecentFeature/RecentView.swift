import ArchiveFeature
import SwiftUI
import ZeigStore

/// The Recent tab: files Zeig opened, created, extracted or imported, newest first, grouped
/// by day. Everything listed lives in the app's folder, so it always reopens.
///
/// The list is `FolderView(.recent)`, the same screen as every folder's, so it has everything a
/// folder has: the top bar's back and forward and ⋯ menu, icons or list, the long-press menu,
/// swipe to delete, selecting with the toolbar. It adds Remove from Recent (in the menu, the
/// toolbar's ⋯ and the full swipe), which only takes files off the list, and Clear Recent.
public struct RecentView: View {
    let navigator: LibraryNavigator

    public init(navigator: LibraryNavigator) {
        self.navigator = navigator
    }

    public var body: some View {
        LibraryStack(navigator: navigator) {
            FolderView(.recent)
        }
    }
}
