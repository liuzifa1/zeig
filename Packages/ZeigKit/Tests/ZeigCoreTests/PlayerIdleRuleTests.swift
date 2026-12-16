import Testing
@testable import ZeigCore

@Suite struct PlayerIdleRuleTests {
    @Test func goesAwayAfterFivePreviewsWithNothingPlaying() {
        var rule = PlayerIdleRule()
        let hides = (1...5).map { _ in rule.previewed(isPlaying: false) }
        #expect(hides == [false, false, false, false, true], "the fifth other preview hides it")
    }

    @Test func usingThePlayerStartsTheCountAgain() {
        var rule = PlayerIdleRule()
        for _ in 1...4 { _ = rule.previewed(isPlaying: false) }
        rule.used()
        let hides = rule.previewed(isPlaying: false)
        #expect(!hides)
        #expect(rule.previewsSinceUse == 1)
    }

    @Test func staysWhileMusicPlays() {
        var rule = PlayerIdleRule()
        let hides = (1...10).map { _ in rule.previewed(isPlaying: true) }
        #expect(!hides.contains(true), "previews while playing don't count")
        #expect(rule.previewsSinceUse == 0)
        #expect(!rule.idles(isPlaying: true), "no idle timer while playing")
        #expect(rule.idles(isPlaying: false))
    }
}
