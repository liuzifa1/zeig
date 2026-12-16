import SwiftUI
import ZeigCore
#if canImport(UIKit)
import UIKit
#endif

/// The top bar's Now Playing button, there while the player has something loaded (playing or
/// paused). A tap opens the player (`AudioPlayerView`) again after it was minimized; a long press
/// offers play or pause, next, and stop. The waveform moves while music plays.
public struct NowPlayingButton: View {
    @Environment(AudioPlayer.self) private var player

    public init() {}

    public var body: some View {
        Menu {
            Section(player.title) {
                Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                    player.togglePlayPause()
                }
                if player.queue?.hasNext == true {
                    Button("Next", systemImage: "forward.fill") { player.next() }
                }
            }
            Button("Stop", systemImage: "stop.fill", role: .destructive) { player.stop() }
        } label: {
            Label("Now Playing", systemImage: "waveform")
                .symbolEffect(.variableColor.iterative, isActive: player.isPlaying)
        } primaryAction: {
            player.isShowingPlayer = true
        }
        // Blue, like the progress ring beside it: both say something is going on. The bar
        // takes its items' color from the tint; a foreground style on the label is ignored.
        .tint(.blue)
        .accessibilityLabel("Now Playing")
        .accessibilityValue(player.title)
        .accessibilityHint("Opens the player")
    }
}

/// The file's embedded cover, or a note on a soft square when it has none.
struct CoverArt: View {
    let size: CGFloat
    let cornerRadius: CGFloat
    @Environment(AudioPlayer.self) private var player

    var body: some View {
        Group {
            if let image = coverImage {
                image.resizable().scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.fill.tertiary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .accessibilityHidden(true)
    }

    private var coverImage: Image? {
        #if canImport(UIKit)
        if let data = player.artwork, let image = UIImage(data: data) { return Image(uiImage: image) }
        #endif
        return nil
    }
}

/// The full player, a medium sheet (it never grows: the folder's songs scroll inside it): the
/// cover with the file's facts beside it, where the song is, the controls, and the rest of the
/// folder to tap through. × stops playing and closes it; the minimize button (or swiping the
/// sheet down) leaves it playing, with the top bar's Now Playing button to come back.
public struct AudioPlayerView: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(\.fontTheme) private var fonts
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 20) {
                        details
                        PlaybackScrubber()
                        controls
                    }
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                if let queue = player.queue {
                    Section {
                        ForEach(Array(queue.tracks.enumerated()), id: \.offset) { index, url in
                            track(url, index: index, isCurrent: index == queue.index)
                        }
                    } header: {
                        Text(player.folderName)
                    }
                }
            }
            .navigationTitle("Now Playing")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Stop", systemImage: "xmark") { player.stop() }
                        .accessibilityLabel("Stop and close")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Minimize", systemImage: "chevron.down") { dismiss() }
                        .accessibilityLabel("Minimize player")
                }
            }
        }
        .presentationDetents([.medium])
        .onChange(of: player.isActive) { _, active in if !active { dismiss() } }
    }

    /// The cover on the left, what the file is on the right.
    private var details: some View {
        HStack(alignment: .top, spacing: 16) {
            CoverArt(size: 112, cornerRadius: 14)
            VStack(alignment: .leading, spacing: 4) {
                Text(player.title)
                    .font(fonts.font(.fileName, .headline))
                    .lineLimit(3)
                if let queue = player.queue {
                    Text("\(queue.position) · \(player.folderName)")
                        .font(fonts.font(.subtitle, .subheadline))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let info = player.info {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(info.kind) audio · \(info.size.formatted(.byteCount(style: .file)))")
                        if player.duration > 0 {
                            Text([Self.time(player.duration), info.bitRate.map(Self.bitRate)].compactMap { $0 }.joined(separator: " · "))
                        }
                        if let modified = info.modified {
                            Text("Modified \(modified.formatted(date: .abbreviated, time: .shortened))")
                        }
                    }
                    .font(fonts.font(.subtitle, .caption))
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var controls: some View {
        HStack(spacing: 44) {
            Button("Previous", systemImage: "backward.fill") { player.previous() }
            Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                player.togglePlayPause()
            }
            .font(.system(size: 40))
            .contentTransition(.symbolEffect(.replace))
            Button("Next", systemImage: "forward.fill") { player.next() }
                .disabled(player.queue?.hasNext != true)
        }
        .font(.title)
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private func track(_ url: URL, index: Int, isCurrent: Bool) -> some View {
        HStack {
            Text(url.deletingPathExtension().lastPathComponent)
                .font(fonts.font(.fileName))
                .fontWeight(isCurrent ? .semibold : nil)
                .lineLimit(1)
            Spacer()
            if isCurrent {
                Image(systemName: player.isPlaying ? "speaker.wave.2.fill" : "speaker.fill")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(player.isPlaying ? "Playing" : "Paused")
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { player.jump(to: index) }
        .accessibilityAddTraits(.isButton)
    }

    /// "3:07".
    static func time(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "0:00" }
        return Duration.seconds(seconds.rounded(.down)).formatted(.time(pattern: .minuteSecond))
    }

    /// "128 kbps".
    static func bitRate(_ bitsPerSecond: Double) -> String {
        String(localized: "\(Int((bitsPerSecond / 1000).rounded())) kbps")
    }
}

/// Where the song is: a plain bar with no knob, like Music's. Dragging anywhere on it moves the
/// position, and the bar grows thicker while it's held so the finger can see it.
struct PlaybackScrubber: View {
    @Environment(AudioPlayer.self) private var player
    /// Where the finger is, as a position in seconds, while dragging.
    @State private var scrubbing: Double?

    private var shown: Double { scrubbing ?? player.elapsed }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geometry in
                let fraction = player.duration > 0 ? min(max(shown / player.duration, 0), 1) : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.15))
                    Capsule().fill(Color.primary.opacity(scrubbing == nil ? 0.55 : 0.8))
                        .frame(width: geometry.size.width * fraction)
                }
                .frame(height: scrubbing == nil ? 6 : 14)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            guard player.duration > 0 else { return }
                            let x = min(max(drag.location.x / geometry.size.width, 0), 1)
                            scrubbing = x * player.duration
                        }
                        .onEnded { _ in
                            if let scrubbing { player.seek(to: scrubbing) }
                            scrubbing = nil
                        }
                )
            }
            .frame(height: 28)
            .animation(.snappy(duration: 0.2), value: scrubbing == nil)
            HStack {
                Text(AudioPlayerView.time(shown))
                Spacer()
                Text("-" + AudioPlayerView.time(max(player.duration - shown, 0)))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Position")
        .accessibilityValue("\(AudioPlayerView.time(player.elapsed)) of \(AudioPlayerView.time(player.duration))")
        .accessibilityAdjustableAction { direction in
            let step: Double = direction == .increment ? 10 : -10
            player.seek(to: min(max(player.elapsed + step, 0), player.duration))
        }
    }
}
