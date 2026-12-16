import Foundation

/// What a background job does: the top bar's progress ring, the progress sheet and the Live
/// Activity say it in words and symbols.
public enum OperationKind: String, Codable, Sendable, Hashable {
    case compressing, extracting

    public var verb: String {
        switch self {
        case .compressing: String(localized: "Compressing")
        case .extracting: String(localized: "Extracting")
        }
    }

    /// "Compressing photos.zip": the job and what it works on, as one sentence (word order
    /// differs between languages).
    public func doing(_ name: String) -> String {
        switch self {
        case .compressing: String(localized: "Compressing \(name)")
        case .extracting: String(localized: "Extracting \(name)")
        }
    }

    /// "Stop compressing", for the stop buttons' accessibility labels: a sentence of its own,
    /// since languages don't all build it from the verb.
    public var stopLabel: String {
        switch self {
        case .compressing: String(localized: "Stop compressing")
        case .extracting: String(localized: "Stop extracting")
        }
    }

    /// The SF Symbol for the job: squeezing in, or opening out.
    public var symbol: String {
        switch self {
        case .compressing: "arrow.down.right.and.arrow.up.left"
        case .extracting: "arrow.up.left.and.arrow.down.right"
        }
    }
}

/// Speed and time left from a stream of progress numbers.
///
/// Backends report bytes done (7-Zip and rars their own count, libarchive the bytes it has
/// read), as often as thousands of times a second; this takes samples a fraction of a second
/// apart and smooths them, so the time left doesn't jump about. A count that goes backwards
/// (a new pass, such as rars's check after creating) starts over.
public struct TransferEstimate: Sendable, Equatable {
    /// Bytes a second, smoothed; `nil` until two samples are far enough apart.
    public private(set) var bytesPerSecond: Double?
    private var last: Sample?

    private struct Sample: Sendable, Equatable {
        var time: TimeInterval
        var completed: UInt64
    }

    /// Samples closer together than this are skipped: their speed is mostly noise.
    static let minimumInterval: TimeInterval = 0.5
    /// How much a new sample moves the speed (exponential smoothing).
    static let smoothing = 0.3

    public init() {}

    /// Adds a sample: `completed` bytes done at `time` seconds (any clock that only goes forward).
    public mutating func add(completed: UInt64, at time: TimeInterval) {
        guard let last else {
            self.last = Sample(time: time, completed: completed)
            return
        }
        if completed < last.completed {
            self = TransferEstimate()
            self.last = Sample(time: time, completed: completed)
            return
        }
        let elapsed = time - last.time
        guard elapsed >= Self.minimumInterval else { return }
        let speed = Double(completed - last.completed) / elapsed
        bytesPerSecond = bytesPerSecond.map { $0 + Self.smoothing * (speed - $0) } ?? speed
        self.last = Sample(time: time, completed: completed)
    }

    /// Seconds until `total`, or `nil` while the speed or the total isn't known (or nothing
    /// is moving).
    public func secondsLeft(completed: UInt64, total: UInt64) -> Double? {
        guard let bytesPerSecond, bytesPerSecond > 0, total > 0 else { return nil }
        guard total > completed else { return 0 }
        return Double(total - completed) / bytesPerSecond
    }
}

/// One job's state, as the progress sheet and the Live Activity see it.
public struct OperationSnapshot: Sendable, Equatable {
    public enum State: String, Codable, Sendable, Hashable {
        case running, done, failed, cancelled
    }

    public var kind: OperationKind
    public var name: String
    public var state: State
    public var completed: UInt64
    public var total: UInt64
    public var secondsLeft: Double?

    public init(kind: OperationKind, name: String, state: State, completed: UInt64 = 0, total: UInt64 = 0, secondsLeft: Double? = nil) {
        self.kind = kind
        self.name = name
        self.state = state
        self.completed = completed
        self.total = total
        self.secondsLeft = secondsLeft
    }
}

/// What the Live Activity (Dynamic Island and Lock Screen) shows: all the jobs as one, the
/// way a download shows. While any job runs it's about the running ones (their bytes added
/// up, the longest time left, the newest one's kind); once they've all ended, how they ended.
/// It's the activity's `ContentState` (`ArchiveActivityAttributes`, in ZeigActivity).
public struct OperationActivityState: Codable, Sendable, Hashable {
    public var kind: OperationKind
    /// The file's name, or "3 items".
    public var title: String
    /// How many jobs `title` stands for: 1 when it's a file's name.
    public var count: Int
    public var state: OperationSnapshot.State
    public var completed: UInt64
    public var total: UInt64
    public var secondsLeft: Int?

    public init(kind: OperationKind, title: String, count: Int = 1, state: OperationSnapshot.State, completed: UInt64, total: UInt64, secondsLeft: Int?) {
        self.kind = kind
        self.title = title
        self.count = count
        self.state = state
        self.completed = completed
        self.total = total
        self.secondsLeft = secondsLeft
    }

    /// 0…1, or `nil` while the total isn't known. A job that's done is full.
    public var fraction: Double? {
        if state == .done { return 1 }
        guard total > 0 else { return nil }
        return min(1, Double(completed) / Double(total))
    }

    /// `jobs` oldest first; `nil` when there are none.
    public init?(_ jobs: [OperationSnapshot]) {
        guard let newest = jobs.last else { return nil }
        let running = jobs.filter { $0.state == .running }
        let shown = running.isEmpty ? jobs : running
        kind = (running.last ?? newest).kind
        title = shown.count == 1 ? shown[0].name : String(localized: "\(shown.count) items")
        count = shown.count
        completed = shown.reduce(0) { $0.addingSaturating($1.completed) }
        total = shown.reduce(0) { $0.addingSaturating($1.total) }
        if !running.isEmpty {
            state = .running
            // The whole lot is done when the slowest one is.
            secondsLeft = running.compactMap(\.secondsLeft).max().map { Int($0.rounded(.up)) }
        } else {
            secondsLeft = nil
            if jobs.contains(where: { $0.state == .failed }) {
                state = .failed
            } else if jobs.allSatisfy({ $0.state == .cancelled }) {
                state = .cancelled
            } else {
                state = .done
            }
        }
    }
}
