import Foundation
import Testing
@testable import ZeigCore

@Suite struct PlayQueueTests {
    let folder = URL(filePath: "/library/Music", directoryHint: .isDirectory)
    var files: [URL] {
        ["Intro.m4a", "cover.jpg", "Notes.txt", "Song.MP3", "Live.flac", "album.zip", "Demo.ogg"]
            .map { folder.appending(path: $0) }
    }

    @Test func onlyPlayableAudioInListOrder() throws {
        let queue = try #require(PlayQueue(files))
        #expect(queue.tracks.map(\.lastPathComponent) == ["Intro.m4a", "Song.MP3", "Live.flac"],
                "pictures, text, archives and formats the system can't play are skipped")
        #expect(queue.index == 0)
    }

    @Test func startsAtTheTappedSong() throws {
        let queue = try #require(PlayQueue(files, startingAt: folder.appending(path: "Song.MP3")))
        #expect(queue.current.lastPathComponent == "Song.MP3")
        #expect(queue.position == "2 of 3")
        #expect(queue.hasNext && queue.hasPrevious)
    }

    @Test func startsAtTheFirstWhenTheStartIsNotAudio() throws {
        let queue = try #require(PlayQueue(files, startingAt: folder.appending(path: "cover.jpg")))
        #expect(queue.index == 0)
    }

    @Test func noQueueWithoutAudio() {
        #expect(PlayQueue([folder.appending(path: "a.txt"), folder.appending(path: "b.zip")]) == nil)
        #expect(PlayQueue([]) == nil)
    }

    @Test func nextStopsAtTheEnd() throws {
        var queue = try #require(PlayQueue(files, startingAt: folder.appending(path: "Live.flac")))
        let moved = queue.next()
        #expect(!moved, "no song after the last")
        #expect(queue.current.lastPathComponent == "Live.flac", "stays on the last song")
    }

    @Test func previousAndJump() throws {
        var queue = try #require(PlayQueue(files))
        let wentBack = queue.previous()
        #expect(!wentBack)
        queue.jump(to: 2)
        #expect(queue.current.lastPathComponent == "Live.flac")
        queue.jump(to: 9)
        #expect(queue.index == 2, "out of range jumps are ignored")
        let wentBackAgain = queue.previous()
        #expect(wentBackAgain)
        #expect(queue.current.lastPathComponent == "Song.MP3")
    }

    @Test func backRestartsASongThatIsUnderway() throws {
        let queue = try #require(PlayQueue(files, startingAt: folder.appending(path: "Song.MP3")))
        #expect(queue.previousRestarts(elapsed: 10), "a few seconds in, back starts the song again")
        #expect(!queue.previousRestarts(elapsed: 1), "near its start, back goes to the previous song")
        let first = try #require(PlayQueue(files))
        #expect(first.previousRestarts(elapsed: 0), "the first song has nothing before it")
    }
}

@Suite struct PlayQueueOggTests {
    let folder = URL(filePath: "/library/Music", directoryHint: .isDirectory)

    @Test func oggNeedsTheSystemsWord() throws {
        let urls = ["Adagio.ogg", "Moon.opus", "Song.mp3"].map { folder.appending(path: $0) }
        let plain = try #require(PlayQueue(urls))
        #expect(plain.tracks.map(\.lastPathComponent) == ["Song.mp3"], "Ogg isn't assumed playable")
        let withOgg = try #require(PlayQueue(urls, startingAt: urls[1], isPlayable: {
            PlayQueue.isAudio($0) || PlayQueue.oggExtensions.contains($0.pathExtension)
        }))
        #expect(withOgg.tracks.count == 3)
        #expect(withOgg.current.lastPathComponent == "Moon.opus")
    }

    /// A first Ogg page: the 27-byte header, a one-segment table, then the codec's first packet.
    private func oggPage(_ packet: [UInt8]) -> Data {
        var page = Array("OggS".utf8) + [0, 2] + Array(repeating: 0, count: 20)
        page.append(1)                      // one segment
        page.append(UInt8(packet.count))    // its length
        return Data(page + packet + Array(repeating: 0, count: 20))
    }

    @Test func readsTheCodecInside() {
        #expect(PlayQueue.oggCodec(header: oggPage([0x01] + Array("vorbis".utf8))) == "vorb")
        #expect(PlayQueue.oggCodec(header: oggPage(Array("OpusHead".utf8))) == "opus")
        #expect(PlayQueue.oggCodec(header: oggPage([0x7F] + Array("FLAC".utf8))) == "flac")
        #expect(PlayQueue.oggCodec(header: oggPage(Array("Speex   ".utf8))) == nil, "a codec the player doesn't know")
    }

    @Test func notOggIsNoCodec() {
        #expect(PlayQueue.oggCodec(header: Data("ID3\u{4}OpusHead".utf8)) == nil)
        #expect(PlayQueue.oggCodec(header: Data()) == nil)
        #expect(PlayQueue.oggCodec(header: Data("OggS".utf8)) == nil, "cut short")
        var cut = [UInt8](oggPage(Array("OpusHead".utf8)).prefix(27))
        cut.append(200)  // a segment table longer than the bytes there
        #expect(PlayQueue.oggCodec(header: Data(cut)) == nil)
    }
}
