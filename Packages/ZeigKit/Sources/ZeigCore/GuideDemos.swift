import Foundation

/// The interactive examples in the Format Guide ("Try it"): the arithmetic behind each one,
/// kept here so tests can check it. The views in ArchiveFeature only draw these numbers.
///
/// The examples work on made-up sizes, never on real files. Sizes are in binary units, like
/// the create sheet's choices (`FormatOptions.byteCount`: 1 MB = 1,048,576 bytes), so the
/// numbers shown match the sizes on offer.
public enum GuideDemo: String, Sendable, CaseIterable {
    case volumes
    case recoveryRecord
    case solid
    case dictionary
    case encryptNames

    /// The example for a guide topic, if it has one.
    public static func forTopic(_ id: GuideTopic.ID) -> GuideDemo? {
        switch id {
        case "volumes": .volumes
        case "recovery-record": .recoveryRecord
        case "solid": .solid
        case "dictionary": .dictionary
        case "encrypt-names": .encryptNames
        default: nil
        }
    }

    public static let megabyte: UInt64 = 1 << 20
}

/// Split archives: how many parts a given size makes, how big the last one is, and their
/// names, the way rars writes them (`name.part1.rar`, numbered with as many digits as the
/// count needs: part1…part9, part01…part12).
///
/// Counts the compressed data only. Each real part also carries a small header, so a set
/// whose data ends near a part boundary can need one part more.
public struct SplitPlan: Sendable, Equatable {
    public var archiveSize: UInt64
    public var partSize: UInt64

    public init(archiveSize: UInt64, partSize: UInt64) {
        precondition(partSize > 0, "a part size of zero means not splitting")
        self.archiveSize = archiveSize
        self.partSize = partSize
    }

    /// At least one: even an empty archive is one part.
    public var partCount: UInt64 {
        max(1, archiveSize / partSize + (archiveSize % partSize == 0 ? 0 : 1))
    }

    /// Every part but the last is exactly `partSize`; the last holds the rest.
    public var lastPartSize: UInt64 {
        archiveSize - (partCount - 1) * partSize
    }

    public func size(ofPart number: UInt64) -> UInt64 {
        precondition((1...partCount).contains(number))
        return number == partCount ? lastPartSize : partSize
    }

    public func partName(_ number: UInt64, stem: String) -> String {
        let width = String(partCount).count
        let digits = String(number)
        return "\(stem).part\(String(repeating: "0", count: max(0, width - digits.count)))\(digits).rar"
    }

    /// FAT32 can't hold a file of 4 GB or more (its limit is one byte under 4 GB).
    public var fitsFAT32: Bool { partSize <= Self.fat32Limit || archiveSize <= Self.fat32Limit }

    public static let fat32Limit: UInt64 = (1 << 32) - 1
}

/// Recovery records: the extra size for a percentage, and how much damage it can repair.
public struct RecoveryPlan: Sendable, Equatable {
    public var archiveSize: UInt64
    /// 0 to 100, like the create sheet's choice.
    public var percent: Int

    public init(archiveSize: UInt64, percent: Int) {
        precondition((0...100).contains(percent))
        self.archiveSize = archiveSize
        self.percent = percent
    }

    /// The record's size: `percent` of the archive, rounded down. Split as 100q + r so the
    /// multiplication can't overflow.
    public var recordSize: UInt64 {
        let percent = UInt64(percent)
        return percent * (archiveSize / 100) + percent * (archiveSize % 100) / 100
    }

    public var totalSize: UInt64 { archiveSize.addingSaturating(recordSize) }

    /// Damage up to about the record's size can be repaired, as one stretch.
    public func canRepair(damage: UInt64) -> Bool { damage > 0 && damage <= recordSize }
}

/// Solid archives: what opening one file costs, and what damage to one file takes with it.
///
/// The example treats the whole archive as one solid block. (7-Zip and RAR may start a new
/// block now and then in very big archives; within a block, this is exact.)
public struct SolidPlan: Sendable, Equatable {
    /// File sizes, in the order they're stored.
    public var sizes: [UInt64]
    public var isSolid: Bool

    public init(sizes: [UInt64], isSolid: Bool) {
        self.sizes = sizes
        self.isSolid = isSolid
    }

    /// Indices that have to be decompressed to get file `index` out: in a solid archive
    /// everything stored before it, and itself.
    public func decompressed(toOpen index: Int) -> ClosedRange<Int> {
        precondition(sizes.indices.contains(index))
        return (isSolid ? 0 : index)...index
    }

    public func bytesDecompressed(toOpen index: Int) -> UInt64 {
        decompressed(toOpen: index).reduce(0) { $0.addingSaturating(sizes[$1]) }
    }

    /// Indices that can't be read when file `index` is damaged: in a solid archive that file
    /// and every one after it, since each depends on the ones before.
    public func unreadable(ifDamaged index: Int) -> ClosedRange<Int> {
        precondition(sizes.indices.contains(index))
        return index...(isSolid ? sizes.count - 1 : index)
    }

    public var totalSize: UInt64 { sizes.reduce(0) { $0.addingSaturating($1) } }
}

/// The dictionary: whether a repeat is found, and the memory needed to open the archive.
///
/// The example is one file stored twice with other data between the copies. The compressor
/// finds the second copy only if the first is still within the dictionary, that is, if the
/// distance from the start of the first copy to the start of the second is at most the
/// dictionary size.
public struct DictionaryPlan: Sendable, Equatable {
    public var dictionarySize: UInt64
    public var copySize: UInt64
    /// Data between the end of the first copy and the start of the second.
    public var gap: UInt64

    public init(dictionarySize: UInt64, copySize: UInt64, gap: UInt64) {
        self.dictionarySize = dictionarySize
        self.copySize = copySize
        self.gap = gap
    }

    public var distance: UInt64 { copySize.addingSaturating(gap) }

    public var findsRepeat: Bool { distance <= dictionarySize }

    /// About what opening the archive needs, as the guide says: the dictionary itself (the
    /// decompressor's own state is small next to it).
    public var memoryToOpen: UInt64 { dictionarySize }
}
