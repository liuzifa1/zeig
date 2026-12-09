import Foundation
import Observation
import Synchronization
import SwiftUI
import ZeigCore

/// Progress and cancellation for a screen's long operations, two kinds:
///
/// - `run`: a short one the screen waits for (opening, testing), shown by `OperationOverlay`
///   over the screen.
/// - `runJob`: compressing or extracting, which goes on while you do other things. It's an
///   `OperationJob` in `OperationCenter` (the top bar's progress ring, the progress sheet, the
///   Live Activity), with no overlay; the screen can still show it (Extract All's ring).
///
/// Several can run at once (two extractions started from one folder). Backends report
/// progress on their own thread, often thousands of times a second: the reporter keeps the
/// latest numbers in a lock (`OperationCounters`) and the views read them a few times a second,
/// so the main actor isn't flooded.
@MainActor
@Observable
public final class OperationModel {
    private struct Run {
        let id = UUID()
        let title: String
        let isJob: Bool
        let counters: OperationCounters
    }

    private var runs: [Run] = []

    /// The overlay's title: the newest run that isn't a background job.
    public var title: String? { runs.last { !$0.isJob }?.title }
    public var isRunning: Bool { !runs.isEmpty }

    public init() {}

    /// Runs `work` with a progress reporter, showing the overlay until it finishes.
    public func run<T, E: Error>(_ title: String, _ work: (ArchiveProgress) async throws(E) -> T) async throws(E) -> T {
        let run = Run(title: title, isJob: false, counters: OperationCounters())
        runs.append(run)
        defer { runs.removeAll { $0.id == run.id } }
        return try await work(run.counters.progress)
    }

    /// Runs `work` as a background job in `OperationCenter`. `result` names what it made (the
    /// archive, the extracted folder), for the sheet's Show button.
    public func runJob<T>(
        _ kind: OperationKind, name: String, result: (T) -> URL?,
        _ work: (ArchiveProgress) async throws(ArchiveError) -> T
    ) async throws(ArchiveError) -> T {
        let run = Run(title: kind.doing(name), isJob: true, counters: OperationCounters())
        runs.append(run)
        defer { runs.removeAll { $0.id == run.id } }
        let job = OperationCenter.shared.start(kind, name: name, counters: run.counters)
        do {
            let value = try await work(run.counters.progress)
            OperationCenter.shared.end(job, .done, result: result(value))
            return value
        } catch {
            if case .cancelled = error {
                OperationCenter.shared.end(job, .cancelled)
            } else {
                OperationCenter.shared.end(job, .failed, message: error.message)
            }
            throw error
        }
    }

    /// Stops everything this model runs.
    public func cancel() { runs.forEach { $0.counters.cancel() } }

    /// The newest run's progress, 0…1, or `nil` while the total is unknown.
    public var fraction: Double? { runs.last?.counters.fraction }

    public var isCancelling: Bool { runs.last?.counters.isCancelled ?? false }
}

/// Thread-safe progress numbers, shared by the backend's thread and the views (and, for a
/// job, `OperationJob`).
final class OperationCounters: Sendable {
    struct State {
        var completed: UInt64 = 0
        var total: UInt64 = 0
        var cancelled = false
    }

    private let state = Mutex(State())

    /// The reporter to hand the backend: it records the numbers and answers "go on?".
    var progress: ArchiveProgress {
        ArchiveProgress { [self] completed, total in
            state.withLock {
                $0.completed = completed
                $0.total = total
                return !$0.cancelled
            }
        }
    }

    var current: State { state.withLock { $0 } }
    func cancel() { state.withLock { $0.cancelled = true } }
    var isCancelled: Bool { current.cancelled }
    var fraction: Double? {
        let now = current
        return now.total > 0 ? min(1, Double(now.completed) / Double(now.total)) : nil
    }
}

/// A card over the screen while an operation runs: title, progress bar, Cancel.
public struct OperationOverlay: View {
    private let model: OperationModel

    public init(_ model: OperationModel) {
        self.model = model
    }

    public var body: some View {
        if let title = model.title {
            ZStack {
                Color.black.opacity(0.15).ignoresSafeArea()
                VStack(spacing: 14) {
                    Text(title).font(.headline)
                    // Polls the lock-protected numbers; see OperationModel.
                    TimelineView(.periodic(from: .now, by: 0.15)) { _ in
                        if let fraction = model.fraction {
                            ProgressView(value: fraction)
                        } else {
                            ProgressView()
                        }
                    }
                    Button(model.isCancelling ? "Cancelling…" : "Cancel", role: .cancel) { model.cancel() }
                        .disabled(model.isCancelling)
                }
                .padding(20)
                .frame(maxWidth: 320)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(32)
            }
            .transition(.opacity)
        }
    }
}
