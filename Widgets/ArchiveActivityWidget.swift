import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit
import ZeigActivity
import ZeigCore

/// Compressing and extracting in the Dynamic Island and on the Lock Screen, laid out like
/// Safari's downloads: the app's icon, what's happening ("Compressing “Photos.zip”") over the
/// bytes done, and a ring that fills with a stop button in it. Every running job counts as one
/// (`OperationActivityState`). A tap elsewhere opens the app's progress sheet. Numbers the app
/// stopped updating (iOS suspended it in the background) go stale: the job is paused until
/// the app is back.
struct ArchiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ArchiveActivityAttributes.self) { context in
            LockScreenView(state: context.state, isStale: context.isStale)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .activityBackgroundTint(nil)
                .widgetURL(ArchiveActivityAttributes.url)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                // The icon and the ring centered in the island's height, beside the camera; the
                // words between them, below the camera so they don't run into it.
                DynamicIslandExpandedRegion(.leading) {
                    AppIcon(size: 50)
                        .frame(maxHeight: .infinity)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RingControl(state: state, lineWidth: 3.5, stopSize: 16)
                        .frame(width: 46, height: 46)
                        .frame(maxHeight: .infinity)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Labels(state: state, isStale: context.isStale, showsTimeLeft: false)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                AppIcon(size: 22)
            } compactTrailing: {
                Ring(state: state, lineWidth: 2.5)
                    .frame(width: 18, height: 18)
            } minimal: {
                Ring(state: state, lineWidth: 2.5)
                    .frame(width: 18, height: 18)
            }
            .widgetURL(ArchiveActivityAttributes.url)
            .keylineTint(.white)
        }
    }
}

private struct LockScreenView: View {
    let state: OperationActivityState
    let isStale: Bool

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(size: 46)
            Labels(state: state, isStale: isStale, showsTimeLeft: true)
            Spacer(minLength: 8)
            RingControl(state: state, lineWidth: 3.5, stopSize: 15)
                .frame(width: 42, height: 42)
        }
    }
}

/// The app's icon (a picture of it: an extension can't draw the app's own), rounded like on
/// the Home Screen.
private struct AppIcon: View {
    let size: CGFloat

    var body: some View {
        Image("ZeigIcon")
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// What's happening, and how far it's got.
private struct Labels: View {
    let state: OperationActivityState
    let isStale: Bool
    let showsTimeLeft: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(headline(state))
                .font(.headline)
                .lineLimit(1)
            Text(detail(state, isStale: isStale, showsTimeLeft: showsTimeLeft))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(state.state == .failed ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                .lineLimit(1)
                .contentTransition(.numericText())
        }
    }
}

/// The ring with what you can do in it: a stop square while it runs (it stops every job),
/// then how it ended.
private struct RingControl: View {
    let state: OperationActivityState
    let lineWidth: CGFloat
    let stopSize: CGFloat

    var body: some View {
        ZStack {
            Ring(state: state, lineWidth: lineWidth)
            switch state.state {
            case .running:
                Button(intent: StopArchiveJobsIntent()) {
                    RoundedRectangle(cornerRadius: stopSize * 0.28, style: .continuous)
                        .fill(.primary)
                        .frame(width: stopSize, height: stopSize)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.kind.stopLabel)
            case .done, .failed, .cancelled:
                Image(systemName: endSymbol(state))
                    .font(.system(size: stopSize, weight: .bold))
                    .foregroundStyle(ringColor(state))
            }
        }
    }
}

private struct Ring: View {
    let state: OperationActivityState
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(.primary.opacity(0.22), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: trim)
                .stroke(ringColor(state), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }

    private var trim: Double {
        switch state.state {
        case .running: max(0.02, state.fraction ?? 0)
        case .done, .failed: 1
        case .cancelled: 0
        }
    }
}

private func endSymbol(_ state: OperationActivityState) -> String {
    switch state.state {
    case .running: state.kind.symbol
    case .done: "checkmark"
    case .failed: "exclamationmark"
    case .cancelled: "xmark"
    }
}

private func ringColor(_ state: OperationActivityState) -> Color {
    state.state == .failed ? .orange : .primary
}

/// “Compressing “Photos.zip””, or just the name once it has ended.
private func headline(_ state: OperationActivityState) -> String {
    // "3 items" isn't a file name: no quotes.
    let name = state.count == 1 ? String(localized: "“\(state.title)”", comment: "A file name in quotes") : state.title
    return state.state == .running ? state.kind.doing(name) : name
}

private func detail(_ state: OperationActivityState, isStale: Bool, showsTimeLeft: Bool) -> String {
    switch state.state {
    case .running:
        if isStale { return String(localized: "Paused · open Zeig!") }
        guard state.total > 0 else { return String(localized: "Starting…") }
        var text = "\(bytes(state.completed)) / \(bytes(state.total))"
        if showsTimeLeft, let left = state.secondsLeft {
            let time = Duration.seconds(max(1, left)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2))
            text += " · " + String(localized: "\(time) left", comment: "Time left: 1 min, 5 sec left")
        }
        return text
    case .done:
        return state.total > 0 ? String(localized: "Done · \(bytes(state.total))") : String(localized: "Done")
    case .failed:
        return String(localized: "Failed · open Zeig! for details")
    case .cancelled:
        return String(localized: "Stopped")
    }
}

private func bytes(_ count: UInt64) -> String {
    ByteCountFormatter.string(fromByteCount: Int64(clamping: count), countStyle: .file)
}
