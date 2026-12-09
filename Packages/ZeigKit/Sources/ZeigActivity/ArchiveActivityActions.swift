/// What the Live Activity's buttons do, set by the app. The buttons run App Intents
/// (`StopArchiveJobsIntent`, compiled into both the app and the widget extension), which iOS
/// runs in the app's process; the intent can't reach `OperationCenter` (ZeigDesign imports
/// this module, not the other way round), so the center hands its actions over here.
/// In the extension, and in an app launched only to run the intent, they're `nil`: there are
/// no jobs to act on then.
@MainActor
public enum ArchiveActivityActions {
    /// Stops every running job.
    public static var stop: (() -> Void)?
}
