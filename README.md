# Zeig!

A native archive app for iPhone and iPad: open and create ZIP, 7z, tar and many more formats,
on the device, in Swift and SwiftUI.

- **Platforms:** iOS / iPadOS 18+. Liquid Glass on 26+, with material fallbacks below.
  Resizes with the window: a tab bar when it's narrow, and a sidebar like Files' when it's wide
  (an open iPhone Duo, a wide iPad window). Folding or unfolding a Duo keeps your place.
- **Engines:** [7-Zip](https://www.7-zip.org) (main), [libarchive](https://www.libarchive.org)
  (the formats 7-Zip can't create), and [rars](https://github.com/bitplane/rars) for creating
  RAR archives.
- **No third-party Swift packages.** The engines are built from source (`Native/`).
- **License:** MIT for Zeig's code; see [Licenses](#licenses) for the engines.

## Features

| Area | What it does |
|---|---|
| **Top bar** | Like Files: **back and forward** in one capsule on every screen (long-press either for the list of places), a large title (with the item count and size under it) that shrinks into the bar as you scroll, a **progress ring** while something is compressed or extracted (see **Progress**), **Now Playing** while a song is loaded (tap to bring the player back, long-press to pause, skip or stop) and a **console** button in developer mode, each on its own (they pop in and out, the same way, once any sheet over them has closed), and one **⋯** menu with what the screen offers, then Settings. The edge swipe goes back too. |
| **Browse** | Zeig! opens in its own folder (also in the Files app as On My iPhone › Zeig!); one step back is the **Browse** page: **Locations** (the Zeig! folder), **Kinds** (Archives, each archive format you have, Folders, Other Files, with counts) and **Tags**, each listing matching files from anywhere. ⋯ → Edit shows or hides rows. Works like Files: tap a folder to open it on its own screen; the chevron beside a folder expands it in place; Quick Look thumbnails for photos, videos and PDFs; everything else gets a gray icon whose shape says what it is (folder, archive with its format, disk image, document). Archives push; audio opens the player (see **Audio**); other files open in a preview sheet (see **Previews**). |
| **⋯ menu** | Select, New Folder, Import from Files… (copies files in), Paste (files copied here or in Files); **View as** Icons or List; **Sort By**, a submenu showing the current order: Name, Kind, Date or Size (choose it again to flip the order); then Settings. Archives: Test, Share, Info. |
| **Wide screens** | On an open iPhone Duo or a wide iPad window, a sidebar like Files' replaces the tab bar: Recent, Search, Locations, Kinds and Tags. Its ⋯ has **Edit Sidebar** (show or hide rows, reorder and delete tags) and Settings. Hide the sidebar and the tab bar comes back, with a button to show the sidebar again. |
| **Tags** | Like Files: long-press → **Tags…** (or ⋯ in the selection toolbar) to put colored tags on files and folders (a sheet like Files', at half height: tick a tag's circle; **Add New Tag…** makes one). Tags show as dots after the name, and each has its own list under Tags on the Browse page and in the sidebar; long-press a tag to rename or delete it. Tags are stored on the files the way Files and Finder store them, so they stay through renames and moves. |
| **Sample files** | A fresh install starts with a **Samples** folder to try things at once: two piano recordings to play (Debussy's *Clair de lune* and Bach's Adagio BWV 974), a picture and a poem to preview or compress, **Password_zeig.zip** (password `zeig`), and a Read Me that credits each file and its license. People who already used the app don't get it; Developer → Add Sample Files adds it again. |
| **Welcome guide** | Five short pages in a sheet on the first launch, in the same format as Filz!'s setup: the step ("1/5") at the top, a large symbol that bounces as each page appears, and Continue (Get Started on the last page). |
| **Long-press menu** | Like Files: **Copy · Move · Share** across the top (**Extract · Move · Share** for archives, with Copy further down), then Play (audio), Quick Look, Open In…, Get Info, Rename (edits the name in place, like Files, with the part before the extension selected), Copy (archives) or Compress, Duplicate, New Folder with Item, Delete. Works on a selection too. Swipe left to delete. Deleting asks first, since it's permanent: there's no Recently Deleted. |
| **Selecting** | In any file list: two-finger drag down the list, or ⋯ → Select (in the icon view, tap to select). The bar shows **Select All** and **✓ Done** with **N Items** as the title, and a toolbar takes the tab bar's place: **Extract · Compress · Move · Delete**, then ⋯ (Share, Copy N Items, New Folder with Items; in Recent also Remove from Recent, which keeps the files. Delete there deletes them). **Move** opens the system's move sheet, so files can also go to iCloud Drive or another app's folder. |
| **Archives** | Tap to see what's inside, folder by folder, with sizes, dates and a lock on encrypted files. Tap a file to preview it (while it's taken out, a ring on its row shows the progress; tap the ring to stop), long-press a file or folder to extract just that, or **Extract All** into a new folder next to the archive ("photos.zip" → "photos", "photos 2" if taken). While it runs, the button is a stop button with the progress around it; afterwards **Open Extracted** shows the extracted folder in the archive's place, with the folder it's in as the page under it. ⋯: Test Archive, Share, Info: how much it saves (compressed to N%, original and archive size), file and folder counts, encrypted files, dates, format, method, solid, parts, comment, and which engine opened it. |
| **Progress** | Compressing and extracting go on while you do other things: no card over the screen. A ring in every screen's top bar fills as they go (✓ when done, ! if something failed); tap it for a half-height sheet with each job's progress, size done, speed and time left, a stop button, and **Show** to go to the new archive or folder. Outside the app, the same progress is in the **Dynamic Island** and on the **Lock Screen** (a Live Activity, laid out like Safari's downloads: the app's icon, what's happening and the bytes done, and a ring with a stop button), and tapping it opens that sheet. Done jobs leave the list a few seconds after the last one ends; failed ones stay until you've seen them. Zeig! asks iOS for time to finish when you leave the app (about half a minute); if that runs out, the job pauses until you come back, and the Live Activity says so. |
| **Passwords** | Asked for when needed, with "wrong password, try again". Never stored. |
| **Create** | Name, format (common ones first, the rest under *More formats*), compression level, password (ZIP, 7z, RAR, with an eye icon to show it), and per-format **Advanced settings** on their own page, each with a one-line explanation and an ⓘ for the full one. × cancels and ✓ creates: the sheet closes at once and the archive is made in the background (see **Progress**). Remembers your last advanced settings per format. |
| **Recent** | Files you opened, created, extracted or imported, by day. The same screen as a folder: top bar, icons or list, long-press menu, swipes, selecting, folders that open or expand. Its ⋯ menu also clears the list; **Remove from Recent** (long-press, ⋯ or a full swipe) takes a file off the list and keeps it. |
| **Search** | File names anywhere in the app's folder, with an **All Files \| Archives** switch showing counts. The tab bar's separate search button, or Search in the sidebar. No ⋯ menu. |
| **Settings** | Default format and level; **Storage**: what takes space in the app's folder (archives, extracted folders, other files, and the device's free space; not shown in the Simulator, where it would be the Mac's), archives you've already extracted (the archive can go, its folder stays), temporary files to clear, and the largest files, to delete one by one (swipe) or several at once (Select, after a confirmation); **Help**: the App Guide (how each part of the app works) and the Format Guide (every format and setting), each topic in short titled sections, with a **Try it** example where one helps; the app's version; Backends (which engine does what, and each engine's version); About, Privacy Policy, Open Source Acknowledgements. Three taps on the logo in About switch the home screen icon to the Splash version and back. |
| **Developer mode** | Tap the App version in Settings seven times. **Console**: the log of what the engines do (routing decisions, engine details, timings, errors), as a sheet with search, a level filter, share, export and clear; it has its own button in every screen's top bar. **Picture in picture** shows the latest lines in the system's floating video window, over other apps too; its back button opens the full console. If the window isn't up, pressing the switch brings it up, and if iOS doesn't start it, Zeig tries again, then says so. **Export Log…** saves the log as a text file. **Capture native output** adds what the C, C++ and Rust code prints. **Open RAR with rars** (under Creating Archives, shown in developer mode only) opens RAR archives with rars instead of 7-Zip. **Show Welcome Guide** shows it again. **Add Sample Files** adds the Samples folder again. **Font Lab**: a face (system, rounded, New York, mono, or any installed family) and a size for titles, file names, subtitles, indicators and guide text, with a live preview. |
| **Previews** | Every file opens in a sheet with its name, × and Share: Quick Look's preview for photos (JPEG, PNG, HEIC, GIF, TIFF, BMP, WebP, camera RAW), PDF, text (plain, RTF, CSV, source code), HTML, iWork (Pages, Numbers, Keynote) and Office (Word, Excel, PowerPoint) documents, video (MOV, MP4, M4V) and 3D (USDZ); anything else shows its icon and size. Audio opens the player instead. Files inside an archive open the same way. |
| **Audio** | Tap a song to play it and the folder's other audio after it, in the list's order (long-press → **Play** too; Search plays its results the same way; a song inside an archive plays on its own). The player opens as a half-height sheet: **×** stops, the **⌄** button (or swiping it down) minimizes it and keeps playing. It keeps playing in the background, with the Lock Screen's and Control Center's controls and the file's cover. While it's minimized, a **Now Playing** button (a blue waveform that moves while music plays) sits in every screen's top bar; long-press it to pause, skip or stop. It goes away by itself when nothing is playing and it's unused for 5 minutes, or after you preview 5 other files. Tap it for the player again (always half height; the folder's songs scroll inside it): the cover with the file's facts beside it (kind, size, length, bit rate, date), a plain progress bar that thickens while you drag it, previous/next, the folder's songs to jump between, and × to stop. MP3, AAC/M4A, WAV, AIFF, CAF, FLAC and a few more, plus Ogg Opus. Ogg Vorbis plays only where the system decodes it (not on iPhone or iPad today); others open in Quick Look. |
| **Open in Zeig** | Archives shared from other apps are moved or copied into the app's folder and opened. |
| **Languages** | English, Simplified Chinese, Japanese and Korean, following the device's language (or the app's own in the Settings app). Everything is translated: menus, alerts, the guides, the Live Activity. File names, format names (ZIP, 7z, …) and the engines' own error details stay as they are. |

## Translations

All the app's text, from the app, the widget extension and every ZeigKit module, is in one String
Catalog, `App/Localizable.xcstrings` (the extension compiles it too). After changing UI text,
build the app for the simulator, then:

```bash
scripts/sync-strings.py
```

It adds new strings (untranslated), drops ones the code no longer has, and says how many are
left to translate per language. Translate them in Xcode's catalog editor.

## Formats

The routing rule (`BackendRouter`): a format 7-Zip can create belongs to 7-Zip, for opening and
creating. Formats 7-Zip doesn't have, or can only open while libarchive can also create them,
belong to libarchive. Formats both can only open go to 7-Zip. If the first choice can't open a
file, the other engine tries.

| Format | Creates | Opens |
|---|---|---|
| ZIP, 7z, TAR, GZIP, BZIP2, XZ, WIM | 7-Zip | 7-Zip |
| tar.gz, tar.bz2, tar.xz, tar.zst, tar.lz4 | libarchive | libarchive |
| Zstandard, LZ4, Lzip, LZMA, .Z | libarchive | libarchive |
| ISO, CPIO, XAR | libarchive | libarchive |
| **RAR** | rars, checked by 7-Zip | 7-Zip (or rars, in Developer mode) |
| CAB, LZH, AR, DEB | — | 7-Zip |
| DMG, ARJ, CHM, RPM, MSI, SquashFS, VHD/VHDX, VMDK | — | 7-Zip |
| Anything else 7-Zip recognizes (APFS, HFS, NTFS/FAT/ext images, UDF, NSIS, QCOW, VDI, …) | — | 7-Zip, by content |

Settings → Backends shows this table live.

**Advanced settings** per format: ZIP: method, encryption (AES-256 or ZipCrypto). 7z: method,
dictionary size, solid, encrypt file names. Compressed tars: tar flavor (pax, GNU, ustar). ISO:
volume name, Joliet, Rock Ridge. RAR: version (7, 5, 2.9), solid, encrypt file names, recovery
record, split into parts (4 GB for FAT32 is 4095 MB, since FAT32 can't hold a 4 GB file).

**Format Guide**: Settings → Format Guide, or the ⓘ beside a setting. Split into parts, recovery
record, solid, dictionary size and encrypt file names each end with **Try it**: a small example
on made-up sizes (how many parts and their names, what damage a record repairs, what a solid
archive has to decompress or loses, whether a repeat is found, what file names others see).

### Creating RAR

RAR is proprietary, and RARLAB's own code can't be built into apps. Zeig creates RAR archives
with rars, an independent open-source implementation in Rust. So:

- RAR is listed under *More formats* like any other. The first time you choose it, a note says
  some RAR apps, older ones especially, may not open every archive fully, and to keep the
  originals of important files. The same line stays under the format, with an ⓘ for the guide.
- **Every RAR rars creates is opened and tested by 7-Zip**, which also checks the file names
  come out the same. If the check fails you're told, and the archive is kept so you can decide.
- Opening RAR stays with 7-Zip; Developer mode has a switch to open it with rars instead.
- A split archive never replaces another one's parts: if "Archive.part1.rar" exists, the new
  one is called "Archive 2".

Known rars limitation: RAR 2.9 archives with non-English file names show garbled names in other
apps (the check catches it). RAR 5 and 7 are fine.

RAR is a trademark of win.rar GmbH. Zeig isn't affiliated with it.

## Getting started

```bash
brew install xcodegen cmake
```

```bash
rustup target add aarch64-apple-ios aarch64-apple-ios-sim aarch64-apple-darwin
```

```bash
git submodule update --init
```

```bash
Native/scripts/build-all.sh
```

```bash
xcodegen generate
```

```bash
open Zeig.xcodeproj
```

The first native build takes about 15 minutes; later ones reuse `~/Library/Caches/Zeig/native`.
The `.xcodeproj` is generated from `project.yml` and git-ignored: edit `project.yml`, then
regenerate. Simulator builds need an Apple-silicon Mac.

> **iCloud Drive.** This folder may be iCloud-synced. Keep build output out of it: Xcode's
> default DerivedData is fine, and give `swift build` / `swift test` a `--scratch-path`
> outside it (as below). The native scripts already build in `~/Library/Caches`.

## Sample files

`Samples/` makes the files a fresh install starts with. `Samples/files/` is the set as people
see it (the recordings, the picture, the poem and the Read Me with each file's credit and
license); `make-samples.sh` copies it to `App/Samples` (bundled as a folder;
`FileLibrary.addSamples` copies it in on the first launch), adds `Password_zeig.zip` (made with
7-Zip from `Samples/texts/Secret Note.txt`, password `zeig`), and writes
`Samples/out/Zeig! Samples.zip`, the same set to attach for App Review. Change the set in
`Samples/files/`, never in `App/Samples`. Needs `brew install sevenzip`. `SampleFileTests` checks
that every archive opens, every song plays and the Read Me credits every file.

```bash
Samples/make-samples.sh
```

`SampleFileTests` opens every sample archive with the app's engines.

## Tests

```bash
swift test --package-path Packages/ZeigKit --scratch-path "$TMPDIR/zeigkit-build"
```

```bash
CARGO_TARGET_DIR=~/Library/Caches/Zeig/native/cargo cargo test --manifest-path Native/rars-ffi/Cargo.toml --lib
```

The Swift tests run on the Mac against the real libraries (the frameworks include a macOS
slice for this). They create, open, extract and compare every format Zeig can create, and also
cover passwords, archives with `../` paths (nothing may land outside the destination),
cancelling, cross-reading between engines, and the routing rule format by format.

### RAR test files

To test the RAR readers against archives made by RARLAB's own `rar`:

1. Put a few small files (a few MB at most) in `Native/fixtures/rar-input/`, ideally a
   subfolder, a non-English file name and an empty folder.
2. Optional: put ready-made `.rar` files in `Native/fixtures/rar-extra/`, such as RAR4 archives
   from an old WinRAR (rar 7 can't create those) or multi-volume sets.
3. Run:

   ```bash
   Native/scripts/make-rar-fixtures.sh
   ```

It makes RAR5 archives (normal, store, best, solid, password, encrypted names, recovery record,
split volumes), copies your extras, and writes `manifest.json` with every file's checksum. For
extras, `unrar` decides what the right contents are. `RarFixtureTests` then has both 7-Zip and
rars extract each one and compare. Commit
`Packages/ZeigKit/Tests/ZeigBackendsTests/Fixtures/RAR/archives/`.

## Project layout

```
App/                      entry point and tabs (thin); App/Samples is generated
App/Localizable.xcstrings every translation (en, zh-Hans, ja, ko), for the app and the widget
scripts/sync-strings.py   brings the catalog up to date with the code
Samples/                  the sample files (files/) and what builds them (make-samples.sh)
Packages/ZeigKit/         every Swift module; see its README for the dependency graph
Native/                   7-Zip, libarchive and rars, the bridges, and the build scripts
docs/native-builds.md     how the native libraries are built, and the odd parts explained
Native/zeig7z/README.md   the C layer over 7-Zip
Native/rars-ffi/README.md the Rust/UniFFI layer over rars, with a walkthrough
AGENTS.md                 conventions (for AI agents, and a good summary for people too)
```

## Licenses

| Component | License | Where |
|---|---|---|
| Zeig | MIT | `LICENSE` |
| 7-Zip 26.05 | GNU LGPL 2.1+, parts BSD 3-Clause; its RAR decoder carries the unRAR restriction (may not be used to re-create the RAR compressor) | `Native/vendor/7zip` |
| Zeig's 7-Zip bridge | GNU LGPL 2.1+ (derived from 7-Zip's Client7z sample) | `Native/zeig7z` |
| libarchive 3.8.10 | BSD 2-Clause | `Native/vendor/libarchive` |
| XZ Utils 5.8.4 | 0BSD | `Native/vendor/xz` |
| Zstandard 1.5.7 | BSD 3-Clause | `Native/vendor/zstd` |
| LZ4 1.10.0 | BSD 2-Clause | `Native/vendor/lz4` |
| rars 0.13.3 | Apache 2.0 | fetched by Cargo |
| UniFFI 0.32 | MPL 2.0 | fetched by Cargo |
| PageHeader / glass helpers | MIT (from HNReader, same author) | `ZeigDesign` |

7-Zip is used under the LGPL: its source, the bridge, and the script that builds them are all
in this repository, so the library can be modified and rebuilt. RAR creation uses rars, not
7-Zip's RAR code.
