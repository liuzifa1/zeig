import Foundation
import Testing
@testable import ZeigCore

@Suite struct TestDataTests {
    @Test func writesExactlyTheSizeAskedFor() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("test-data-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: url) }
        let size: UInt64 = 3 * 1024 * 1024 + 123
        var reports: [UInt64] = []
        try TestData.write(size: size, to: url) { completed, total in
            #expect(total == size)
            reports.append(completed)
            return true
        }
        let data = try Data(contentsOf: url)
        #expect(UInt64(data.count) == size)
        #expect(reports.last == size)
        #expect(reports == reports.sorted(), "progress only goes forward")
        #expect(data.allSatisfy { Array("0123456789abcdef".utf8).contains($0) }, "hex digits only")
        #expect(Set(data.prefix(4096)).count == 16, "every digit turns up, not a repeating run")
    }

    @Test func stoppingRemovesTheFile() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("test-data-\(UUID().uuidString)")
        #expect(throws: CancellationError.self) {
            try TestData.write(size: 4 * 1024 * 1024, to: url) { completed, _ in completed < 2 * 1024 * 1024 }
        }
        #expect(!FileManager.default.fileExists(atPath: url.path), "a half-written file doesn't stay")
    }

    @Test func namesSayTheSize() {
        #expect(TestData.sizes.map(TestData.label) == ["100 MB", "500 MB", "1 GB", "2 GB"])
        #expect(TestData.name(size: 500_000_000) == "Test 500 MB")
    }
}
