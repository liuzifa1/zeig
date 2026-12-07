import Testing
@testable import ZeigCore

@Suite struct TopBarButtonsTests {
    @Test func uncoveredBarFollowsWhatsWanted() {
        let shown = TopBarButtons()
        let wanted = TopBarButtons(console: true, nowPlaying: true)
        #expect(shown.next(wanted: wanted, isCovered: false) == wanted)
    }

    @Test func coveredBarAddsNothing() {
        // Developer mode switched on in Settings, a song started under the player: both wait.
        let shown = TopBarButtons()
        let next = shown.next(wanted: TopBarButtons(console: true, nowPlaying: true), isCovered: true)
        #expect(next == TopBarButtons(), "a new button waits for the sheet to close")
    }

    @Test func coveredBarStillRemovesButtons() {
        // Developer mode switched off in Settings while the player was minimized.
        let shown = TopBarButtons(console: true, nowPlaying: true)
        let next = shown.next(wanted: TopBarButtons(console: false, nowPlaying: true), isCovered: true)
        #expect(next == TopBarButtons(console: false, nowPlaying: true), "a button that goes away goes at once")
    }

    @Test func coveredBarKeepsButtonsAlreadyThere() {
        // Reopening the player from Now Playing leaves the button where it is.
        let shown = TopBarButtons(console: false, nowPlaying: true)
        #expect(shown.next(wanted: shown, isCovered: true) == shown)
    }
}
