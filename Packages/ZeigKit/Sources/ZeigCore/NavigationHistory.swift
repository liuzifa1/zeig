/// A navigation stack's path plus the screens you can go forward to again, like a browser's
/// history: the top bar's back and forward buttons.
///
/// The stack owns the path and changes it on its own too (the swipe back, a `NavigationLink`),
/// so changes come in through `setPath` and the history works out what happened from the
/// before and after:
/// - **Shorter, same start** (back, swipe, pop): the removed screens become the forward list.
/// - **Longer, same start** (a push): a screen that is the next forward one uses it up (going
///   forward); anything else starts a new branch, and the forward list is gone, as in Safari.
/// - **Anything else** (a jump elsewhere, a replaced screen): the forward list is gone.
public struct NavigationHistory<Route: Hashable>: Equatable {
    public private(set) var path: [Route]
    /// Screens to go forward to; the last one is next.
    public private(set) var forward: [Route] = []

    public init(path: [Route] = []) {
        self.path = path
    }

    /// The path the stack now shows.
    public mutating func setPath(_ newPath: [Route]) {
        let old = path
        path = newPath
        if newPath.count < old.count, Array(old.prefix(newPath.count)) == newPath {
            forward.append(contentsOf: old[newPath.count...].reversed())
        } else if newPath.count > old.count, Array(newPath.prefix(old.count)) == old {
            for route in newPath[old.count...] {
                if forward.last == route {
                    forward.removeLast()
                } else {
                    forward.removeAll()
                    break
                }
            }
        } else if newPath != old {
            forward.removeAll()
        }
    }

    public mutating func push(_ route: Route) {
        setPath(path + [route])
    }

    /// Back one screen, unless only `minimumDepth` screens are left.
    public mutating func back(minimumDepth: Int = 0) {
        guard path.count > minimumDepth else { return }
        setPath(Array(path.dropLast()))
    }

    /// Back to `depth` screens in one step (the back button's long-press list).
    public mutating func back(toDepth depth: Int) {
        guard depth >= 0, depth < path.count else { return }
        setPath(Array(path.prefix(depth)))
    }

    public mutating func goForward() {
        guard let next = forward.last else { return }
        push(next)
    }

    /// Forward `count` screens in one step (the forward button's long-press list).
    public mutating func goForward(count: Int) {
        let steps = min(count, forward.count)
        guard steps > 0 else { return }
        setPath(path + forward.suffix(steps).reversed())
    }

    /// Swaps the top screen for `routes` (an archive for the folder it was extracted to). Not a
    /// push: going back skips the replaced screen, and the forward list is gone.
    public mutating func replaceLast(with routes: [Route]) {
        setPath(Array(path.dropLast()) + routes)
    }

    public func canGoBack(minimumDepth: Int = 0) -> Bool { path.count > minimumDepth }
    public var canGoForward: Bool { !forward.isEmpty }
}
