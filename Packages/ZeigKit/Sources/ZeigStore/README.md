# ZeigStore

Persistent state, all `@MainActor @Observable`, shared through the SwiftUI environment.

| Type | Purpose |
|---|---|
| `AppSettings` | UserDefaults-backed settings: `routing` (rars always creates RAR; `rarsOpensRar` counts only in developer mode), whether the RAR note and the sample files were already shown (`hasSeenRarNote`, `hasAddedSamples`), default format and level, the last advanced settings per format, how file lists look (`fileViewStyle`, `fileSort`), rows hidden with Edit Sidebar (`hiddenSidebarRows`), whether the welcome guide was seen, developer mode (console, native output capture) and the Font Lab's choices. |
| `FileTag`, `TagColor`, `TagAttribute`, `TagStore` | Tags, like Files: a name and one of Finder's colors. A file's tags are in its `com.apple.metadata:_kMDItemUserTags` extended attribute (`TagAttribute`, "Name\nColor" strings in a binary plist), so they follow renames and moves and other apps can read them. `TagStore` keeps the list (names, colors, order; Red … Gray to start) in UserDefaults; renaming or deleting a tag rewrites the files through `FileLibrary.renameTag` / `removeTag`. `FileLibrary.setTag(_:on:adding:)` and `items(taggedWith:)` do the rest. |
| `FileViewStyle`, `FileSort`, `FileKind` | The ⋯ menu's View as (icons, list) and Sort by (name, kind, date, size; choosing the current key flips it, `choosing(_:)`; folders stay first by name), and the Browse page's Kinds (archives, one archive format, folders, other files) with `groups(in:)` for its rows and counts. |
| `FileLibrary` | The app's Documents folder: listing, search (`allItems`), importing (copies in, coordinated for iCloud and other providers), "Open in Zeig" (`adoptOpenedFile` empties the Inbox), new folder, rename, delete, move, duplicate, new folder with items, all folders, `commonFolder(of:)` (where something made from a selection goes), and `addSamples` (copies the bundled `Samples` folder in, dated now). `changeCount` goes up on every change; views reload on it. |
| `RecentStore` | The Recent list as JSON in Application Support: newest action per file, relative paths (survive container moves), `prune`, `move` after renames. |
| `FileItem` | A file or folder in the library, with its detected format. |
| `StorageReport` | What takes space in a folder (Settings › Storage): bytes by kind (archives, extracted folders, other), the largest files, and archives with their extracted folders next to them ("photos.zip" and "photos", "photos 2"). `scan` blocks; call it off the main actor. |
| `RecentDay` | The Recent list's day groups (Today, Yesterday, This Week, Earlier). |

Zeig never touches files outside `FileLibrary.root`; that's why nothing here needs
security-scoped bookmarks.
