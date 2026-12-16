import QuickLook
import SwiftUI
import ZeigDesign

public extension View {
    /// Shows `url` in Quick Look, in a sheet with the file's name, × and Share. Every file
    /// preview goes through this, never `quickLookPreview` (a full-screen cover). Audio the
    /// player takes doesn't come here: it opens the player's sheet instead.
    ///
    /// On macOS, where the package builds for tests, it's the system's `quickLookPreview`.
    func filePreview(_ url: Binding<URL?>) -> some View {
        modifier(FilePreviewSheet(url: url))
    }
}

private struct FilePreviewSheet: ViewModifier {
    @Binding var url: URL?

    func body(content: Content) -> some View {
        #if os(iOS)
        content.sheet(item: Binding(
            get: { url.map(PreviewedFile.init) },
            set: { url = $0?.url }
        )) { file in
            FilePreviewView(url: file.url)
                .coversTopBar()
        }
        #else
        content.quickLookPreview($url)
        #endif
    }
}

/// `sheet(item:)` needs an identity; the URL is it.
private struct PreviewedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

#if os(iOS)
/// The sheet's content: Quick Look's view of the file under a bar of our own (Quick Look's own
/// buttons belong to its navigation controller, which a sheet doesn't have).
private struct FilePreviewView: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            QuickLookView(url: url)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(url.lastPathComponent)
                .inlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") { dismiss() }
                            .accessibilityLabel("Close")
                    }
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: url) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityLabel("Share")
                    }
                }
        }
        .presentationDetents([.large])
    }
}

/// `QLPreviewController` showing one file.
private struct QuickLookView: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: QLPreviewController, context: Context) {
        guard context.coordinator.url != url else { return }
        context.coordinator.url = url
        controller.reloadData()
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        var url: URL

        init(url: URL) {
            self.url = url
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}
#endif
