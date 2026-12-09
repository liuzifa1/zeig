# Zeig! — App Store Connect Metadata (version 0.4.1)

## Listing Fields

- **App Name:** `Zeig!`
- **Version:** `0.4.1` (build 1; `MARKETING_VERSION` in `project.yml`)
- **Subtitle (27 / 30 chars):** `ZIP, 7z, RAR & Tar Archives`
- **Primary Category:** `Utilities`
- **Secondary Category:** `Productivity`
- **Copyright:** `© 2026 Zifa Liu`
- **Price:** Free
- **Age Rating:** 4+
- **Support URL:** `https://liuzifa1.github.io/zeig/` (`docs/index.html`, GitHub Pages from `main` `/docs`)
- **Privacy Policy URL:** `https://liuzifa1.github.io/zeig/privacy-policy.html`
- **Keywords (83 / 100 chars):**
  ```
  zip,7z,rar,tar,unzip,unrar,archive,extract,compress,file,manager,7zip,zstd,iso,gzip
  ```

### Promotional Text (158 / 170 chars)

```
Open and create ZIP, 7z, tar, GZIP, Zstandard, ISO, and more directly on iPhone and iPad. Powered by 7-Zip and libarchive, 100% offline with zero tracking.
```

### Description

```
Zeig! is a fast, native archive manager for iPhone and iPad. Browse files like the Files app, peek inside archives before extracting, and create compressed archives in dozens of formats, all offline on your device.

OPEN & CREATE ARCHIVES ON DEVICE
• Create & open: ZIP, 7z, RAR, TAR, TAR.GZ, TAR.BZ2, TAR.XZ, TAR.ZST, TAR.LZ4, GZIP, BZIP2, XZ, Zstandard, LZ4, Lzip, LZMA, Unix compress (.Z), ISO, CPIO, XAR, and WIM.
• Open & extract: CAB, DMG, LZH, AR, DEB, ARJ, CHM, RPM, MSI, SquashFS, VHD/VHDX, VMDK, and many more formats detected automatically by content.
• Every RAR archive Zeig! creates is checked with 7-Zip.

INSPECT BEFORE YOU EXTRACT
• Browse the folder tree inside any archive with file sizes, dates, and lock indicators on encrypted items.
• Tap any file inside an archive to preview it right away.
• Extract a single file or folder, or tap Extract All to unpack into a folder next to the archive.
• Run Test Archive to verify integrity, or open Info to see compression savings, method, and engine details.
• Compressing and extracting keep going while you use the app, with progress in the Dynamic Island and on the Lock Screen.

PLAY YOUR MUSIC
• Tap a song to play it, then the rest of the folder in order.
• Keeps playing in the background, with Lock Screen and Control Center controls.

BUILT FOR iPhone & iPad
• Files-style lists and icons with thumbnails, rename in place, tags, sorting, drag selection, and the system Move sheet.
• Create archives with custom names, compression levels, optional passwords (ZIP AES-256 / ZipCrypto, 7z, RAR), and per-format Advanced settings explained in the built-in Format Guide.
• Recent grouped by day, instant Search, and Open in Zeig! from Files and other apps.
• Sidebar layout on iPad and on the open iPhone Duo; Liquid Glass on iOS 26 and later.
• Sample files to try it out on first launch.
• In English, Simplified Chinese, Japanese, and Korean.

PRIVATE BY DESIGN
• Works 100% offline: your files never leave your device.
• No accounts, no ads, no analytics, and no tracking.
• Passwords are used only for the current operation and are never stored.

Not affiliated with 7-Zip, libarchive, or RARLAB. RAR is a trademark of win.rar GmbH.
```

## App Review Notes

The notes field takes at most 4,000 characters: paste `AppReviewNotes.txt`, a condensed
`AppStoreReview.md`.

## App Privacy (Nutrition Label)

- **Data Not Collected:** Zeig! does not collect, sell, share, or track any user data. No third-party SDKs, no analytics, and no network connections.

---

## Screenshot Asset Inventory

All images are opaque (App Store Connect rejects an alpha channel). Re-render with
`swift render_screenshots.swift` from this folder.

### iPhone 6.3" Display (`1206 × 2622`, Display P3) — required slot

`browse-6.3.png`, `archive-6.3.png`, `create-6.3.png`, `recent-6.3.png`: the same scenes as
below, scaled from the 6.5" layout.

### iPhone 6.5" Display (`1284 × 2778`, Display P3) — optional slot

| File | Scene | Headline |
|---|---|---|
| `browse.png` | Browse tab with expanded folder & thumbnails | Open and manage every archive format |
| `archive.png` | Opened `.7z` archive tree, encrypted badge & Extract All | Inspect and extract exactly what you need |
| `create.png` | New Archive sheet (format, compression level, password) | Create ZIP, 7z, tar and more on device |
| `recent.png` | Recent tab grouped by Today & Yesterday | Pick up recent archives where you left off |

### iPad 13" Display Portrait (`2048 × 2732`, Display P3)

| File | Scene | Headline |
|---|---|---|
| `browseiPad.png` | Browse tab with expanded folder & thumbnails | Open and manage every archive format |
| `archiveiPad.png` | Opened `.7z` archive tree, encrypted badge & Extract All | Inspect and extract exactly what you need |
| `createiPad.png` | New Archive sheet (format, compression level, password) | Create ZIP, 7z, tar and more on device |
| `recentiPad.png` | Recent tab grouped by Today & Yesterday | Pick up recent archives where you left off |

### iPhone Duo, open (`2853 × 2007` landscape, Display P3)

The inner screen, open flat, showing the sidebar layout. Raw captures are `raw/<scene>-duo.png`
from the "iPhone Duo" simulator with the hinge open.

| File | Scene | Headline |
|---|---|---|
| `browseDuo.png` | Sidebar + Browse with expanded folder & thumbnails | Open and manage every archive format |
| `archiveDuo.png` | Opened `.7z` archive, encrypted file & Extract All | Inspect and extract exactly what you need |
| `createDuo.png` | New Archive sheet over the sidebar layout | Create ZIP, 7z, tar and more on device |
| `recentDuo.png` | Recent grouped by Today & Yesterday | Pick up recent archives where you left off |
