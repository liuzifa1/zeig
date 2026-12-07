import Foundation
import Observation
import ZeigCore

/// The user's settings, saved in UserDefaults. Shared through the SwiftUI environment.
@MainActor
@Observable
public final class AppSettings {
    private let defaults: UserDefaults

    /// Settings → Developer → "Open RAR with rars". A test switch: it counts only while
    /// developer mode is on (`routing`); everyone else opens RAR with 7-Zip.
    public var rarsOpensRar: Bool {
        didSet { defaults.set(rarsOpensRar, forKey: Keys.rarsOpensRar) }
    }

    /// The one-time note about RAR compatibility was shown (the first time RAR is picked in
    /// the create sheet).
    public var hasSeenRarNote: Bool {
        didSet { defaults.set(hasSeenRarNote, forKey: Keys.hasSeenRarNote) }
    }

    /// Preselected in the create sheet.
    public var defaultFormat: ArchiveFormat {
        didSet { defaults.set(defaultFormat.rawValue, forKey: Keys.defaultFormat) }
    }

    public var defaultLevel: CompressionLevel {
        didSet { defaults.set(defaultLevel.rawValue, forKey: Keys.defaultLevel) }
    }

    /// The last advanced settings used per format, so the sheet remembers them.
    public private(set) var advancedByFormat: [ArchiveFormat: [String: String]] {
        didSet {
            let encoded = Dictionary(uniqueKeysWithValues: advancedByFormat.map { ($0.key.rawValue, $0.value) })
            defaults.set(encoded, forKey: Keys.advanced)
        }
    }

    /// Settings → Developer appears after tapping the version seven times.
    public var developerMode: Bool {
        didSet { defaults.set(developerMode, forKey: Keys.developerMode) }
    }

    /// Developer → Capture native output: stdout/stderr go into the console too.
    public var capturesNativeOutput: Bool {
        didSet { defaults.set(capturesNativeOutput, forKey: Keys.capturesNativeOutput) }
    }

    /// Font Lab: font face ID per text role (`FontRole.rawValue` → `FontFace.id`).
    public var fontFaceIDs: [String: String] {
        didSet { defaults.set(fontFaceIDs, forKey: Keys.fontFaces) }
    }

    /// File lists as rows or icons (the ⋯ menu's View as). One choice for every list.
    public var fileViewStyle: FileViewStyle {
        didSet { defaults.set(fileViewStyle.rawValue, forKey: Keys.fileViewStyle) }
    }

    /// The order of folder and Browse kind lists (the ⋯ menu's Sort by). Recent stays newest
    /// first, by day.
    public var fileSort: FileSort {
        didSet {
            defaults.set(fileSort.key.rawValue, forKey: Keys.sortKey)
            defaults.set(fileSort.ascending, forKey: Keys.sortAscending)
        }
    }

    /// Rows hidden with Edit Sidebar (the sidebar) or Edit (the Browse page), by
    /// `SidebarRow` id ("recent", "kind.archives", "tag.Red", …). Shared by both lists.
    public var hiddenSidebarRows: Set<String> {
        didSet { defaults.set(Array(hiddenSidebarRows).sorted(), forKey: Keys.hiddenSidebarRows) }
    }

    /// The sample files were put in the app's folder. Only fresh installs get them (people who
    /// already used the app have files of their own); Developer › Add Sample Files adds them
    /// again.
    public var hasAddedSamples: Bool {
        didSet { defaults.set(hasAddedSamples, forKey: Keys.hasAddedSamples) }
    }

    /// The welcome guide shows on the first launch, until it's finished or skipped.
    public var hasSeenWelcome: Bool {
        didSet { defaults.set(hasSeenWelcome, forKey: Keys.hasSeenWelcome) }
    }

    /// Font Lab: size scale per text role (1 = normal).
    public var fontScales: [String: Double] {
        didSet { defaults.set(fontScales, forKey: Keys.fontScales) }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        rarsOpensRar = defaults.bool(forKey: Keys.rarsOpensRar)
        hasSeenRarNote = defaults.bool(forKey: Keys.hasSeenRarNote)
        defaultFormat = defaults.string(forKey: Keys.defaultFormat).flatMap(ArchiveFormat.init(rawValue:)) ?? .zip
        defaultLevel = CompressionLevel(rawValue: defaults.object(forKey: Keys.defaultLevel) as? Int ?? -1) ?? .normal
        developerMode = defaults.bool(forKey: Keys.developerMode)
        capturesNativeOutput = defaults.bool(forKey: Keys.capturesNativeOutput)
        fontFaceIDs = defaults.dictionary(forKey: Keys.fontFaces) as? [String: String] ?? [:]
        fontScales = defaults.dictionary(forKey: Keys.fontScales) as? [String: Double] ?? [:]
        fileViewStyle = defaults.string(forKey: Keys.fileViewStyle).flatMap(FileViewStyle.init(rawValue:)) ?? .list
        fileSort = FileSort(
            key: defaults.string(forKey: Keys.sortKey).flatMap(FileSort.Key.init(rawValue:)) ?? .name,
            ascending: defaults.object(forKey: Keys.sortAscending) as? Bool ?? true
        )
        hasSeenWelcome = defaults.bool(forKey: Keys.hasSeenWelcome)
        hasAddedSamples = defaults.bool(forKey: Keys.hasAddedSamples)
        hiddenSidebarRows = Set(defaults.stringArray(forKey: Keys.hiddenSidebarRows) ?? [])
        let stored = defaults.dictionary(forKey: Keys.advanced) as? [String: [String: String]] ?? [:]
        advancedByFormat = Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in
            ArchiveFormat(rawValue: key).map { ($0, value) }
        })
    }

    /// What the router needs from the settings. Creating RAR is always available (rars is
    /// the only engine that can); opening RAR stays with 7-Zip unless a developer asks.
    public var routing: RoutingSettings {
        RoutingSettings(rarsEnabled: true, rarsOpensRar: developerMode && rarsOpensRar)
    }

    public func advanced(for format: ArchiveFormat) -> [String: String] {
        advancedByFormat[format] ?? [:]
    }

    public func remember(_ values: [String: String], for format: ArchiveFormat) {
        advancedByFormat[format] = values
    }

    enum Keys {
        static let rarsOpensRar = "experimental.rarsOpensRar"
        static let hasSeenRarNote = "rar.noteSeen"
        static let defaultFormat = "pack.defaultFormat"
        static let defaultLevel = "pack.defaultLevel"
        static let advanced = "pack.advanced"
        static let developerMode = "developer.enabled"
        static let capturesNativeOutput = "developer.captureOutput"
        static let fontFaces = "developer.fontFaces"
        static let fontScales = "developer.fontScales"
        static let fileViewStyle = "files.viewStyle"
        static let sortKey = "files.sortKey"
        static let sortAscending = "files.sortAscending"
        static let hasSeenWelcome = "welcome.seen"
        static let hasAddedSamples = "samples.added"
        static let hiddenSidebarRows = "sidebar.hidden"
    }
}
