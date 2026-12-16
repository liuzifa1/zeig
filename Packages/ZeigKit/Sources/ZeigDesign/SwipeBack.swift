import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public extension View {
    /// Keeps the edge swipe back on a navigation stack whose screens hide the system back
    /// button for their own back and forward buttons. Hiding the button turns the swipe off;
    /// this gives the edge gesture a delegate that allows it whenever there is a screen to go
    /// back to. The swipe from anywhere in the content (26+) is left to the system: its own
    /// delegate keeps it from taking lists' swipe actions. Attach it to the stack's root
    /// screen. No-op on macOS.
    func keepsSwipeBack() -> some View {
        #if os(iOS)
        background { SwipeBackEnabler() }
        #else
        self
        #endif
    }
}

#if os(iOS)
/// Finds the enclosing `UINavigationController` (public API) and sets the edge pop gesture's
/// delegate.
private struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            attach()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            // The navigation controller can be found only once the stack is on screen.
            attach()
        }

        private func attach() {
            guard let navigation = navigationController else { return }
            navigation.interactivePopGestureRecognizer?.delegate = self
            navigation.interactivePopGestureRecognizer?.isEnabled = true
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}
#endif
