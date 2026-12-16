import Foundation
import Observation

/// Something Zeig did with a file, for the Recent tab.
public struct RecentEntry: Codable, Hashable, Identifiable, Sendable {
    public enum Action: String, Codable, Sendable {
        case opened, created, extracted, imported

        /// "Opened 2 hours ago": the action with `when` (a relative date), as one sentence so
        /// each language can order it its own way.
        public func detail(_ when: String) -> String {
            switch self {
            case .opened: String(localized: "Opened \(when)", comment: "Recent list: Opened 2 hours ago")
            case .created: String(localized: "Created \(when)", comment: "Recent list: Created 2 hours ago")
            case .extracted: String(localized: "Extracted \(when)", comment: "Recent list: Extracted 2 hours ago")
            case .imported: String(localized: "Imported \(when)", comment: "Recent list: Imported 2 hours ago")
            }
        }
    }

    /// Path relative to the library root, so the list survives the app's container moving
    /// (which iOS does on updates).
    public var relativePath: String
    public var action: Action
    public var date: Date

    public var id: String { relativePath }
}

/// Recently opened, created, extracted and imported files: the newest action per file, newest
/// first, at most `limit`. Saved as JSON in Application Support (not in the library folder,
/// so it never shows up in Files).
@MainActor
@Observable
public final class RecentStore {
    public private(set) var entries: [RecentEntry] = []
    public let limit: Int
    private let fileURL: URL?

    /// `fileURL` `nil` keeps everything in memory (previews, tests).
    public init(fileURL: URL? = RecentStore.defaultFileURL, limit: Int = 100) {
        self.fileURL = fileURL
        self.limit = limit
        if let fileURL, let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode([RecentEntry].self, from: data) {
            entries = saved
        }
    }

    public static var defaultFileURL: URL {
        URL.applicationSupportDirectory.appendingPathComponent("recent.json")
    }

    public func record(_ relativePath: String, _ action: RecentEntry.Action, at date: Date = .now) {
        entries.removeAll { $0.relativePath == relativePath }
        entries.insert(RecentEntry(relativePath: relativePath, action: action, date: date), at: 0)
        if entries.count > limit { entries.removeLast(entries.count - limit) }
        save()
    }

    /// Removes the entry, and every entry inside it when it's a folder.
    public func remove(_ relativePath: String) {
        entries.removeAll { $0.relativePath == relativePath || $0.relativePath.hasPrefix(relativePath + "/") }
        save()
    }

    /// Drops entries whose file no longer exists, according to `exists`.
    public func prune(keeping exists: (String) -> Bool) {
        let kept = entries.filter { exists($0.relativePath) }
        guard kept.count != entries.count else { return }
        entries = kept
        save()
    }

    /// After a rename or move, keeps the entry pointing at the file. When a folder moves, the
    /// entries inside it move with it.
    public func move(_ oldPath: String, to newPath: String) {
        guard oldPath != newPath else { return }
        let prefix = oldPath + "/"
        var changed = false
        for index in entries.indices {
            let path = entries[index].relativePath
            if path == oldPath {
                entries[index].relativePath = newPath
                changed = true
            } else if path.hasPrefix(prefix) {
                entries[index].relativePath = newPath + "/" + path.dropFirst(prefix.count)
                changed = true
            }
        }
        if changed { save() }
    }

    public func clear() {
        entries = []
        save()
    }

    private func save() {
        guard let fileURL else { return }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(entries).write(to: fileURL, options: .atomic)
    }
}

/// The day groups of the Recent list, newest first: Today, Yesterday, This Week, Earlier.
public enum RecentDay {
    /// The group `date` falls in. "This Week" is the six days before yesterday.
    public static func title(for date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let startOfToday = calendar.startOfDay(for: now)
        let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday)!
        let startOfWeek = calendar.date(byAdding: .day, value: -7, to: startOfToday)!
        if date >= startOfToday { return String(localized: "Today") }
        if date >= startOfYesterday { return String(localized: "Yesterday") }
        if date >= startOfWeek { return String(localized: "This Week") }
        return String(localized: "Earlier")
    }
}
