import Testing
@testable import ZeigCore

@Suite struct NavigationHistoryTests {
    @Test func backThenForwardReturnsToTheSameScreens() {
        var history = NavigationHistory(path: ["Zeig!"])
        history.push("Photos")
        history.push("Trip")
        history.back()
        history.back()
        #expect(history.path == ["Zeig!"])
        #expect(history.canGoForward)
        history.goForward()
        #expect(history.path == ["Zeig!", "Photos"])
        history.goForward()
        #expect(history.path == ["Zeig!", "Photos", "Trip"])
        #expect(!history.canGoForward)
    }

    @Test func aSwipeBackCountsAsBack() {
        var history = NavigationHistory(path: ["a", "b", "c"])
        // The stack pops on its own and reports the shorter path.
        history.setPath(["a", "b"])
        #expect(history.forward == ["c"])
        history.setPath(["a"])
        #expect(history.forward == ["c", "b"], "b comes back first")
    }

    @Test func pushingSomethingElseDropsTheForwardList() {
        var history = NavigationHistory(path: ["a", "b"])
        history.back()
        history.push("x")
        #expect(history.path == ["a", "x"])
        #expect(!history.canGoForward)
    }

    @Test func pushingTheNextForwardScreenKeepsTheRest() {
        var history = NavigationHistory(path: ["a", "b", "c"])
        history.back(toDepth: 1)
        // Tapping "b" again in the list is the same as going forward.
        history.push("b")
        #expect(history.forward == ["c"])
    }

    @Test func multiStepJumps() {
        var history = NavigationHistory(path: ["a", "b", "c", "d"])
        history.back(toDepth: 1)
        #expect(history.path == ["a"])
        #expect(history.forward == ["d", "c", "b"])
        history.goForward(count: 2)
        #expect(history.path == ["a", "b", "c"])
        #expect(history.forward == ["d"])
    }

    @Test func minimumDepthStopsBack() {
        var history = NavigationHistory(path: ["sidebar choice"])
        #expect(!history.canGoBack(minimumDepth: 1))
        history.back(minimumDepth: 1)
        #expect(history.path == ["sidebar choice"])
    }

    @Test func replacingTheTopScreenIsNotABackStep() {
        var history = NavigationHistory(path: ["folder", "archive"])
        history.back()
        history.goForward()
        history.replaceLast(with: ["parent", "extracted"])
        #expect(history.path == ["folder", "parent", "extracted"])
        #expect(!history.canGoForward)
        history.back()
        #expect(history.path == ["folder", "parent"], "the archive is gone from the way back")
    }

    @Test func aJumpElsewhereDropsTheForwardList() {
        var history = NavigationHistory(path: ["a", "b"])
        history.back()
        history.setPath(["z"])
        #expect(!history.canGoForward)
    }
}
