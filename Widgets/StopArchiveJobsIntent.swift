import AppIntents
import ZeigActivity

/// The Live Activity's stop button (the square in the ring): stops every running compress and
/// extract job. Compiled into both the app and the widget extension (see project.yml): the
/// extension's button names it, and iOS runs it in the app, where `ArchiveActivityActions`
/// reaches the jobs.
struct StopArchiveJobsIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop"
    static let description = IntentDescription("Stops compressing or extracting in Zeig!.")
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        await MainActor.run { ArchiveActivityActions.stop?() }
        return .result()
    }
}
