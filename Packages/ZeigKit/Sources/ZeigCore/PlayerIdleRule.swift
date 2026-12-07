import Foundation

/// When the player (and its Now Playing button) goes away on its own: once nothing is playing and it hasn't been used
/// for a while, or the person has previewed several other files since they last touched it.
/// While music plays it always stays, so there's a way to stop it.
///
/// "Used" is any control (play, pause, next, seeking, the full player). Kept apart from
/// `AudioPlayer` so tests can reach it.
public struct PlayerIdleRule: Equatable, Sendable {
    /// Other files previewed in Quick Look, with nothing playing, before the player goes away.
    public static let previewLimit = 5
    /// How long a paused or finished player stays without being used.
    public static let idleTimeout: Duration = .seconds(5 * 60)

    public private(set) var previewsSinceUse = 0

    public init() {}

    /// The person used the player: start counting again.
    public mutating func used() {
        previewsSinceUse = 0
    }

    /// Another file was previewed. Returns whether the player should go away now.
    public mutating func previewed(isPlaying: Bool) -> Bool {
        guard !isPlaying else { return false }
        previewsSinceUse += 1
        return previewsSinceUse >= Self.previewLimit
    }

    /// Whether the idle timer runs: only while nothing plays.
    public func idles(isPlaying: Bool) -> Bool {
        !isPlaying
    }
}
