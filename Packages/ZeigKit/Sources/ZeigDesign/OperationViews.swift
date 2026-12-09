import SwiftUI
import ZeigCore

/// A ring that fills as a job goes, with a symbol in the middle: the job's kind while it
/// runs, ✓ when done, ! when failed. Like Safari's downloads button.
public struct OperationRing: View {
    let fraction: Double?
    let state: OperationSnapshot.State
    let kind: OperationKind
    var lineWidth: CGFloat = 2.5
    var symbolSize: CGFloat = 8

    public init(fraction: Double?, state: OperationSnapshot.State, kind: OperationKind, lineWidth: CGFloat = 2.5, symbolSize: CGFloat = 8) {
        self.fraction = fraction
        self.state = state
        self.kind = kind
        self.lineWidth = lineWidth
        self.symbolSize = symbolSize
    }

    public var body: some View {
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.3), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: trim)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: trim)
            Image(systemName: symbol)
                .font(.system(size: symbolSize, weight: .bold))
                .foregroundStyle(tint)
                .contentTransition(.symbolEffect(.replace))
        }
    }

    private var trim: Double {
        switch state {
        case .running: fraction.map { max(0.03, $0) } ?? 0.03
        case .done, .failed: 1
        case .cancelled: 0
        }
    }

    private var symbol: String {
        switch state {
        case .running: kind.symbol
        case .done: "checkmark"
        case .failed: "exclamationmark"
        case .cancelled: "xmark"
        }
    }

    private var tint: AnyShapeStyle {
        switch state {
        case .failed: AnyShapeStyle(.orange)
        case .cancelled: AnyShapeStyle(.secondary)
        default: AnyShapeStyle(.tint)
        }
    }
}

/// The top bar's progress ring: every job as one (`OperationCenter.summary`). Tap for the
/// progress sheet.
public struct OperationsButton: View {
    private let center = OperationCenter.shared
    /// What the ring last showed. The jobs can be gone a moment before the button is (it leaves
    /// once no sheet covers the bar): it keeps showing how they ended while it goes.
    @State private var last: OperationActivityState?

    public init() {}

    public var body: some View {
        Button {
            center.isShowingSheet = true
        } label: {
            if let summary = center.summary ?? last {
                OperationRing(fraction: summary.fraction, state: summary.state, kind: summary.kind)
                    .frame(width: 19, height: 19)
            }
        }
        .accessibilityLabel("Progress")
        .accessibilityValue(accessibilityValue)
        .onChange(of: center.summary, initial: true) { _, summary in
            if let summary { last = summary }
        }
    }

    private var accessibilityValue: String {
        guard let summary = center.summary ?? last else { return "" }
        switch summary.state {
        case .running:
            let percent = (summary.fraction ?? 0).formatted(.percent.precision(.fractionLength(0)))
            return String(localized: "\(summary.kind.verb), \(percent)", comment: "Progress ring's spoken value: Compressing, 40%")
        case .done: return String(localized: "Done")
        case .failed: return String(localized: "Failed")
        case .cancelled: return String(localized: "Stopped")
        }
    }
}

/// The progress sheet, at half height: each job with its progress, bytes, speed and time
/// left, a stop button while it runs and Show once it's done. `show` goes to what a job made.
public struct OperationsSheet: View {
    let show: (URL) -> Void
    private let center = OperationCenter.shared
    @Environment(\.dismiss) private var dismiss

    public init(show: @escaping (URL) -> Void) {
        self.show = show
    }

    public var body: some View {
        NavigationStack {
            List {
                ForEach(center.jobs.reversed()) { job in
                    OperationRow(job: job) { url in
                        dismiss()
                        show(url)
                    }
                }
            }
            .overlay {
                if center.jobs.isEmpty {
                    ContentUnavailableView("Nothing in progress", systemImage: "checkmark.circle")
                }
            }
            .animation(.default, value: center.jobs.map(\.id))
            .navigationTitle("Progress")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .accessibilityLabel("Close")
                }
            }
        }
    }
}

private struct OperationRow: View {
    let job: OperationJob
    let show: (URL) -> Void
    @Environment(\.fontTheme) private var fonts

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            OperationRing(fraction: job.fraction, state: job.state, kind: job.kind, lineWidth: 3, symbolSize: 12)
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 5) {
                Text(job.name)
                    .font(fonts.font(.fileName, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if job.state == .running {
                    ProgressView(value: job.fraction ?? 0)
                }
                Text(detail)
                    .font(fonts.font(.subtitle))
                    .foregroundStyle(job.state == .failed ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            trailingButton
        }
        .padding(.vertical, 4)
        .animation(.snappy, value: job.state)
    }

    @ViewBuilder
    private var trailingButton: some View {
        switch job.state {
        case .running:
            Button("Stop", systemImage: "stop.circle.fill") { job.cancel() }
                .labelStyle(.iconOnly)
                .font(.title2)
                .foregroundStyle(.secondary)
                .buttonStyle(.borderless)
                .disabled(job.isCancelling)
                .accessibilityLabel(job.kind.stopLabel)
        case .done:
            if let result = job.result {
                Button("Show", systemImage: "magnifyingglass.circle.fill") { show(result) }
                    .labelStyle(.iconOnly)
                    .font(.title2)
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Show \(result.lastPathComponent)")
            }
        case .failed, .cancelled:
            EmptyView()
        }
    }

    private var detail: String {
        switch job.state {
        case .running:
            if job.isCancelling { return String(localized: "Stopping…") }
            guard job.total > 0 else { return String(localized: "\(job.kind.verb)…") }
            var parts = [String(localized: "\(job.completed.formattedByteCount) of \(job.total.formattedByteCount)", comment: "Bytes done of the total: 2 MB of 10 MB")]
            if let speed = job.bytesPerSecond, speed > 0 {
                parts.append(String(localized: "\(UInt64(speed).formattedByteCount)/s", comment: "Speed: 2 MB/s"))
            }
            if let left = job.secondsLeft {
                parts.append(String(localized: "\(duration(left)) left", comment: "Time left: 1 min, 5 sec left"))
            }
            return parts.joined(separator: " · ")
        case .done:
            let seconds = (job.ended ?? .now).timeIntervalSince(job.started)
            return job.total > 0
                ? String(localized: "Done · \(job.total.formattedByteCount) in \(duration(seconds))", comment: "Done · 10 MB in 3 sec")
                : String(localized: "Done · \(duration(seconds))")
        case .failed:
            return job.message ?? String(localized: "Failed")
        case .cancelled:
            return String(localized: "Stopped")
        }
    }

    private func duration(_ seconds: Double) -> String {
        Duration.seconds(max(1, seconds.rounded(.up)))
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2))
    }
}
