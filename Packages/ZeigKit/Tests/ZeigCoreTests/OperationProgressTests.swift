import Testing
@testable import ZeigCore

@Suite struct TransferEstimateTests {
    @Test func needsTwoSamplesApart() {
        var estimate = TransferEstimate()
        estimate.add(completed: 0, at: 0)
        #expect(estimate.bytesPerSecond == nil)
        estimate.add(completed: 1_000, at: 0.1)
        #expect(estimate.bytesPerSecond == nil, "samples a moment apart are noise")
        estimate.add(completed: 1_000_000, at: 1)
        #expect(estimate.bytesPerSecond == 1_000_000)
    }

    @Test func timeLeftFollowsTheSpeed() throws {
        var estimate = TransferEstimate()
        estimate.add(completed: 0, at: 0)
        estimate.add(completed: 2_000_000, at: 1)
        let left = try #require(estimate.secondsLeft(completed: 2_000_000, total: 10_000_000))
        #expect(left == 4)
        #expect(estimate.secondsLeft(completed: 10_000_000, total: 10_000_000) == 0)
        #expect(estimate.secondsLeft(completed: 0, total: 0) == nil, "no total, no estimate")
    }

    @Test func smoothsASuddenChange() throws {
        var estimate = TransferEstimate()
        estimate.add(completed: 0, at: 0)
        estimate.add(completed: 1_000_000, at: 1)
        estimate.add(completed: 1_000_000, at: 2) // a stall
        let speed = try #require(estimate.bytesPerSecond)
        #expect(speed > 500_000 && speed < 1_000_000, "one slow second moves the speed only part way: \(speed)")
    }

    @Test func aCountGoingBackStartsOver() {
        var estimate = TransferEstimate()
        estimate.add(completed: 0, at: 0)
        estimate.add(completed: 5_000_000, at: 1)
        estimate.add(completed: 100, at: 2) // rars's check after creating
        #expect(estimate.bytesPerSecond == nil)
    }
}

@Suite struct OperationActivityStateTests {
    @Test func noJobsNoActivity() {
        #expect(OperationActivityState([]) == nil)
    }

    @Test func oneJobShowsItsName() throws {
        let state = try #require(OperationActivityState([
            OperationSnapshot(kind: .extracting, name: "photos.zip", state: .running, completed: 25, total: 100, secondsLeft: 2.2),
        ]))
        #expect(state.title == "photos.zip")
        #expect(state.kind == .extracting)
        #expect(state.state == .running)
        #expect(state.fraction == 0.25)
        #expect(state.secondsLeft == 3, "rounded up")
    }

    @Test func runningJobsAddUpAndFinishedOnesDrop() throws {
        let state = try #require(OperationActivityState([
            OperationSnapshot(kind: .extracting, name: "old.zip", state: .done, completed: 500, total: 500),
            OperationSnapshot(kind: .extracting, name: "a.zip", state: .running, completed: 10, total: 100, secondsLeft: 9),
            OperationSnapshot(kind: .compressing, name: "b.7z", state: .running, completed: 30, total: 100, secondsLeft: 3),
        ]))
        #expect(state.title == "2 items")
        #expect(state.count == 2)
        #expect(state.kind == .compressing, "the newest running job's kind")
        #expect(state.completed == 40 && state.total == 200)
        #expect(state.secondsLeft == 9, "done when the slowest one is")
    }

    @Test func endedJobsSayHowTheyEnded() throws {
        let done = try #require(OperationActivityState([
            OperationSnapshot(kind: .compressing, name: "a.zip", state: .done, completed: 1, total: 2),
        ]))
        #expect(done.state == .done)
        #expect(done.fraction == 1)

        let failed = try #require(OperationActivityState([
            OperationSnapshot(kind: .compressing, name: "a.zip", state: .done),
            OperationSnapshot(kind: .extracting, name: "b.zip", state: .failed),
        ]))
        #expect(failed.state == .failed)
        #expect(failed.title == "2 items")

        let stopped = try #require(OperationActivityState([
            OperationSnapshot(kind: .extracting, name: "b.zip", state: .cancelled),
        ]))
        #expect(stopped.state == .cancelled)
    }

    @Test func hugeSizesDontOverflow() throws {
        let state = try #require(OperationActivityState([
            OperationSnapshot(kind: .extracting, name: "a", state: .running, completed: .max, total: .max),
            OperationSnapshot(kind: .extracting, name: "b", state: .running, completed: .max, total: .max),
        ]))
        #expect(state.total == .max)
    }
}
