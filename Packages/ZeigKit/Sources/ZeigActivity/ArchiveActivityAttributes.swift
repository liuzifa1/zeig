#if os(iOS) && canImport(ActivityKit)
import ActivityKit
import Foundation
import ZeigCore

/// The Live Activity for compressing and extracting: one activity for every job at once, in
/// the Dynamic Island and on the Lock Screen. The app starts, updates and ends it
/// (`OperationCenter`, in ZeigDesign); the widget extension (`Widgets/`) draws it. Its state
/// is `OperationActivityState`, so what it shows is decided (and tested) in ZeigCore.
public struct ArchiveActivityAttributes: ActivityAttributes {
    public typealias ContentState = OperationActivityState

    public init() {}

    /// Where tapping the activity goes: the app's progress sheet.
    public static let url = URL(string: "zeig://operations")!
}
#endif
