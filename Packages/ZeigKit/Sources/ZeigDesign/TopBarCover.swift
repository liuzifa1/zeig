import Observation
import SwiftUI

/// Whether a sheet covers the top bar, so its optional buttons (`TopBarButtons`: the progress
/// ring, Now Playing, the console) come and go only where they can be seen. A button that
/// changed behind a sheet changed with no animation anyone saw: the player closed from its own
/// sheet, developer mode switched in Settings, a job started as the create sheet slid away.
///
/// Every sheet's content says so with `.coversTopBar()`. It counts from when the content
/// appears to when it has disappeared, which is after the sheet's way out, not when it starts:
/// a sheet's `isPresented` goes false at the start, while the sheet still covers the bar.
@MainActor
@Observable
public final class TopBarCover {
    public static let shared = TopBarCover()

    public private(set) var count = 0
    public var isCovered: Bool { count > 0 }

    private init() {}

    fileprivate func add() { count += 1 }
    fileprivate func remove() { count = max(0, count - 1) }
}

public extension Animation {
    /// Every change of the top bar's buttons: the optional ones coming and going, Select turning
    /// into ✓ and back. One animation, so they all move alike. Attach it where the bar is built
    /// (`.animation(.topBar, value:)` after `.toolbar`), not around the state change: a change
    /// made as a sheet goes away carries no animation of its own.
    static let topBar = Animation.bouncy(duration: 0.45, extraBounce: 0.15)
}

public extension View {
    /// Marks a sheet's content as covering the top bar (see `TopBarCover`). Put it on the
    /// content as a whole, outside any `NavigationStack`, so pushing inside the sheet doesn't
    /// count as leaving.
    func coversTopBar() -> some View {
        modifier(CoversTopBar())
    }
}

private struct CoversTopBar: ViewModifier {
    @State private var counted = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !counted else { return }
                counted = true
                TopBarCover.shared.add()
            }
            .onDisappear {
                guard counted else { return }
                counted = false
                TopBarCover.shared.remove()
            }
    }
}
