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

    @Test func coveredBarKeepsButtonsUntilItsUncovered() {
        // The player closed from its own sheet, developer mode switched off in Settings: the
        // button goes once the sheet has, so its way out is seen too.
        let shown = TopBarButtons(console: true, nowPlaying: true)
        let wanted = TopBarButtons(console: false, nowPlaying: false)
        #expect(shown.next(wanted: wanted, isCovered: true) == shown, "a button that goes away waits too")
        #expect(shown.next(wanted: wanted, isCovered: false) == wanted)
    }

    @Test func coveredBarKeepsButtonsAlreadyThere() {
        // Reopening the player from Now Playing leaves the button where it is.
        let shown = TopBarButtons(console: false, nowPlaying: true)
        #expect(shown.next(wanted: shown, isCovered: true) == shown)
    }

    @Test func progressRingWaitsLikeTheOthers() {
        let shown = TopBarButtons(nowPlaying: true)
        let wanted = TopBarButtons(nowPlaying: true, operations: true)
        #expect(shown.next(wanted: wanted, isCovered: true) == shown)
        #expect(shown.next(wanted: wanted, isCovered: false) == wanted)
    }
}
