import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public extension View {
    /// Hides the tab bar while `hidden` is true, so a bottom toolbar can take its place (the
    /// selection toolbar, like Files). The tab bar comes back when the screen goes away.
    ///
    /// Normally through SwiftUI (`toolbarVisibility(_:for: .tabBar)`). Hiding it through UIKit
    /// (`setTabBarHidden`) races SwiftUI on iOS 27: when the selection toolbar appears at the
    /// same moment, SwiftUI sometimes shows the bar again over it while UIKit still reports it
    /// hidden. On the Search tab (`hidesTabBarThroughUIKit`) the SwiftUI modifier makes the
    /// system end the search and move its field into the navigation bar for good (found in
    /// HNReader), so there it stays UIKit. No-op on macOS.
    func hidesTabBar(_ hidden: Bool) -> some View {
        #if os(iOS)
        modifier(TabBarHiding(hidden: hidden))
        #else
        self
        #endif
    }

    /// Marks a tab's stack (the Search tab's) whose screens must hide the tab bar through UIKit;
    /// see `hidesTabBar(_:)`.
    func hidesTabBarThroughUIKit() -> some View {
        environment(\.hidesTabBarThroughUIKit, true)
    }
}

extension EnvironmentValues {
    @Entry var hidesTabBarThroughUIKit = false
}

#if os(iOS)
private struct TabBarHiding: ViewModifier {
    let hidden: Bool
    @Environment(\.hidesTabBarThroughUIKit) private var throughUIKit

    func body(content: Content) -> some View {
        // Both always present, one of them inert: switching between two branches would
        // rebuild the screen.
        content
            .toolbarVisibility(hidden && !throughUIKit ? .hidden : .automatic, for: .tabBar)
            .background { TabBarHider(hidden: hidden && throughUIKit) }
    }
}
#endif

#if os(iOS)
/// Finds the enclosing `UITabBarController` (public API) and shows or hides its bar.
private struct TabBarHider: UIViewControllerRepresentable {
    var hidden: Bool

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        guard controller.hidden != hidden else { return }
        controller.hidden = hidden
        controller.apply(animated: true)
    }

    final class Controller: UIViewController {
        var hidden = false

        func apply(animated: Bool) {
            // Only the screen on top owns the bar: a screen pushed over this one keeps its own.
            guard let tabs = tabBarController, isOnTop, tabs.isTabBarHidden != hidden else { return }
            tabs.setTabBarHidden(hidden, animated: animated)
        }

        private var isOnTop: Bool {
            guard let navigation = navigationController else { return true }
            var current: UIViewController? = self
            while let controller = current {
                if controller === navigation.topViewController { return true }
                current = controller.parent
            }
            return false
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            apply(animated: animated)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if hidden, let tabs = tabBarController, tabs.isTabBarHidden {
                tabs.setTabBarHidden(false, animated: animated)
            }
        }
    }
}
#endif
