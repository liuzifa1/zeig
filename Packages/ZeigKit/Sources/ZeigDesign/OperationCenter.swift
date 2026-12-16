import Foundation
import Observation
import ZeigCore
#if os(iOS)
import UIKit
#endif
#if os(iOS) && canImport(ActivityKit)
import ActivityKit
import ZeigActivity
#endif

/// One compress or extract job in `OperationCenter`: what it is, how far it's got, how it ended.
/// The numbers are copied from the backend's counters a few times a second, so views can
/// observe them like any other property.
@MainActor
@Observable
public final class OperationJob: Identifiable {
    public let id = UUID()
    public let kind: OperationKind
    /// The archive's file name.
    public let name: String
    public let started = Date()
    public fileprivate(set) var ended: Date?
    public fileprivate(set) var state = OperationSnapshot.State.running
    public fileprivate(set) var completed: UInt64 = 0
    public fileprivate(set) var total: UInt64 = 0
    public fileprivate(set) var bytesPerSecond: Double?
    public fileprivate(set) var secondsLeft: Double?
    /// What it made (the archive, the extracted folder), once it's done.
    public fileprivate(set) var result: URL?
    /// Why it failed.
    public fileprivate(set) var message: String?
    public private(set) var isCancelling = false

    fileprivate let counters: OperationCounters
    @ObservationIgnored private var estimate = TransferEstimate()

    fileprivate init(kind: OperationKind, name: String, counters: OperationCounters) {
        self.kind = kind
        self.name = name
        self.counters = counters
    }

    /// 0…1, or `nil` while the total isn't known. Done is full.
    public var fraction: Double? {
        if state == .done { return 1 }
        return total > 0 ? min(1, Double(completed) / Double(total)) : nil
    }

    public func cancel() {
        guard state == .running else { return }
        counters.cancel()
        isCancelling = true
    }

    fileprivate func refresh(at time: TimeInterval) {
        let now = counters.current
        if now.completed != completed { completed = now.completed }
        if now.total != total { total = now.total }
        estimate.add(completed: now.completed, at: time)
        bytesPerSecond = estimate.bytesPerSecond
        secondsLeft = estimate.secondsLeft(completed: now.completed, total: now.total)
    }

    var snapshot: OperationSnapshot {
        OperationSnapshot(kind: kind, name: name, state: state, completed: completed, total: total, secondsLeft: secondsLeft)
    }
}

/// An alert about a job whose screen has gone (the create sheet closes as soon as you tap ✓).
public struct OperationAlert: Identifiable, Sendable {
    public let id = UUID()
    public var title: String
    public var message: String

    public init(title: String, message: String) {
        self.title = title
        self.message = message
    }
}

/// Every compress and extract job, running or just finished, for the top bar's progress ring
/// (`OperationsButton`), the progress sheet (`OperationsSheet`) and the Live Activity in the
/// Dynamic Island and on the Lock Screen. Jobs start through `OperationModel.runJob`.
///
/// While a job runs, the center reads its numbers four times a second and the activity at most
/// once a second, and asks iOS for time to finish if the app goes to the background. Done and
/// stopped jobs leave the list a few seconds after the last one ends; failed ones stay until
/// the sheet has shown them.
@MainActor
@Observable
public final class OperationCenter {
    public static let shared = OperationCenter()

    /// Oldest first.
    public private(set) var jobs: [OperationJob] = []
    /// The progress sheet (RootView presents it; the ring and the activity open it).
    public var isShowingSheet = false {
        didSet {
            if oldValue && !isShowingSheet && !hasRunningJobs { removeEnded(includingFailed: true) }
        }
    }
    /// An alert for RootView to show.
    public var alert: OperationAlert?

    /// How long done and stopped jobs stay after the last one ends.
    static let linger: Duration = .seconds(6)
    /// How long the Live Activity's numbers count as current. The app updates it every second
    /// while it runs, at least every `heartbeat`; once iOS suspends the app in the background
    /// (its half minute is up) they stop, and the activity says the job is paused.
    static let freshFor: TimeInterval = 30
    static let heartbeat: TimeInterval = 10

    @ObservationIgnored private var polling: Task<Void, Never>?
    @ObservationIgnored private var cleanup: Task<Void, Never>?
    #if os(iOS)
    @ObservationIgnored private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    #endif
    #if os(iOS) && canImport(ActivityKit)
    @ObservationIgnored private var activity: Activity<ArchiveActivityAttributes>?
    @ObservationIgnored private var lastPushed: (state: OperationActivityState, time: TimeInterval)?
    #endif

    private init() {
        #if os(iOS) && canImport(ActivityKit)
        // The Live Activity's stop button (an App Intent iOS runs in the app) ends up here.
        ArchiveActivityActions.stop = { OperationCenter.shared.stopAll() }
        #endif
    }

    public var hasRunningJobs: Bool { jobs.contains { $0.state == .running } }

    /// All the jobs as one, as the ring and the activity show them; `nil` when there are none.
    public var summary: OperationActivityState? { OperationActivityState(jobs.map(\.snapshot)) }

    /// Stops every running job (the Live Activity's stop button). With none running, the
    /// activity is one left from a launch that iOS ended mid-job: the button takes it away.
    public func stopAll() {
        ZeigLog.info("operations", "stop all")
        guard hasRunningJobs else {
            endLeftoverActivities()
            return
        }
        for job in jobs where job.state == .running { job.cancel() }
    }

    /// For an alert about a job whose screen has gone.
    public func post(_ title: String, _ message: String) {
        alert = OperationAlert(title: title, message: message)
    }

    // MARK: Jobs

    func start(_ kind: OperationKind, name: String, counters: OperationCounters) -> OperationJob {
        cleanup?.cancel()
        let job = OperationJob(kind: kind, name: name, counters: counters)
        jobs.append(job)
        ZeigLog.info("operations", "\(kind.rawValue) \(name) started")
        holdBackgroundTime(true)
        startPolling()
        updateActivity(force: true)
        return job
    }

    func end(_ job: OperationJob, _ state: OperationSnapshot.State, result: URL? = nil, message: String? = nil) {
        job.refresh(at: ProcessInfo.processInfo.systemUptime)
        job.state = state
        job.ended = .now
        job.result = result
        job.message = message
        job.secondsLeft = nil
        let seconds = job.ended!.timeIntervalSince(job.started)
        ZeigLog.info("operations", "\(job.kind.rawValue) \(job.name) \(state.rawValue) after \(String(format: "%.1f", seconds)) s")
        guard !hasRunningJobs else {
            updateActivity(force: true)
            return
        }
        endActivity()
        holdBackgroundTime(false)
        cleanup = Task { [weak self] in
            try? await Task.sleep(for: Self.linger)
            guard !Task.isCancelled, let self, !self.isShowingSheet, !self.hasRunningJobs else { return }
            self.removeEnded(includingFailed: false)
        }
    }

    private func removeEnded(includingFailed: Bool) {
        jobs.removeAll { $0.state != .running && (includingFailed || $0.state != .failed) }
    }

    private func startPolling() {
        guard polling == nil else { return }
        polling = Task { [weak self] in
            while let center = self, center.hasRunningJobs {
                let time = ProcessInfo.processInfo.systemUptime
                for job in center.jobs where job.state == .running { job.refresh(at: time) }
                center.updateActivity(force: false)
                try? await Task.sleep(for: .milliseconds(250))
            }
            self?.polling = nil
        }
    }

    // MARK: Background time

    /// Asks iOS to let a job finish after the app leaves the screen (about half a minute;
    /// the job goes on when the app comes back if that runs out).
    private func holdBackgroundTime(_ hold: Bool) {
        #if os(iOS)
        if hold, backgroundTask == .invalid {
            backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Archive work") { [weak self] in
                MainActor.assumeIsolated { self?.holdBackgroundTime(false) }
            }
        } else if !hold, backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
        #endif
    }

    // MARK: Live Activity

    /// Ends activities left from an earlier launch (the app quit mid-job).
    public func endLeftoverActivities() {
        #if os(iOS) && canImport(ActivityKit)
        let current = activity?.id
        Task.detached {
            for leftover in Activity<ArchiveActivityAttributes>.activities where leftover.id != current {
                await leftover.end(nil, dismissalPolicy: .immediate)
            }
        }
        #endif
    }

    private func updateActivity(force: Bool) {
        #if os(iOS) && canImport(ActivityKit)
        guard let state = summary else { return }
        let time = ProcessInfo.processInfo.systemUptime
        guard let activity else {
            // Started from the app on screen, as iOS requires, when the first job starts.
            guard state.state == .running, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            do {
                activity = try Activity.request(
                    attributes: ArchiveActivityAttributes(),
                    content: ActivityContent(state: state, staleDate: .now.addingTimeInterval(Self.freshFor))
                )
                lastPushed = (state, time)
            } catch {
                ZeigLog.warning("operations", "couldn't start the Live Activity: \(error)")
            }
            return
        }
        if let lastPushed {
            // Same numbers: only the heartbeat that keeps them from going stale.
            if lastPushed.state == state, time - lastPushed.time < Self.heartbeat { return }
            // Once a second is plenty for a ring, and the system limits updates anyway.
            if !force, time - lastPushed.time < 1, lastPushed.state.state == state.state { return }
        }
        lastPushed = (state, time)
        let id = activity.id
        let content = ActivityContent(state: state, staleDate: .now.addingTimeInterval(Self.freshFor))
        Task.detached { await Self.activity(id)?.update(content) }
        #endif
    }

    private func endActivity() {
        #if os(iOS) && canImport(ActivityKit)
        guard let activity, let state = summary else { return }
        self.activity = nil
        lastPushed = nil
        // The result stays a moment in the Dynamic Island and on the Lock Screen.
        let content = ActivityContent(state: state, staleDate: nil)
        let id = activity.id
        Task.detached { await Self.activity(id)?.end(content, dismissalPolicy: .after(.now.addingTimeInterval(30))) }
        #endif
    }

    #if os(iOS) && canImport(ActivityKit)
    /// `Activity` isn't `Sendable`, so updates look it up again by id off the main actor rather
    /// than carry it there.
    private nonisolated static func activity(_ id: String) -> Activity<ArchiveActivityAttributes>? {
        Activity<ArchiveActivityAttributes>.activities.first { $0.id == id }
    }
    #endif
}
