import Foundation
import Observation
import SwiftUI
import ZeigBackends
import ZeigCore
import ZeigDesign
import ZeigStore

/// An alert's text, with the backend's own message tucked under "Details". Already translated
/// (`String(localized:)` at the call site): file names go in as they are.
public struct AlertContent: Identifiable {
    public let id = UUID()
    public var title: String
    public var message: String
    public var detail: String?

    public init(title: String, message: String, detail: String? = nil) {
        self.title = title
        self.message = message
        self.detail = detail
    }

    init(_ title: String, _ error: ArchiveError) {
        self.init(title: title, message: error.message, detail: error.detail)
    }
}

/// The archive operations a screen offers (open, extract, test), with what they need around
/// them: progress (an overlay for opening and testing; extracting is a background job in
/// `OperationCenter`), asking for a password and retrying, error alerts, and recording Recent.
/// Each screen owns one and attaches `.archiveActions(_:)` to show its UI.
@MainActor
@Observable
public final class ArchiveActions {
    public let operation = OperationModel()
    public var alert: AlertContent?
    public var passwordPrompt: PasswordPrompt?
    /// Set after a successful extraction, for the "Extracted" confirmation.
    public var extracted: URL?

    /// A pending password question; the alert answers through `answer(_:)`.
    public struct PasswordPrompt: Identifiable {
        public let id = UUID()
        public var archiveName: String
        public var wasWrong: Bool
        fileprivate var continuation: CheckedContinuation<String?, Never>

        public func answer(_ password: String?) { continuation.resume(returning: password) }
    }

    public init() {}

    /// Runs `body` without a password, then asks for one and retries for as long as the
    /// archive says it needs one (or the password was wrong). `nil` if the user cancels.
    public func withPassword<T>(
        for url: URL, initial: String? = nil,
        _ body: (String?) async throws(ArchiveError) -> T
    ) async throws(ArchiveError) -> (value: T, password: String?)? {
        var password = initial
        while true {
            do {
                return (try await body(password), password)
            } catch .passwordRequired {
                password = await askPassword(for: url, wasWrong: false)
            } catch .wrongPassword {
                password = await askPassword(for: url, wasWrong: true)
            }
            if password == nil { return nil }
        }
    }

    private func askPassword(for url: URL, wasWrong: Bool) async -> String? {
        await withCheckedContinuation { continuation in
            // One prompt at a time: answer an older one with "cancel" rather than drop it,
            // which would leave its operation waiting forever.
            passwordPrompt?.answer(nil)
            passwordPrompt = PasswordPrompt(archiveName: url.lastPathComponent, wasWrong: wasWrong, continuation: continuation)
        }
    }

    /// Opens (lists) an archive, asking for a password if needed.
    public func open(_ url: URL, service: ArchiveService) async -> (ArchiveListing, String?)? {
        do {
            return try await withPassword(for: url) { (password) throws(ArchiveError) in
                try await service.open(url, password: password)
            }
        } catch {
            alert = AlertContent(String(localized: "Can't open \(url.lastPathComponent)"), error)
            return nil
        }
    }

    /// Extracts everything (or `entries`) into a new folder next to the archive.
    public func extract(
        _ url: URL, listing: ArchiveListing? = nil, entries: [ArchiveEntry]? = nil, password: String? = nil,
        service: ArchiveService, library: FileLibrary, recent: RecentStore
    ) async {
        if case .extracted(let folder) = await extractOne(
            url, listing: listing, entries: entries, password: password, service: service, library: library, recent: recent
        ) {
            extracted = folder
        }
    }

    /// Extracts several archives, each into a new folder next to it, one after another (each a
    /// job of its own in the progress sheet): they share this object's password prompt.
    /// Cancel stops the rest; skipping one archive's password skips only that archive.
    public func extract(_ urls: [URL], service: ArchiveService, library: FileLibrary, recent: RecentStore) async {
        guard urls.count > 1 else {
            if let url = urls.first { await extract(url, service: service, library: library, recent: recent) }
            return
        }
        var folders: [URL] = []
        loop: for url in urls {
            switch await extractOne(url, service: service, library: library, recent: recent) {
            case .extracted(let folder): folders.append(folder)
            case .skipped: continue
            case .cancelled: break loop
            }
        }
        // An error alert from one of them stays up; it says more than the summary.
        guard alert == nil else { return }
        if folders.count == 1 {
            extracted = folders[0]
        } else if folders.count > 1 {
            alert = AlertContent(title: String(localized: "Extracted \(folders.count) archives"), message: String(localized: "Each one is in a new folder next to it."))
        }
    }

    private enum ExtractOutcome { case extracted(URL), skipped, cancelled }

    private func extractOne(
        _ url: URL, listing: ArchiveListing? = nil, entries: [ArchiveEntry]? = nil, password: String? = nil,
        service: ArchiveService, library: FileLibrary, recent: RecentStore
    ) async -> ExtractOutcome {
        do {
            let result = try await withPassword(for: url, initial: password) { (password) throws(ArchiveError) -> URL in
                let opened: ArchiveListing
                if let listing {
                    opened = listing
                } else {
                    opened = try await service.open(url, password: password)
                }
                // A background job: the top bar's ring and the progress sheet show it, not an
                // overlay, so the app stays usable.
                return try await operation.runJob(.extracting, name: url.lastPathComponent, result: { $0 }) { (progress) throws(ArchiveError) in
                    try await service.extractToNewFolder(opened, entries: entries, password: password, progress: progress)
                }
            }
            guard let folder = result?.value else { return .skipped }
            library.noteChange()
            recent.record(library.relativePath(of: folder), .extracted)
            return .extracted(folder)
        } catch .cancelled {
            library.noteChange()
            return .cancelled
        } catch {
            alert = AlertContent(String(localized: "Can't extract \(url.lastPathComponent)"), error)
            return .skipped
        }
    }

    /// Decompresses everything and reports whether it's intact.
    public func test(_ listing: ArchiveListing, password: String?, service: ArchiveService) async {
        do {
            try await operation.run(String(localized: "Testing…")) { (progress) throws(ArchiveError) in
                try await service.test(listing, password: password, progress: progress)
            }
            alert = AlertContent(title: String(localized: "No errors found"), message: String(localized: "Every file in \(listing.url.lastPathComponent) decompressed and matched its checksum."))
        } catch .cancelled {
        } catch {
            alert = AlertContent(String(localized: "\(listing.url.lastPathComponent) has errors"), error)
        }
    }
}

public extension View {
    /// The progress overlay, password prompt and alerts for `actions`. `showsProgress: false`
    /// leaves out the overlay, for a control that shows the progress itself (Extract All).
    func archiveActions(_ actions: ArchiveActions, showsProgress: Bool = true) -> some View {
        modifier(ArchiveActionsUI(actions: actions, showsProgress: showsProgress))
    }
}

private struct ArchiveActionsUI: ViewModifier {
    @Bindable var actions: ArchiveActions
    let showsProgress: Bool
    @State private var password = ""

    func body(content: Content) -> some View {
        content
            .overlay {
                if showsProgress { OperationOverlay(actions.operation) }
            }
            .animation(.default, value: actions.operation.isRunning)
            .alert(
                actions.passwordPrompt?.wasWrong == true ? "Wrong password" : "Password needed",
                isPresented: Binding(get: { actions.passwordPrompt != nil }, set: { if !$0 { finishPrompt(nil) } })
            ) {
                SecureField("Password", text: $password)
                Button("Cancel", role: .cancel) { finishPrompt(nil) }
                Button("OK") { finishPrompt(password) }
            } message: {
                if let prompt = actions.passwordPrompt {
                    Text(prompt.wasWrong ? "Try again for “\(prompt.archiveName)”." : "“\(prompt.archiveName)” is protected with a password.")
                }
            }
            .alert(
                actions.alert?.title ?? "",
                isPresented: Binding(get: { actions.alert != nil }, set: { if !$0 { actions.alert = nil } }),
                presenting: actions.alert
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { alert in
                // The backend's own words go last, for bug reports.
                Text(alert.detail.map { alert.message + "\n\n" + $0 } ?? alert.message)
            }
    }

    private func finishPrompt(_ answer: String?) {
        guard let prompt = actions.passwordPrompt else { return }
        actions.passwordPrompt = nil
        password = ""
        prompt.answer(answer)
    }
}
