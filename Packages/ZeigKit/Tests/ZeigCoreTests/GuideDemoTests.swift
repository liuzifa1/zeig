import Testing
@testable import ZeigCore

/// The arithmetic behind the Format Guide's "Try it" examples.
struct GuideDemoTests {
    let mb = GuideDemo.megabyte

    // MARK: Split archives

    @Test func partsRoundUpAndTheLastHoldsTheRest() {
        let plan = SplitPlan(archiveSize: 250 * mb, partSize: 100 * mb)
        #expect(plan.partCount == 3)
        #expect(plan.lastPartSize == 50 * mb)
        #expect(plan.size(ofPart: 1) == 100 * mb)
        #expect(plan.size(ofPart: 3) == 50 * mb)
        // The parts add up to the archive.
        let sum = (1...plan.partCount).reduce(UInt64(0)) { $0 + plan.size(ofPart: $1) }
        #expect(sum == plan.archiveSize)
    }

    @Test func anExactMultipleHasNoSmallLastPart() {
        let plan = SplitPlan(archiveSize: 300 * mb, partSize: 100 * mb)
        #expect(plan.partCount == 3)
        #expect(plan.lastPartSize == 100 * mb)
    }

    @Test func smallAndEmptyArchivesAreOnePart() {
        #expect(SplitPlan(archiveSize: 10 * mb, partSize: 100 * mb).partCount == 1)
        #expect(SplitPlan(archiveSize: 10 * mb, partSize: 100 * mb).lastPartSize == 10 * mb)
        #expect(SplitPlan(archiveSize: 0, partSize: 100 * mb).partCount == 1)
        #expect(SplitPlan(archiveSize: 0, partSize: 100 * mb).lastPartSize == 0)
        #expect(SplitPlan(archiveSize: 100 * mb + 1, partSize: 100 * mb).partCount == 2)
        #expect(SplitPlan(archiveSize: 100 * mb + 1, partSize: 100 * mb).lastPartSize == 1)
    }

    /// The same names as `write_volumes` in rars-ffi.
    @Test func partNamesArePaddedToTheCountsDigits() {
        let nine = SplitPlan(archiveSize: 9 * mb, partSize: mb)
        #expect(nine.partName(1, stem: "Photos") == "Photos.part1.rar")
        #expect(nine.partName(9, stem: "Photos") == "Photos.part9.rar")
        let twelve = SplitPlan(archiveSize: 12 * mb, partSize: mb)
        #expect(twelve.partName(1, stem: "Photos") == "Photos.part01.rar")
        #expect(twelve.partName(12, stem: "Photos") == "Photos.part12.rar")
        let hundreds = SplitPlan(archiveSize: 150 * mb, partSize: mb)
        #expect(hundreds.partName(7, stem: "a") == "a.part007.rar")
        #expect(SplitPlan(archiveSize: mb, partSize: mb).partName(1, stem: "a") == "a.part1.rar")
    }

    @Test func everySplitChoiceIsAValidPartSize() throws {
        guard case .choice(let choices) = FormatOptions.volumeSize.kind else {
            Issue.record("volume size isn't a choice"); return
        }
        for choice in choices where choice.value != "0" {
            let size = try #require(FormatOptions.byteCount(choice.value), "\(choice.value) doesn't parse")
            #expect(SplitPlan(archiveSize: 10 << 30, partSize: size).partCount > 1)
        }
    }

    /// FAT32 can't store a file of exactly 4 GB, so the FAT32 choice is just under.
    @Test func theFAT32ChoiceFitsFAT32() throws {
        guard case .choice(let choices) = FormatOptions.volumeSize.kind,
              let fat32 = choices.first(where: { $0.label.contains("FAT32") }) else {
            Issue.record("no FAT32 choice"); return
        }
        let size = try #require(FormatOptions.byteCount(fat32.value))
        #expect(size <= SplitPlan.fat32Limit)
        #expect(SplitPlan(archiveSize: 10 << 30, partSize: size).fitsFAT32)
        #expect(!SplitPlan(archiveSize: 10 << 30, partSize: 4 << 30).fitsFAT32)
        // A small archive is one small part, whatever the part size.
        #expect(SplitPlan(archiveSize: 3 << 30, partSize: 8 << 30).fitsFAT32)
    }

    // MARK: Recovery record

    @Test func theRecordIsThePercentOfTheArchive() {
        let plan = RecoveryPlan(archiveSize: 200 * mb, percent: 3)
        #expect(plan.recordSize == 6 * mb)
        #expect(plan.totalSize == 206 * mb)
        #expect(plan.canRepair(damage: 6 * mb))
        #expect(!plan.canRepair(damage: 6 * mb + 1))
    }

    @Test func noRecordRepairsNothing() {
        let plan = RecoveryPlan(archiveSize: 200 * mb, percent: 0)
        #expect(plan.recordSize == 0)
        #expect(plan.totalSize == 200 * mb)
        #expect(!plan.canRepair(damage: 1))
    }

    @Test func recordSizesRoundDownWithoutOverflow() {
        #expect(RecoveryPlan(archiveSize: 199, percent: 1).recordSize == 1)
        #expect(RecoveryPlan(archiveSize: 99, percent: 10).recordSize == 9)
        #expect(RecoveryPlan(archiveSize: 1234, percent: 5).recordSize == 61) // 61.7
        // Doesn't trap where archiveSize * percent would.
        #expect(RecoveryPlan(archiveSize: .max, percent: 10).recordSize == UInt64.max / 10)
        #expect(RecoveryPlan(archiveSize: .max, percent: 100).recordSize == UInt64.max)
        #expect(RecoveryPlan(archiveSize: .max, percent: 10).totalSize == UInt64.max)
    }

    @Test func everyRecoveryChoiceIsAPercent() {
        guard case .choice(let choices) = FormatOptions.recoveryRecord.kind else {
            Issue.record("recovery record isn't a choice"); return
        }
        for choice in choices {
            let percent = Int(choice.value)
            #expect(percent.map { (0...100).contains($0) } == true, "\(choice.value)")
        }
    }

    // MARK: Solid

    let sizes: [UInt64] = [4, 2, 8, 1, 5].map { $0 * (1 << 20) }

    @Test func openingAFileInASolidArchiveDecompressesEverythingBefore() {
        let solid = SolidPlan(sizes: sizes, isSolid: true)
        #expect(solid.decompressed(toOpen: 3) == 0...3)
        #expect(solid.bytesDecompressed(toOpen: 3) == 15 * mb)
        #expect(solid.bytesDecompressed(toOpen: 0) == 4 * mb)
        #expect(solid.bytesDecompressed(toOpen: 4) == solid.totalSize)

        let separate = SolidPlan(sizes: sizes, isSolid: false)
        #expect(separate.decompressed(toOpen: 3) == 3...3)
        #expect(separate.bytesDecompressed(toOpen: 3) == 1 * mb)
    }

    @Test func damageInASolidArchiveTakesTheRestWithIt() {
        #expect(SolidPlan(sizes: sizes, isSolid: true).unreadable(ifDamaged: 1) == 1...4)
        #expect(SolidPlan(sizes: sizes, isSolid: true).unreadable(ifDamaged: 4) == 4...4)
        #expect(SolidPlan(sizes: sizes, isSolid: false).unreadable(ifDamaged: 1) == 1...1)
    }

    // MARK: Dictionary

    @Test func aRepeatIsFoundOnlyWithinTheDictionary() {
        // 8 MB copy, 8 MB between: the copies start 16 MB apart.
        #expect(DictionaryPlan(dictionarySize: 16 * mb, copySize: 8 * mb, gap: 8 * mb).findsRepeat)
        #expect(!DictionaryPlan(dictionarySize: 16 * mb, copySize: 8 * mb, gap: 8 * mb + 1).findsRepeat)
        #expect(!DictionaryPlan(dictionarySize: 1 * mb, copySize: 8 * mb, gap: 0).findsRepeat)
        #expect(DictionaryPlan(dictionarySize: 256 * mb, copySize: 8 * mb, gap: 200 * mb).findsRepeat)
    }

    @Test func openingNeedsAboutTheDictionary() {
        #expect(DictionaryPlan(dictionarySize: 64 * mb, copySize: 0, gap: 0).memoryToOpen == 64 * mb)
    }

    // MARK: Topics

    @Test func everyDemoHasATopicThatSaysWhatItShows() {
        for demo in GuideDemo.allCases {
            let topic = GuideTopic.all.first { GuideDemo.forTopic($0.id) == demo }
            #expect(topic != nil, "\(demo) has no topic")
        }
    }

    /// The guide's own numbers agree with the example: 256 MB dictionary, about 256 MB to open.
    @Test func theDictionaryGuideMatchesTheMath() throws {
        let topic = try #require(GuideTopic.topic("dictionary"))
        #expect(topic.body.joined().contains("256 MB dictionary needs about 256 MB"))
    }

    /// Each option's guide link goes to a topic about that option (Encrypt file names used
    /// to open the solid archives topic).
    @Test func optionsLinkToTheirOwnTopic() {
        #expect(FormatOptions.encryptNames.guide == "encrypt-names")
        #expect(FormatOptions.solid.guide == "solid")
        #expect(FormatOptions.volumeSize.guide == "volumes")
    }
}
