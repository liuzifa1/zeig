import Foundation

/// The audio files the player goes through, in order, and which one is playing.
///
/// Tapping a song in a folder plays the folder's audio files in the order the list shows them,
/// starting with that one, and goes on to the next when one ends (in the background too). The
/// rules live here, apart from `AudioPlayer`, so tests can reach them.
public struct PlayQueue: Equatable, Sendable {
    public private(set) var tracks: [URL]
    public private(set) var index: Int

    /// A queue of the audio files among `urls` (others are skipped), starting at `start`, or at
    /// the first one when `start` is `nil` or not among them. `nil` when there's no audio.
    /// `isPlayable` says which files count; the app passes `AudioPlayer.canPlay`, which also
    /// takes Ogg where the system plays it.
    public init?(_ urls: [URL], startingAt start: URL? = nil, isPlayable: (URL) -> Bool = PlayQueue.isAudio) {
        let tracks = urls.filter(isPlayable)
        guard !tracks.isEmpty else { return nil }
        self.tracks = tracks
        self.index = start.flatMap { start in tracks.firstIndex { $0.standardizedFileURL == start.standardizedFileURL } } ?? 0
    }

    public var current: URL { tracks[index] }
    public var hasNext: Bool { index + 1 < tracks.count }
    public var hasPrevious: Bool { index > 0 }

    /// "2 of 7".
    public var position: String { String(localized: "\(index + 1) of \(tracks.count)", comment: "Track position in the queue: 2 of 7") }

    /// Goes on to the next track; `false` at the end (the queue stays on the last one).
    @discardableResult
    public mutating func next() -> Bool {
        guard hasNext else { return false }
        index += 1
        return true
    }

    /// Goes back a track; `false` at the start.
    @discardableResult
    public mutating func previous() -> Bool {
        guard hasPrevious else { return false }
        index -= 1
        return true
    }

    /// Jumps to `track` if it's in the queue.
    public mutating func jump(to track: Int) {
        guard tracks.indices.contains(track) else { return }
        index = track
    }

    /// Like a music player's back button: a few seconds into a song it starts the song again;
    /// at its start (or on the first track) it goes back one.
    public func previousRestarts(elapsed: Double) -> Bool {
        elapsed > Self.restartThreshold || !hasPrevious
    }

    static let restartThreshold: Double = 3

    /// The extensions every supported system's player plays. Others (WMA, …) stay with Quick
    /// Look; Ogg is in `oggExtensions`.
    public static let audioExtensions: Set<String> = [
        "mp3", "m4a", "m4b", "aac", "adts", "wav", "wave", "aif", "aiff", "aifc", "caf",
        "flac", "ac3", "eac3", "amr", "au", "snd", "mp2",
    ]

    /// Ogg (Vorbis, Opus, FLAC). Which of these a system plays depends on the codec inside, not
    /// the extension: iOS decodes Opus but not Vorbis, while macOS decodes both. So the player
    /// reads the codec (`oggCodec(header:)`) and asks the system (`AudioPlayer.canPlay`).
    public static let oggExtensions: Set<String> = ["ogg", "oga", "opus"]

    /// How many bytes from the file's start `oggCodec(header:)` needs: the first Ogg page's
    /// header, its segment table and the start of the codec's first packet.
    public static let oggHeaderLength = 300

    /// The codec in an Ogg file, from its first bytes, as Core Audio's four-character format ID
    /// ("vorb", "opus", "flac"); `nil` when it isn't Ogg or the codec is another one.
    public static func oggCodec(header: Data) -> String? {
        let bytes = [UInt8](header.prefix(oggHeaderLength))
        // "OggS", version, flags, granule (8), serial (4), sequence (4), CRC (4), segment count.
        guard bytes.count > 27, bytes.starts(with: Array("OggS".utf8)) else { return nil }
        let packet = 27 + Int(bytes[26])
        guard packet < bytes.count else { return nil }
        let first = bytes[packet...]
        let codecs: [(marker: [UInt8], id: String)] = [
            ([0x01] + Array("vorbis".utf8), "vorb"),
            (Array("OpusHead".utf8), "opus"),
            ([0x7F] + Array("FLAC".utf8), "flac"),
        ]
        return codecs.first { first.starts(with: $0.marker) }?.id
    }

    /// Whether the file is in a format every supported system plays (not Ogg).
    public static func isAudio(_ url: URL) -> Bool {
        audioExtensions.contains(url.pathExtension.lowercased())
    }
}
