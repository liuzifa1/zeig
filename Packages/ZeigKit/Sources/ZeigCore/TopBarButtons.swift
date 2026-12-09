import Foundation

/// The top bar's optional buttons: the progress ring (something is being compressed or
/// extracted, or just finished), Now Playing (the audio player has something loaded) and the
/// console (developer mode). `RootView` decides, not each screen, so a button comes in and goes
/// out with the same animation, once, where it can be seen: while a sheet covers the bar
/// (developer mode switched in Settings, the player closed from its own sheet, a job started
/// from the create sheet) nothing changes until that sheet has gone.
public struct TopBarButtons: Equatable, Sendable {
    public var console: Bool
    public var nowPlaying: Bool
    public var operations: Bool

    public init(console: Bool = false, nowPlaying: Bool = false, operations: Bool = false) {
        self.console = console
        self.nowPlaying = nowPlaying
        self.operations = operations
    }

    /// `wanted`, unless a sheet covers the bar: then the buttons stay as they are, and the
    /// change happens (animated) once the sheet has gone.
    public func next(wanted: TopBarButtons, isCovered: Bool) -> TopBarButtons {
        isCovered ? self : wanted
    }
}
