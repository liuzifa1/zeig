import Foundation

/// Made-up file contents for Developer › Test Archives: big archives to watch the progress
/// ring, sheet and Live Activity with, which the sample files are too small for.
///
/// The bytes are random hex digits: half compressible, so a compressor does real work both
/// ways (random bytes would be stored as they are and extract at disk speed, too quickly to
/// see), and quick to make.
public enum TestData {
    /// The sizes Developer offers, in decimal units, as the app shows sizes everywhere else
    /// (`ByteCountFormatter`), so "Test 1 GB" reads 1 GB in the progress ring and the sheet.
    public static let sizes: [UInt64] = [100, 500, 1000, 2000].map { $0 * 1_000_000 }

    /// "500 MB", "2 GB".
    public static func label(size: UInt64) -> String {
        let gb: UInt64 = 1_000_000_000
        return size >= gb && size % gb == 0 ? "\(size / gb) GB" : "\(size / 1_000_000) MB"
    }

    /// "Test 500 MB": the name of the file and of its archive.
    public static func name(size: UInt64) -> String {
        "Test \(label(size: size))"
    }

    /// Writes `size` bytes to a new file at `url`. Blocks: call it off the main actor.
    /// `progress` gets the bytes written so far and the total; returning `false` stops and
    /// throws `CancellationError` (the half-written file is removed).
    public static func write(
        size: UInt64, to url: URL, seed: UInt64 = 0x5A45_4947,
        progress: (_ completed: UInt64, _ total: UInt64) -> Bool = { _, _ in true }
    ) throws {
        guard FileManager.default.createFile(atPath: url.path, contents: nil) else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path])
        }
        let handle = try FileHandle(forWritingTo: url)
        var finished = false
        defer {
            try? handle.close()
            if !finished { try? FileManager.default.removeItem(at: url) }
        }
        let digits = Array("0123456789abcdef".utf8)
        var state = seed | 1
        let chunk = 1 << 20
        var buffer = [UInt8](repeating: 0, count: chunk)
        var written: UInt64 = 0
        while written < size {
            let count = Int(min(UInt64(chunk), size - written))
            buffer.withUnsafeMutableBufferPointer { bytes in
                var index = 0
                while index < count {
                    // xorshift64: fast, and good enough to keep a compressor from finding repeats.
                    state ^= state << 13
                    state ^= state >> 7
                    state ^= state << 17
                    var word = state
                    for _ in 0..<min(16, count - index) {
                        bytes[index] = digits[Int(word & 15)]
                        word >>= 4
                        index += 1
                    }
                }
            }
            try handle.write(contentsOf: buffer[0..<count])
            written += UInt64(count)
            guard progress(written, size) else { throw CancellationError() }
        }
        finished = true
    }
}
