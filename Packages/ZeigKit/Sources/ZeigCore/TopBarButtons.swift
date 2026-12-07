import Foundation

/// The top bar's optional buttons: the console (developer mode) and Now Playing (the audio
/// player has something loaded). `RootView` decides, not each screen, so a button comes in with
/// an animation once, when it can be seen: a button switched on behind a sheet (developer mode
/// in Settings, a song started under the player) waits until that sheet has closed.
public struct TopBarButtons: Equatable, Sendable {
    public var console: Bool
    public var nowPlaying: Bool

    public init(console: Bool = false, nowPlaying: Bool = false) {
        self.console = console
        self.nowPlaying = nowPlaying
    }

    /// `wanted`, except that while a sheet covers the bar no button is added (removing one is
    /// fine: it's going away anyway).
    public func next(wanted: TopBarButtons, isCovered: Bool) -> TopBarButtons {
        guard isCovered else { return wanted }
        return TopBarButtons(console: wanted.console && console, nowPlaying: wanted.nowPlaying && nowPlaying)
    }
}
