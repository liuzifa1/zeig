import Foundation
import ZeigCore

/// How file lists show their items: rows, or a grid of icons (the ⋯ menu's Icons / List).
public enum FileViewStyle: String, CaseIterable, Sendable {
    case list
    case icons
}

/// The order of a folder's items, from the ⋯ menu: like Files, choosing the current key again
/// flips the direction.
public struct FileSort: Hashable, Sendable {
    public enum Key: String, CaseIterable, Sendable {
        case name, kind, date, size
    }

    public var key: Key
    /// Name and kind: A to Z. Date: oldest first. Size: smallest first.
    public var ascending: Bool

    public init(key: Key = .name, ascending: Bool = true) {
        self.key = key
        self.ascending = ascending
    }

    /// Choosing `key` in the menu: the same key flips the direction, a new one starts with the
    /// direction people usually want (A to Z, newest first, largest first).
    public func choosing(_ key: Key) -> FileSort {
        if key == self.key { return FileSort(key: key, ascending: !ascending) }
        return FileSort(key: key, ascending: key == .name || key == .kind)
    }

    /// Sorted for a list. By name, folders stay first in both directions (as the folder list
    /// always had them); by kind, folders are the first kind. Ties go by name so the order
    /// never jumps.
    public func sorted(_ items: [FileItem]) -> [FileItem] {
        items.sorted { lhs, rhs in
            if key == .name, lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
            let order = compare(lhs, rhs)
            if order != .orderedSame { return ascending ? order == .orderedAscending : order == .orderedDescending }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private func compare(_ lhs: FileItem, _ rhs: FileItem) -> ComparisonResult {
        switch key {
        case .name:
            return lhs.name.localizedStandardCompare(rhs.name)
        case .kind:
            return Self.kindName(lhs).localizedStandardCompare(Self.kindName(rhs))
        case .date:
            return lhs.modified == rhs.modified ? .orderedSame : (lhs.modified < rhs.modified ? .orderedAscending : .orderedDescending)
        case .size:
            return lhs.size == rhs.size ? .orderedSame : (lhs.size < rhs.size ? .orderedAscending : .orderedDescending)
        }
    }

    /// What "kind" sorts by: folders first ("0"), then archives by format, then extensions.
    private static func kindName(_ item: FileItem) -> String {
        if item.isDirectory { return "0" }
        if let format = item.format { return "1 " + format.displayName }
        return "2 " + (item.name as NSString).pathExtension.lowercased()
    }
}

/// A group of files the Browse page lists under Kinds, each opening a flat list of matching
/// items from anywhere in the app's folder (in place of the Files app's tags).
public enum FileKind: Hashable, Sendable {
    /// Every archive.
    case archives
    /// Archives of one format (ZIP, 7z, RAR, …).
    case format(ArchiveFormat)
    case folders
    /// Files that aren't archives.
    case otherFiles

    /// Stable, for remembering hidden rows ("kind.archives", "kind.format.zip").
    public var id: String {
        switch self {
        case .archives: "kind.archives"
        case .format(let format): "kind.format.\(format.rawValue)"
        case .folders: "kind.folders"
        case .otherFiles: "kind.otherFiles"
        }
    }

    public var title: String {
        switch self {
        case .archives: String(localized: "Archives")
        case .format(let format): format.displayName
        case .folders: String(localized: "Folders")
        case .otherFiles: String(localized: "Other Files")
        }
    }

    public func matches(_ item: FileItem) -> Bool {
        switch self {
        case .archives: item.isArchive
        case .format(let format): !item.isDirectory && item.format == format
        case .folders: item.isDirectory
        case .otherFiles: !item.isDirectory && item.format == nil
        }
    }

    /// The kinds Browse shows for `items`, with how many each has: Archives, then each archive
    /// format that has files (most first), then Folders and Other Files. Archives, Folders and
    /// Other Files are always there, so the page doesn't jump around as files come and go.
    public static func groups(in items: [FileItem]) -> [(kind: FileKind, count: Int)] {
        var byFormat: [ArchiveFormat: Int] = [:]
        for item in items where item.isArchive {
            if let format = item.format { byFormat[format, default: 0] += 1 }
        }
        let formats = byFormat
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.displayName < $1.key.displayName }
            .map { (kind: FileKind.format($0.key), count: $0.value) }
        return [(kind: .archives, count: items.filter(\.isArchive).count)]
            + formats
            + [
                (kind: .folders, count: items.filter(\.isDirectory).count),
                (kind: .otherFiles, count: items.filter { !$0.isDirectory && $0.format == nil }.count),
            ]
    }
}
