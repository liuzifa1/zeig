# Reply to App Review

Hello App Review Team,

Thank you for your message. Here is the requested information.

## 1. Physical-device recording and permissions

Zeig! is a completely offline, on-device archive utility. It has no accounts, purchases, subscriptions, paid features, ads, analytics, public/user-generated content service, reporting, or blocking flows, and it never makes network requests.

Zeig! does not request Location, Contacts, Camera, Microphone, Photos, Local Network, or App Tracking Transparency permissions.

Capabilities declared in `Info.plist`:
- **Files app integration (`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`):** exposes Zeig's sandboxed `Documents` folder in the Files app as `On My iPhone › Zeig` (`On My iPad › Zeig`). Files opened from other apps (`CFBundleDocumentTypes` / "Open in Zeig") are copied or moved into Zeig's own folder before processing.
- **Export compliance (`ITSAppUsesNonExemptEncryption: false`):** password-protected archive encryption (ZIP AES-256 / ZipCrypto, 7z AES-256, optional RAR) is strictly local on-device file archiving with no network transmission.
- **Background Modes (`UIBackgroundModes: [audio]` — Guideline 2.5.4):** as of 0.4.0, Zeig! has a music player. Tapping a song plays the rest of the folder's audio in order; playback continues in the background and on the Lock Screen, with Lock Screen and Control Center controls (`AVAudioSession` playback, `MPNowPlayingInfoCenter`, `MPRemoteCommandCenter`). To check it, open the bundled **Samples** folder, tap **Clair de Lune**, then lock the device or go to the Home Screen.

## 2. Tested devices

The submitted iPhone/iPad build was tested on:
- iPhone 15 Pro
- iPad Pro (2021)

Simulator verification during asset preparation was also performed on:
- iPhone 17 Pro Max — iOS 26.2
- iPad Pro 13-inch (M5) — iPadOS 26.2
- iPhone Duo (inner and outer screens)

## 3. Purpose and functionality

Zeig! is a native archive manager for iPhone and iPad (iOS / iPadOS 18+, with Liquid Glass on 26+) that opens and creates archives locally on the device.

Key features:
- **Broad format support:** opens and creates ZIP, 7z, TAR, compressed tar formats (`tar.gz`, `tar.bz2`, `tar.xz`, `tar.zst`, `tar.lz4`), GZIP, BZIP2, XZ, Zstandard, LZ4, Lzip, LZMA, Unix compress (`.Z`), ISO, CPIO, XAR, and WIM. Opens RAR, CAB, DMG, LZH, AR, DEB, ARJ, CHM, RPM, MSI, SquashFS, VHD/VHDX, VMDK, and other formats detected by 7-Zip from content.
- **Files-style browsing:** navigate folders in place with back/forward history, expand subfolders inline, view Quick Look thumbnails for images/PDFs/text, use two-finger drag or `⋯ > Select` for multi-selection, rename in place, add tags, and move files via the system move sheet.
- **Inspect & extract selectively:** browse inside an archive folder by folder before extracting, preview individual files in Quick Look, extract a single file/folder via long-press, or tap **Extract All** to extract into a sibling folder.
- **Music player:** plays a folder's songs in order, in the background, with Lock Screen controls; minimized, it comes back through the top bar's **Now Playing** button.
- **Passwords & archive tools:** prompt for passwords on encrypted archives (passwords are never stored), run **Test Archive**, share archives, and inspect archive statistics (**Info**: compression ratio, space savings, file/folder counts, method, solid mode, and engine used).
- **Create archives:** configure archive name, format, compression level, optional password (ZIP, 7z, and RAR), and per-format **Advanced settings** with built-in **Format Guide** explanations.
- **Recent, Search, and "Open in Zeig":** day-grouped recent activity, instant filename/archive search, and importing archives shared from Files or other apps.
- **RAR creation:** RAR is one of the formats in the create sheet; every RAR Zeig! writes is checked with 7-Zip.

## 4. Review instructions

No credentials, account, subscription, activation code, or external sample file is required. On first launch Zeig! adds a **Samples** folder with two piano pieces, a picture, a poem and `Password_zeig.zip` (password: `zeig`).

1. **Browse:** open **Samples**. Tap a file to preview it; tap `Password_zeig.zip` and enter `zeig` to look inside.
2. **Music (Guideline 2.5.4):** tap **Clair de Lune**, then lock the device or go to the Home Screen: it keeps playing and the next piece follows. Minimize the player and bring it back with **Now Playing** in the top bar.
3. **Create:** long-press one or more files and choose **Compress** (or `⋯ > Select`, pick items, tap **Compress**). Choose a format (ZIP, 7z, RAR, tar…), level and optional password, then **Create**.
4. **Inside an archive:** tap a file to preview it, long-press an item to extract just that item, or tap **Extract All**. The `⋯` menu has **Test Archive**, **Share** and **Info**.
5. **Recent** shows day-grouped history; **Search** finds files and archives by name.
6. Files work like the Files app: rename in place, tags, sort and list/icon views from the `⋯` menu. Add files with `⋯ > Import from Files…` or in Files under `On My iPhone › Zeig!`.
7. Optional: open any `.zip`, `.7z`, `.rar`, or `.tar.gz` from the Files app with **Open in Zeig!**.
8. Optional: `⋯ > Settings` has **Storage**, **Format Guide**, **Backends**, **Privacy Policy** and **Open Source Acknowledgements**.

## 5. Services and technology

Zeig! requires no remote data, server, authentication, payment, analytics, advertising, cloud-file, or AI service. All archive inspection, extraction, and creation happen locally on the device.

The app embeds open-source native archive engines built from source:
- **7-Zip 26.05** (`Native/vendor/7zip` and `Native/zeig7z`, GNU LGPL 2.1+ and BSD 3-Clause parts; RAR decompression carries the unRAR restriction and is never used for RAR creation). Full source and build scripts are included in the repository.
- **libarchive 3.8.10** (BSD 2-Clause), linked with **XZ Utils 5.8.4** (0BSD), **Zstandard 1.5.7** (BSD 3-Clause), and **LZ4 1.10.0** (BSD 2-Clause).
- **rars 0.13.3** (Apache 2.0) via **UniFFI 0.32.2** (MPL 2.0) — independent Rust RAR implementation that writes RAR archives (never opens them outside developer mode); every RAR it writes is checked with 7-Zip.
- Full component versions, licenses, and repository links are displayed in-app under **Settings > Open Source Acknowledgements**.
- Apple APIs: SwiftUI, QuickLook, QuickLookThumbnailing, UniformTypeIdentifiers, system `fileImporter` / `fileMover`, and AVFoundation and MediaPlayer (the music player and its Now Playing controls), and AVKit.

## 6. Regions, regulation, and third-party material

Zeig! has no regional differences in features, pricing, or availability.

Zeig! is not a regulated service and provides no protected third-party media, financial, medical, gambling, cryptocurrency, or other regulated content. Open-source libraries are used in compliance with their respective licenses, listed in-app. Zeig! is not affiliated with or endorsed by 7-Zip, libarchive, or RARLAB. RAR is a trademark of win.rar GmbH.

This information is also provided in the App Review Information Notes field.

Thank you.
