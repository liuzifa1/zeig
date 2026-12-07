import AudioToolbox
import AVFoundation
import MediaPlayer
import Observation
import ZeigCore
#if canImport(UIKit)
import UIKit
#endif

/// What the full player shows beside the cover: the file's facts.
public struct TrackInfo: Equatable, Sendable {
    public var kind: String
    public var size: UInt64
    public var modified: Date?
    /// Average bits per second, once the duration is known.
    public var bitRate: Double?
}

/// Plays a folder's audio files one after another (`PlayQueue`), on in the background and with
/// the Lock Screen's and Control Center's controls, like a music app.
///
/// One for the app (`shared`), handed to the screens through the environment: the player sheet
/// (`AudioPlayerView`) shows it, and every screen's top bar has a Now Playing button
/// (`NowPlayingButton`) to reopen it. Background play
/// is why the app declares the `audio` background mode (the console's picture in picture uses
/// it too).
@MainActor
@Observable
public final class AudioPlayer {
    public static let shared = AudioPlayer()

    /// What's playing; `nil` when nothing is (no Now Playing button then).
    public private(set) var queue: PlayQueue?
    public private(set) var isPlaying = false
    public private(set) var elapsed: Double = 0
    public private(set) var duration: Double = 0
    /// The full player is up.
    public var isShowingPlayer = false {
        didSet { if isShowingPlayer { noteUse() } }
    }
    /// The current file's facts, for the full player.
    public private(set) var info: TrackInfo?
    /// The cover embedded in the file, if it has one.
    public private(set) var artwork: Data?

    /// A queue is loaded, playing or paused.
    public var isActive: Bool { queue != nil }
    public var title: String { queue.map { Self.title(of: $0.current) } ?? "" }
    /// Where the songs are from: their folder, or the name `play(_:from:temporaryFolder:)` was
    /// given (an archive's, whose songs sit in a temporary folder).
    public var folderName: String {
        source ?? queue?.current.deletingLastPathComponent().lastPathComponent ?? ""
    }

    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var hasRemoteCommands = false
    @ObservationIgnored private var idle = PlayerIdleRule()
    @ObservationIgnored private var idleTask: Task<Void, Never>?
    private var source: String?
    /// A temporary copy the queue plays from (a song opened inside an archive), removed when
    /// the player moves on to another queue or stops.
    @ObservationIgnored private var temporaryFolder: URL?

    private init() {
        player.actionAtItemEnd = .pause
        // Also called when playback starts or stops (interruptions, the route changing), so
        // the play button follows what the player really does.
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 2), queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.tick(time.seconds) }
        }
    }

    // MARK: Controls

    /// Starts `queue` from its current track and shows the player (a medium sheet, which can be
    /// minimized to the top bar's Now Playing button). `source` names where the songs are from
    /// when their folder's name means nothing, and the player owns `temporaryFolder` from now on.
    public func play(_ queue: PlayQueue, from source: String? = nil, temporaryFolder: URL? = nil) {
        let previousCopy = self.temporaryFolder
        self.queue = queue
        self.source = source
        self.temporaryFolder = temporaryFolder
        isShowingPlayer = true
        idle.used()
        activateSession()
        registerRemoteCommands()
        ZeigLog.info("player", "playing \(queue.position)")
        load(start: true)
        // Only once the player let go of it: a file vanishing under the playing item would
        // count as a failed track.
        if let previousCopy, previousCopy != temporaryFolder {
            try? FileManager.default.removeItem(at: previousCopy)
        }
    }

    public func togglePlayPause() {
        isPlaying ? pause() : resume()
    }

    public func resume() {
        guard queue != nil else { return }
        noteUse()
        activateSession()
        player.play()
        setPlaying(true)
    }

    public func pause() {
        noteUse()
        player.pause()
        setPlaying(false)
    }

    public func next() {
        guard var queue, queue.next() else { return }
        noteUse()
        self.queue = queue
        load(start: true)
    }

    /// Back to the song's start, or to the previous song near its start.
    public func previous() {
        guard var queue else { return }
        noteUse()
        if queue.previousRestarts(elapsed: elapsed) {
            seek(to: 0)
        } else {
            queue.previous()
            self.queue = queue
            load(start: isPlaying)
        }
    }

    public func jump(to track: Int) {
        guard var queue else { return }
        noteUse()
        queue.jump(to: track)
        self.queue = queue
        load(start: true)
    }

    public func seek(to seconds: Double) {
        noteUse()
        elapsed = seconds
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        updateNowPlaying()
    }

    /// Stops and forgets the queue: the Now Playing button goes away.
    public func stop() {
        loadTask?.cancel()
        idleTask?.cancel()
        player.pause()
        player.replaceCurrentItem(with: nil)
        removeEndObservers()
        queue = nil
        source = nil
        removeTemporaryFolder()
        isPlaying = false
        isShowingPlayer = false
        elapsed = 0
        duration = 0
        info = nil
        artwork = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        deactivateSession()
        ZeigLog.info("player", "stopped")
    }

    private func removeTemporaryFolder() {
        guard let folder = temporaryFolder else { return }
        temporaryFolder = nil
        try? FileManager.default.removeItem(at: folder)
    }

    // MARK: Going away on its own

    /// The person touched the player: it stays.
    public func noteUse() {
        idle.used()
        scheduleIdle()
    }

    /// Quick Look showed another file. After `PlayerIdleRule.previewLimit` of them with
    /// nothing playing, the player goes away.
    public func notePreview() {
        guard queue != nil, idle.previewed(isPlaying: isPlaying) else { return }
        ZeigLog.info("player", "hidden after \(PlayerIdleRule.previewLimit) other previews")
        stop()
    }

    private func setPlaying(_ playing: Bool) {
        isPlaying = playing
        updateNowPlaying()
        scheduleIdle()
    }

    /// While nothing plays, the player goes away after `PlayerIdleRule.idleTimeout` unused.
    private func scheduleIdle() {
        idleTask?.cancel()
        guard queue != nil, idle.idles(isPlaying: isPlaying) else { return }
        idleTask = Task { [weak self] in
            try? await Task.sleep(for: PlayerIdleRule.idleTimeout)
            guard !Task.isCancelled, let self, !self.isPlaying, !self.isShowingPlayer else { return }
            ZeigLog.info("player", "hidden after being unused")
            self.stop()
        }
    }

    // MARK: Loading

    private func load(start: Bool) {
        guard let url = queue?.current else { return }
        loadTask?.cancel()
        removeEndObservers()
        let item = AVPlayerItem(url: url)
        let center = NotificationCenter.default
        endObservers = [
            center.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.finishedTrack() }
            },
            center.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.failedTrack() }
            },
        ]
        player.replaceCurrentItem(with: item)
        elapsed = 0
        duration = 0
        artwork = nil
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        info = TrackInfo(
            kind: url.pathExtension.uppercased(),
            size: UInt64(values?.fileSize ?? 0),
            modified: values?.contentModificationDate
        )
        if start { player.play() }
        setPlaying(start)
        let asset = item.asset
        loadTask = Task { [weak self] in
            do {
                let (playable, length, metadata) = try await asset.load(.isPlayable, .duration, .commonMetadata)
                guard !Task.isCancelled, let self else { return }
                guard playable else { return self.failedTrack() }
                self.duration = length.seconds.isFinite ? length.seconds : 0
                if let size = self.info?.size, self.duration > 0 {
                    self.info?.bitRate = Double(size) * 8 / self.duration
                }
                if let cover = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: .commonIdentifierArtwork).first {
                    let data = try? await cover.load(.dataValue)
                    guard !Task.isCancelled else { return }
                    self.artwork = data
                }
                self.updateNowPlaying()
            } catch {
                guard !Task.isCancelled else { return }
                self?.failedTrack()
            }
        }
    }

    private func finishedTrack() {
        guard var queue else { return }
        if queue.next() {
            self.queue = queue
            load(start: true)
        } else {
            // The end of the folder: stay on the last song, paused at its start.
            player.seek(to: .zero)
            elapsed = 0
            setPlaying(false)
        }
    }

    private func failedTrack() {
        ZeigLog.warning("player", "can't play \(queue?.current.lastPathComponent ?? "the file")")
        if queue?.hasNext == true { next() } else { stop() }
    }

    private func removeEndObservers() {
        for observer in endObservers { NotificationCenter.default.removeObserver(observer) }
        endObservers = []
    }

    private func tick(_ seconds: Double) {
        guard queue != nil else { return }
        if seconds.isFinite { elapsed = seconds }
        let playing = player.timeControlStatus != .paused
        if playing != isPlaying { setPlaying(playing) }
    }

    // MARK: The system's controls

    private func updateNowPlaying() {
        guard queue != nil else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyAlbumTitle: folderName,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyPlaybackQueueIndex: queue?.index ?? 0,
            MPNowPlayingInfoPropertyPlaybackQueueCount: queue?.tracks.count ?? 0,
        ]
        #if canImport(UIKit)
        if let artwork, let cover = Self.nowPlayingArtwork(artwork) {
            info[MPMediaItemPropertyArtwork] = cover
        }
        #endif
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        let commands = MPRemoteCommandCenter.shared()
        commands.nextTrackCommand.isEnabled = queue?.hasNext == true
        commands.previousTrackCommand.isEnabled = true
    }

    /// Lock Screen, Control Center, headphones. Registered on the first play, so the app
    /// doesn't take over the controls before it plays anything.
    private func registerRemoteCommands() {
        guard !hasRemoteCommands else { return }
        hasRemoteCommands = true
        let commands = MPRemoteCommandCenter.shared()
        func handle(_ command: MPRemoteCommand, _ action: @escaping @MainActor (AudioPlayer) -> Void) {
            command.addTarget { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.queue != nil else { return .noActionableNowPlayingItem }
                    action(self)
                    return .success
                }
            }
        }
        handle(commands.playCommand) { $0.resume() }
        handle(commands.pauseCommand) { $0.pause() }
        handle(commands.togglePlayPauseCommand) { $0.togglePlayPause() }
        handle(commands.nextTrackCommand) { $0.next() }
        handle(commands.previousTrackCommand) { $0.previous() }
        commands.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let position = (event as? MPChangePlaybackPositionCommandEvent)?.positionTime else { return .commandFailed }
            return MainActor.assumeIsolated {
                guard let self, self.queue != nil else { return .noActionableNowPlayingItem }
                self.seek(to: position)
                return .success
            }
        }
    }

    // MARK: Audio session

    private func activateSession() {
        #if os(iOS)
        do {
            // Not mixable: a mixable session gets no Lock Screen controls. (The console's
            // picture in picture sets a mixable one; this replaces it while music plays.)
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            ZeigLog.warning("player", "audio session: \(error.localizedDescription)")
        }
        #endif
    }

    private func deactivateSession() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        // Back to the console's mixable session, so its picture in picture doesn't stop other
        // apps' music; it keeps the session active while its window is up.
        try? session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        if !ConsolePictureInPicture.shared.state.showsOn {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
        #endif
    }

    #if canImport(UIKit)
    /// Outside the main actor: MediaPlayer asks for the image on its own queue, and a closure
    /// made inside this class would be main-actor isolated and crash there (Swift 6's check).
    nonisolated private static func nowPlayingArtwork(_ data: Data) -> MPMediaItemArtwork? {
        guard let image = UIImage(data: data) else { return nil }
        return MPMediaItemArtwork(boundsSize: image.size) { @Sendable _ in image }
    }
    #endif

    /// Whether the player takes this file: the formats every system plays, and Ogg where this
    /// system decodes the codec inside (iOS plays Ogg Opus but not Ogg Vorbis). Others open in
    /// Quick Look. Reads the first few hundred bytes of Ogg files, nothing of the others.
    nonisolated public static func canPlay(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        if PlayQueue.audioExtensions.contains(ext) { return true }
        guard PlayQueue.oggExtensions.contains(ext), playsOgg,
              let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard let header = try? handle.read(upToCount: PlayQueue.oggHeaderLength),
              let codec = PlayQueue.oggCodec(header: header) else { return false }
        return decodes(codec)
    }

    /// Asked once: the formats the system's player opens don't change while the app runs.
    nonisolated private static let playsOgg: Bool = {
        AVURLAsset.audiovisualTypes().contains { $0.rawValue == "org.xiph.ogg-audio" }
    }()

    /// Whether Core Audio has a decoder for the four-character format ID ("vorb", "opus").
    nonisolated private static func decodes(_ codec: String) -> Bool {
        var format = codec.utf8.reduce(AudioFormatID(0)) { $0 << 8 | AudioFormatID($1) }
        var size: UInt32 = 0
        let status = AudioFormatGetPropertyInfo(kAudioFormatProperty_Decoders,
                                                UInt32(MemoryLayout<AudioFormatID>.size), &format, &size)
        return status == noErr && size > 0
    }

    /// The name people see: the file's, without its extension.
    static func title(of url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
    }
}
