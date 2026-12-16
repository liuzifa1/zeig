import Foundation

/// A full explanation of a format, a setting or a part of the app, for Settings → Help (the
/// App Guide and the Format Guide) and the ⓘ next to each advanced setting. The create sheet
/// shows the one-line `FormatOption.summary`; this is the "still confused" version.
///
/// The text is translated when a topic is made (`String(localized:)`, from the app's String
/// Catalog): the literals below are the English source and the catalog's keys.
public struct GuideTopic: Sendable, Identifiable, Hashable {
    public typealias ID = String

    public var id: ID
    public var title: String
    /// One sentence for lists.
    public var summary: String
    /// Paragraphs.
    public var body: [String]
    /// The same explanation in titled parts, which is how the guide shows a topic (short
    /// parts with a heading read more easily than a wall of paragraphs, and the Try it demo sits
    /// between them). `body` stays the plain text, for tests and anything that wants paragraphs.
    public var sections: [Section]
    /// Fine print under the sections (the RAR trademark).
    public var footnote: String?

    /// A titled part of a topic, with an SF Symbol for its heading.
    public struct Section: Sendable, Hashable {
        public var title: String
        public var symbol: String
        public var text: String

        public init(_ title: String.LocalizationValue, symbol: String, text: String.LocalizationValue) {
            self.title = String(localized: title)
            self.symbol = symbol
            self.text = String(localized: text)
        }
    }

    public init(id: ID, title: String, summary: String, body: [String], sections: [Section] = [], footnote: String? = nil) {
        self.id = id
        self.title = title
        self.summary = summary
        self.body = body
        self.sections = sections
        self.footnote = footnote
    }

    /// A topic told in titled parts; its plain `body` is the parts' text, in order.
    public init(
        id: ID, title: String.LocalizationValue, summary: String.LocalizationValue, sections: [Section],
        footnote: String.LocalizationValue? = nil
    ) {
        let footnote = footnote.map { String(localized: $0) }
        self.init(
            id: id, title: String(localized: title), summary: String(localized: summary),
            body: sections.map(\.text) + (footnote.map { [$0] } ?? []), sections: sections, footnote: footnote
        )
    }

    public static func topic(_ id: ID) -> GuideTopic? { all.first { $0.id == id } }

    /// Every topic: formats, settings, then the app guide's.
    public static let all: [GuideTopic] = formats + settings + app

    public static let formats: [GuideTopic] = [
        GuideTopic(
            id: "choosing-format",
            title: "Which format should I use?",
            summary: "ZIP to share, 7z to save space, tar.gz or tar.xz for Mac and Linux.",
            sections: [
                Section("To share: ZIP", symbol: "square.and.arrow.up", text: "ZIP opens on every phone and computer without extra apps. Use it when you send files to someone else."),
                Section("To save space: 7z", symbol: "arrow.down.right.and.arrow.up.left", text: "7z usually makes smaller files than ZIP, especially for many files or big documents, and has strong AES-256 encryption. Windows and Mac need an app such as 7-Zip or Zeig! to open it."),
                Section("For Mac and Linux: tar.gz, tar.xz", symbol: "terminal", text: "tar.gz and tar.xz are the usual formats on Mac and Linux. They keep Unix permissions and are good for code and backups. tar.xz is smaller, tar.gz is faster. They can't be encrypted."),
                Section("Only when asked: single-file formats", symbol: "doc", text: "The single-file formats (GZIP, XZ, Zstandard, …) compress exactly one file and keep no folders. Pick them only when a tool asks for that format."),
            ]
        ),
        GuideTopic(
            id: "single-file",
            title: "Single-file formats",
            summary: "GZIP, BZIP2, XZ, Zstandard, LZ4, Lzip, LZMA and .Z hold one file only.",
            sections: [
                Section("Compressors, not archives", symbol: "doc.zipper", text: "These formats squeeze one stream of bytes. They don't store folders or several files."),
                Section("For a folder, use tar", symbol: "folder", text: "To compress a folder with one of them, choose its tar version instead (tar.gz, tar.xz, tar.zst, …). Tar first packs the folder into one file, then the compressor shrinks it."),
            ]
        ),
        GuideTopic(
            id: "rar-creation",
            title: "Creating RAR archives",
            summary: "Made by an independent open-source RAR implementation and checked after every archive.",
            sections: [
                Section("How Zeig! makes RAR", symbol: "shippingbox", text: "RAR is a proprietary format, and the official RAR software can't be built into apps. Zeig! creates RAR archives with rars, an independent open-source implementation of the format (github.com/bitplane/rars)."),
                Section("Compatibility", symbol: "arrow.left.arrow.right", text: "RAR has changed over the years, and apps differ in which versions and features they read. Some apps, older ones especially, may not open every archive fully. For important files, keep the originals until you've opened the archive where you need it."),
                Section("Every archive is checked", symbol: "checkmark.seal", text: "Zeig! opens every RAR archive it creates with 7-Zip, a separate RAR reader, and tells you if that check fails."),
            ],
            footnote: "RAR is a trademark of win.rar GmbH. Zeig! and rars aren't affiliated with it."
        ),
    ]

    public static let settings: [GuideTopic] = [
        GuideTopic(
            id: "compression-level",
            title: "Compression level",
            summary: "Higher levels make smaller files but take longer.",
            sections: [
                Section("Store", symbol: "tray", text: "Store copies files without compressing them: fastest, and the right choice for photos, videos and music, which are compressed already."),
                Section("Normal to Ultra", symbol: "dial.medium", text: "Normal is a good balance. Maximum and Ultra save a few percent more and can take several times longer; Ultra also needs more memory to open the archive."),
                Section("Opening", symbol: "lock.open", text: "The level only changes the size and speed. Any level opens the same way."),
            ]
        ),
        GuideTopic(
            id: "password",
            title: "Passwords",
            summary: "ZIP, 7z and RAR can be protected with a password.",
            sections: [
                Section("Don't lose it", symbol: "key", text: "With a password, the contents can't be read without it. There's no way to recover a lost password, Zeig! doesn't store it, and nobody can reset it."),
                Section("Encryption", symbol: "lock.shield", text: "7z and RAR use AES-256 encryption. ZIP also uses AES-256 by default; see ZIP encryption for older tools."),
                Section("File names", symbol: "list.bullet", text: "The file names stay visible unless you also turn on Encrypt file names (7z and RAR)."),
            ]
        ),
        GuideTopic(
            id: "encrypt-names",
            title: "Encrypt file names",
            summary: "Hide the list of files, not just their contents.",
            sections: [
                Section("Normally", symbol: "eye", text: "Anyone can see the names and sizes of the files in a protected archive. Only opening a file needs the password."),
                Section("With this on", symbol: "eye.slash", text: "The password is needed even to see what's inside."),
                Section("Formats", symbol: "doc.zipper", text: "Available for 7z and RAR. ZIP can't do it."),
            ]
        ),
        GuideTopic(
            id: "zip-method",
            title: "ZIP method",
            summary: "How ZIP compresses each file.",
            sections: [
                Section("Deflate", symbol: "checkmark.circle", text: "The original ZIP method. Every tool, including the ones built into Windows, macOS, iOS and Android, opens it."),
                Section("The others", symbol: "exclamationmark.triangle", text: "Deflate64, BZip2, LZMA and PPMd compress better, but some built-in unzip tools (Windows Explorer, older Macs) can't open them. Use them only if the other side has 7-Zip or similar."),
            ]
        ),
        GuideTopic(
            id: "zip-encryption",
            title: "ZIP encryption",
            summary: "AES-256 is strong; ZipCrypto is weak but very compatible.",
            sections: [
                Section("AES-256", symbol: "lock.shield", text: "Modern, strong encryption. It opens in 7-Zip, WinRAR, Keka and Zeig!, but not in some built-in unzip tools, such as Windows Explorer's."),
                Section("ZipCrypto", symbol: "lock.open", text: "The original ZIP encryption. Every tool supports it, but it can be broken with freely available software. Use it only to keep files away from casual eyes, never for anything sensitive."),
            ]
        ),
        GuideTopic(
            id: "7z-method",
            title: "7z method",
            summary: "The compression algorithm inside a 7z archive.",
            sections: [
                Section("LZMA2", symbol: "star", text: "7-Zip's default and best in most cases. It can use several processor cores."),
                Section("LZMA", symbol: "clock.arrow.circlepath", text: "LZMA2's predecessor: similar size, one core only. Choose it for very old 7-Zip versions."),
                Section("PPMd", symbol: "text.alignleft", text: "Often smaller for plain text (logs, source code, books) and worse for everything else."),
                Section("BZip2 and Deflate", symbol: "arrow.left.arrow.right", text: "Here for compatibility; they make bigger files."),
            ]
        ),
        GuideTopic(
            id: "dictionary",
            title: "Dictionary size",
            summary: "How much recent data the compressor remembers while looking for repeats.",
            sections: [
                Section("What it is", symbol: "book", text: "Compressors save space by spotting data they've seen before. The dictionary is how far back they look."),
                Section("Bigger", symbol: "arrow.up.left.and.arrow.down.right", text: "A bigger dictionary helps when similar data is far apart, such as many copies of one library in a big folder."),
                Section("Memory to open", symbol: "memorychip", text: "A bigger dictionary also means more memory to open the archive: an archive with a 256 MB dictionary needs about 256 MB free on the device that opens it."),
                Section("Automatic", symbol: "wand.and.stars", text: "Picks a size to match the compression level, which is right almost always."),
            ]
        ),
        GuideTopic(
            id: "solid",
            title: "Solid archives",
            summary: "All files compressed as one continuous stream.",
            sections: [
                Section("How it works", symbol: "rectangle.stack", text: "Files are compressed one after another as if they were one big file. Similar files (many small text files, photos of documents) then compress much better, because each one benefits from the ones before."),
                Section("The cost", symbol: "exclamationmark.triangle", text: "To open the last file, everything before it has to be decompressed first, and damage anywhere can make the rest of the archive unreadable."),
                Section("When to use it", symbol: "checkmark.circle", text: "Good for backups you'll extract all at once. Less good for big archives you'll take single files out of."),
            ]
        ),
        GuideTopic(
            id: "tar-format",
            title: "Tar flavor",
            summary: "Different tar dialects, all opened by modern tools.",
            sections: [
                Section("POSIX (pax)", symbol: "star", text: "The modern standard. It keeps long file names, non-English names, large files and exact times."),
                Section("GNU", symbol: "terminal", text: "What Linux tools wrote for years; it's as capable for most purposes."),
                Section("ustar", symbol: "clock.arrow.circlepath", text: "The old standard: file names over 100 characters and files over 8 GB don't fit. Use it only for very old systems."),
            ]
        ),
        GuideTopic(
            id: "iso",
            title: "ISO disc images",
            summary: "An image of a CD or DVD file system.",
            sections: [
                Section("What it is", symbol: "opticaldisc", text: "What a disc would contain, as one file. Computers and virtual machines can mount it like a drive."),
                Section("Volume name", symbol: "character.cursor.ibeam", text: "The disc's label."),
                Section("Joliet and Rock Ridge", symbol: "globe", text: "Joliet adds long and Unicode names for Windows, and Rock Ridge adds Unix permissions and names for Mac and Linux. Keep both on unless the image is for a device that rejects them."),
            ]
        ),
        GuideTopic(
            id: "rar-version",
            title: "RAR version",
            summary: "Which generation of the RAR format to write.",
            sections: [
                Section("RAR 7", symbol: "7.circle", text: "The current format, with the largest dictionaries. It opens in WinRAR 7 and later; other tools may need a recent version."),
                Section("RAR 5", symbol: "5.circle", text: "The same container with smaller dictionaries. It opens in WinRAR 5 and later and in most other tools."),
                Section("RAR 2.9 (RAR4)", symbol: "clock.arrow.circlepath", text: "The older format almost every tool can open. It has weaker encryption (AES-128) and smaller dictionaries than RAR 5."),
            ]
        ),
        GuideTopic(
            id: "recovery-record",
            title: "Recovery record",
            summary: "Redundant data that can repair a damaged archive.",
            sections: [
                Section("What it does", symbol: "bandage", text: "Adds repair data to the archive, a bit like the error correction on a CD. If part of the file is damaged later (a bad download, a failing drive), WinRAR or rars can rebuild the damaged part, up to about the size of the record."),
                Section("The cost", symbol: "scalemass", text: "It makes the archive bigger by roughly the chosen percentage."),
                Section("When to use it", symbol: "checkmark.circle", text: "Worth it for long-term storage; not needed for files you'll extract soon."),
            ]
        ),
        GuideTopic(
            id: "volumes",
            title: "Split archives",
            summary: "One archive in several files of a fixed size.",
            sections: [
                Section("What it does", symbol: "square.split.2x1", text: "Splitting writes name.part1.rar, name.part2.rar and so on, each at most the chosen size."),
                Section("When to use it", symbol: "externaldrive", text: "When a service or a FAT32 drive limits file size (4 GB)."),
                Section("Opening", symbol: "folder", text: "Keep all parts together in one folder. To open the archive, open the first part; the others are found automatically."),
            ]
        ),
    ]

    /// Settings → Help → App Guide: how the app works, one topic per part of it.
    public static let app: [GuideTopic] = [
        GuideTopic(
            id: "app-files",
            title: "Your files",
            summary: "Everything lives in the Zeig! folder, which the Files app shows too.",
            sections: [
                Section("The Zeig! folder", symbol: "folder", text: "Zeig! opens in its own folder. The Files app shows the same folder under On My iPhone › Zeig!, so files you put there from Files appear here too."),
                Section("Bringing files in", symbol: "square.and.arrow.down", text: "⋯ → Import from Files copies files in. Archives shared from other apps with Open in Zeig! are moved or copied in and opened."),
                Section("The Browse page", symbol: "square.grid.2x2", text: "One step back from the Zeig! folder: Locations, Kinds (every archive, every format, folders and other files, from anywhere) and Tags."),
                Section("Icons or list", symbol: "list.bullet", text: "⋯ → View as switches between icons and a list, and Sort By orders by name, kind, date or size. Choose the same order again to flip it."),
                Section("Previews", symbol: "eye", text: "Tap a photo, video, PDF or document to see it in a sheet with Share. Tap a folder's chevron to open it in place."),
            ]
        ),
        GuideTopic(
            id: "app-opening",
            title: "Opening and extracting",
            summary: "Look inside an archive, take out what you need, or extract it all.",
            sections: [
                Section("Look inside", symbol: "doc.zipper", text: "Tap an archive to browse it folder by folder, with sizes, dates and a lock on encrypted files. Tap a file inside to preview it without extracting."),
                Section("Extract", symbol: "arrow.up.bin", text: "Extract All puts everything in a new folder next to the archive (photos.zip → photos). Long-press a file or folder inside to extract only that."),
                Section("Passwords", symbol: "key", text: "Zeig! asks when an archive needs one, and never stores it."),
                Section("Test and info", symbol: "checkmark.seal", text: "⋯ → Test Archive checks every file without extracting. Info shows how much the archive saves, its format and method, and which engine opened it."),
            ]
        ),
        GuideTopic(
            id: "app-creating",
            title: "Creating archives",
            summary: "Long-press a file or folder, or select several, and choose Compress.",
            sections: [
                Section("Start", symbol: "archivebox", text: "Long-press → Compress, or select files and tap Compress in the toolbar."),
                Section("Choose", symbol: "slider.horizontal.3", text: "Pick a name, a format and a level. ZIP, 7z and RAR can have a password. Advanced settings has more for each format, each with an ⓘ that explains it."),
                Section("Not sure?", symbol: "questionmark.circle", text: "ZIP if you're sending it to someone, 7z to save space. Settings → Format Guide explains every format and setting."),
            ]
        ),
        GuideTopic(
            id: "app-progress",
            title: "Progress",
            summary: "Compressing and extracting carry on while you do other things.",
            sections: [
                Section("In the top bar", symbol: "circle.dashed", text: "While Zeig! compresses or extracts, a ring in the top bar fills up. Tap it to see each job's progress, speed and time left, and to stop it."),
                Section("On the Lock Screen", symbol: "iphone", text: "Outside the app, the job shows in the Dynamic Island and on the Lock Screen. Tap it to come back to the details."),
                Section("When it's done", symbol: "checkmark.circle", text: "The ring finishes and the job stays in the list for a moment, with Show to go to the new archive or folder."),
            ]
        ),
        GuideTopic(
            id: "app-selecting",
            title: "Selecting and moving",
            summary: "Work with several files at once, like in Files.",
            sections: [
                Section("Select", symbol: "checkmark.circle", text: "Drag down the list with two fingers, or choose ⋯ → Select. In the icon view, tap to select."),
                Section("Act", symbol: "square.and.arrow.up.on.square", text: "The toolbar at the bottom extracts, compresses, moves or deletes the selection; its ⋯ shares, copies or puts the files in a new folder."),
                Section("Move and copy", symbol: "folder", text: "Move opens the system's move sheet, so files can go to iCloud Drive or another app too. Copy, then ⋯ → Paste in another folder, also works with files copied in Files."),
                Section("Rename", symbol: "character.cursor.ibeam", text: "Long-press → Rename edits the name in place."),
                Section("Delete", symbol: "trash", text: "Deleting asks first and is permanent: there's no Recently Deleted."),
            ]
        ),
        GuideTopic(
            id: "app-tags",
            title: "Tags",
            summary: "Colored tags, the same ones Files and Finder use.",
            sections: [
                Section("Add", symbol: "tag", text: "Long-press → Tags… and tick a tag, or Add New Tag… to make one."),
                Section("Find", symbol: "line.3.horizontal.decrease", text: "Each tag has its own list on the Browse page, with every file that has it."),
                Section("Change", symbol: "pencil", text: "Long-press a tag in the list to rename or delete it. Tags stay with the files through renames and moves."),
            ]
        ),
        GuideTopic(
            id: "app-recent-search",
            title: "Recent and Search",
            summary: "Find what you used lately, or anything by name.",
            sections: [
                Section("Recent", symbol: "clock", text: "Files you opened, created, extracted or imported, by day. Remove from Recent takes a file off the list and keeps the file."),
                Section("Search", symbol: "magnifyingglass", text: "Searches file names anywhere in the Zeig! folder. The switch under the field shows all files or archives only."),
            ]
        ),
        GuideTopic(
            id: "app-audio",
            title: "Music",
            summary: "Play a folder's songs in order, in the background too.",
            sections: [
                Section("Play", symbol: "play.circle", text: "Tap a song to play it and the folder's other songs after it. A song inside an archive plays on its own."),
                Section("The player", symbol: "music.note", text: "Swipe it down to keep listening while you browse; × stops. The Lock Screen and Control Center have the controls."),
                Section("Now Playing", symbol: "waveform", text: "While the player is down, a waveform button in the top bar brings it back. Long-press it to pause, skip or stop."),
            ]
        ),
        GuideTopic(
            id: "app-top-bar",
            title: "The top bar",
            summary: "Back, forward and one ⋯ menu on every screen.",
            sections: [
                Section("Back and forward", symbol: "chevron.backward", text: "Like a browser. Long-press either one for the list of places, or swipe from the left edge to go back."),
                Section("⋯", symbol: "ellipsis.circle", text: "What the screen offers (new folder, view, sort, select, archive info), then Settings."),
                Section("Buttons that come and go", symbol: "plus.circle", text: "A progress ring while Zeig! works, Now Playing while a song is loaded, and the console in developer mode."),
            ]
        ),
    ]
}
