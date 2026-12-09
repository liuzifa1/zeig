import Foundation
import Observation

/// A tag's color, numbered as Finder and Files number them in the tag attribute.
public enum TagColor: Int, CaseIterable, Codable, Sendable {
    case none = 0, gray, green, purple, blue, yellow, red, orange
}

/// A tag, as the Files app has them: a name and a color. Names are unique, ignoring case.
public struct FileTag: Hashable, Codable, Sendable, Identifiable {
    public var name: String
    public var color: TagColor
    public var id: String { name }

    public init(_ name: String, color: TagColor) {
        self.name = name
        self.color = color
    }

    /// The tags a new library starts with, like Files, named in the language of the moment
    /// (they're names like any other once made).
    public static var defaults: [FileTag] {
        [
            FileTag(String(localized: "Red", comment: "Tag color"), color: .red),
            FileTag(String(localized: "Orange", comment: "Tag color"), color: .orange),
            FileTag(String(localized: "Yellow", comment: "Tag color"), color: .yellow),
            FileTag(String(localized: "Green", comment: "Tag color"), color: .green),
            FileTag(String(localized: "Blue", comment: "Tag color"), color: .blue),
            FileTag(String(localized: "Purple", comment: "Tag color"), color: .purple),
            FileTag(String(localized: "Gray", comment: "Tag color"), color: .gray),
        ]
    }
}

/// Reads and writes a file's tags where Files and Finder keep them: the
/// `com.apple.metadata:_kMDItemUserTags` extended attribute, a binary property list of strings
/// "Name\nColor". The tags stay on the file through renames and moves, with no list to keep in
/// step, and other apps that read the attribute see them too.
public enum TagAttribute {
    static let name = "com.apple.metadata:_kMDItemUserTags"

    /// The file's tags, in their order; empty when it has none or the attribute can't be read.
    public static func read(_ url: URL) -> [FileTag] {
        let data: Data? = url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return nil }
            let size = getxattr(path, name, nil, 0, 0, XATTR_NOFOLLOW)
            guard size > 0 else { return nil }
            var bytes = [UInt8](repeating: 0, count: size)
            let read = getxattr(path, name, &bytes, size, 0, XATTR_NOFOLLOW)
            return read > 0 ? Data(bytes.prefix(read)) : nil
        }
        guard let data,
              let strings = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String]
        else { return [] }
        return strings.map(decode)
    }

    /// Replaces the file's tags (removes the attribute when `tags` is empty).
    public static func write(_ tags: [FileTag], to url: URL) throws {
        try url.withUnsafeFileSystemRepresentation { path in
            guard let path else { throw CocoaError(.fileNoSuchFile) }
            if tags.isEmpty {
                if removexattr(path, name, XATTR_NOFOLLOW) != 0, errno != ENOATTR {
                    throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
                }
                return
            }
            let data = try PropertyListSerialization.data(fromPropertyList: tags.map(encode), format: .binary, options: 0)
            let result = data.withUnsafeBytes { setxattr(path, name, $0.baseAddress, data.count, 0, XATTR_NOFOLLOW) }
            if result != 0 { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        }
    }

    static func encode(_ tag: FileTag) -> String { "\(tag.name)\n\(tag.color.rawValue)" }

    static func decode(_ string: String) -> FileTag {
        let parts = string.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        let color = parts.count > 1 ? Int(parts[1]).flatMap(TagColor.init(rawValue:)) ?? .none : .none
        return FileTag(String(parts.first ?? ""), color: color)
    }
}

/// The app's tags (names, colors, order) for the tag sheet, Browse and the sidebar, saved in
/// UserDefaults. Which files have a tag is on the files themselves (`TagAttribute`); renaming or
/// deleting a tag here also rewrites the files (`FileLibrary.renameTag`, `removeTag`).
@MainActor
@Observable
public final class TagStore {
    private let defaults: UserDefaults
    public private(set) var tags: [FileTag] {
        didSet { save() }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key), let tags = try? JSONDecoder().decode([FileTag].self, from: data) {
            self.tags = tags
        } else {
            tags = FileTag.defaults
        }
    }

    public func tag(named name: String) -> FileTag? {
        tags.first { $0.name.compare(name, options: .caseInsensitive) == .orderedSame }
    }

    /// Adds a tag, or returns the existing one with that name. Names are trimmed; an empty name
    /// adds nothing.
    @discardableResult
    public func add(_ name: String, color: TagColor) -> FileTag? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        if let existing = tag(named: name) { return existing }
        let tag = FileTag(name, color: color)
        tags.append(tag)
        return tag
    }

    /// Renames a tag here, and on every file that has it.
    public func rename(_ name: String, to newName: String, in library: FileLibrary) throws {
        let newName = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newName.isEmpty, let index = tags.firstIndex(where: { $0.name == name }) else { return }
        if newName != name, tag(named: newName) != nil { throw TagError.nameTaken(newName) }
        let renamed = FileTag(newName, color: tags[index].color)
        try library.renameTag(name, to: renamed)
        tags[index] = renamed
    }

    /// Deletes a tag here, and takes it off every file that has it.
    public func delete(_ name: String, in library: FileLibrary) throws {
        try library.removeTag(name)
        tags.removeAll { $0.name == name }
    }

    /// Reorders like `List`'s `onMove` (SwiftUI's `Array.move` isn't available here).
    public func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.map { tags[$0] }
        var rest = tags.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        rest.insert(contentsOf: moving, at: destination - source.filter { $0 < destination }.count)
        tags = rest
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tags) { defaults.set(data, forKey: Self.key) }
    }

    static let key = "tags.list"
}

public enum TagError: LocalizedError, Equatable {
    case nameTaken(String)

    public var errorDescription: String? {
        switch self {
        case .nameTaken(let name): String(localized: "There's already a tag called “\(name)”.")
        }
    }
}
