import AVFoundation
import Foundation
import Testing
@testable import ZeigBackends
import ZeigCore

/// The sample files a fresh install gets (`App/Samples`, made by `Samples/make-samples.sh`) are
/// what new users and App Review try first: every archive must open and test cleanly with the
/// engines the app uses, and the locked one only with the password the Read Me gives.
@Suite struct SampleFileTests {
    static let samples = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // ZeigBackendsTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // ZeigKit
        .deletingLastPathComponent()  // Packages
        .deletingLastPathComponent()  // the repository
        .appendingPathComponent("App/Samples", isDirectory: true)

    let service = ArchiveService(settings: RoutingSettings(rarsEnabled: true))

    static var files: [URL] {
        (try? FileManager.default.contentsOfDirectory(at: samples, includingPropertiesForKeys: nil)) ?? []
    }

    @Test func theSetIsThere() {
        let names = Set(Self.files.map(\.lastPathComponent))
        #expect(names.contains("Read Me.txt"))
        #expect(names.contains("Password_zeig.zip"))
        #expect(Self.files.contains { PlayQueue.isAudio($0) || PlayQueue.oggExtensions.contains($0.pathExtension.lowercased()) },
                "there's music for the player (the reason for background audio)")
    }

    /// Any archive in the set, now or later: it opens and tests, with the Read Me's password
    /// if it's locked.
    @Test func everyArchiveOpensAndTests() async throws {
        let archives = Self.files.filter { FormatDetector.format(forName: $0.lastPathComponent) != nil }
        #expect(!archives.isEmpty)
        for url in archives {
            let listing = try await service.open(url)
            #expect(!listing.entries.isEmpty, "\(url.lastPathComponent) is empty")
            let locked = listing.entries.contains { $0.isEncrypted }
            try await service.test(listing, password: locked ? "zeig" : nil)
        }
    }

    @Test func lockedNeedsTheReadMePassword() async throws {
        let listing = try await service.open(Self.samples.appendingPathComponent("Password_zeig.zip"))
        #expect(listing.entries.allSatisfy { $0.isEncrypted })
        await #expect(throws: ArchiveError.wrongPassword) { try await service.test(listing, password: "nope") }
        try await service.test(listing, password: "zeig")
        let readMe = try String(contentsOf: Self.samples.appendingPathComponent("Read Me.txt"), encoding: .utf8)
        #expect(readMe.contains("The password is: zeig"))
    }

    /// The player only takes what the system plays: every sample song must load.
    @Test func everySongPlays() async throws {
        let songs = Self.files.filter { PlayQueue.isAudio($0) || PlayQueue.oggExtensions.contains($0.pathExtension.lowercased()) }
        for url in songs {
            let (playable, duration) = try await AVURLAsset(url: url).load(.isPlayable, .duration)
            #expect(playable, "\(url.lastPathComponent) doesn't play")
            #expect(duration.seconds > 10, "\(url.lastPathComponent) is \(duration.seconds) s")
        }
    }

    /// iOS decodes Ogg Opus and Ogg FLAC, not Ogg Vorbis (macOS does, so `everySongPlays`
    /// passing here says nothing about the phone). An Ogg sample must be one iOS plays.
    @Test func everyOggPlaysOnIOS() throws {
        let oggs = Self.files.filter { PlayQueue.oggExtensions.contains($0.pathExtension.lowercased()) }
        for url in oggs {
            let header = try FileHandle(forReadingFrom: url).read(upToCount: PlayQueue.oggHeaderLength) ?? Data()
            let codec = PlayQueue.oggCodec(header: header)
            #expect(codec == "opus" || codec == "flac",
                    "\(url.lastPathComponent) is Ogg \(codec ?? "of an unknown codec"); iOS won't play it")
        }
    }

    /// Credits travel with the files: every song, picture and text is named in the Read Me.
    @Test func readMeCreditsEveryFile() throws {
        let readMe = try String(contentsOf: Self.samples.appendingPathComponent("Read Me.txt"), encoding: .utf8)
        let credited = Self.files.filter { !["txt", "zip"].contains($0.pathExtension.lowercased()) || $0.lastPathComponent == "Ozymandias.txt" }
        for url in credited {
            let stem = url.deletingPathExtension().lastPathComponent
            let words = stem.replacingOccurrences(of: "_", with: " ").split(separator: " ").prefix(2).joined(separator: " ")
            #expect(readMe.localizedCaseInsensitiveContains(words), "the Read Me doesn't credit \(url.lastPathComponent)")
        }
    }

    @Test func noMacOSLeftovers() throws {
        let names = try FileManager.default.subpathsOfDirectory(atPath: Self.samples.path)
        #expect(!names.contains { $0.hasPrefix("._") || $0.contains("/._") || $0.contains(".DS_Store") || $0.contains("__MACOSX") })
    }
}
