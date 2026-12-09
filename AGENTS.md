# AGENTS.md

Instructions for AI coding agents (Claude Code, Codex, Cursor, …) working in this repository.
`CLAUDE.md` just includes this file. Humans: see `README.md`.

## What this is

A native archive app for iPhone and iPad (iOS 18+), in Swift 6 and SwiftUI, with Liquid Glass on
26+. It opens and creates many archive formats with three native engines: **7-Zip** (main),
**libarchive** (the formats 7-Zip can't create) and **rars** (RAR creation, checked by 7-Zip).
One thin app target; everything else is in the local package `Packages/ZeigKit` (one target per
module), plus the native code under `Native/`.

## Commands

```bash
Native/scripts/build-all.sh              # once after cloning, and after any change under Native/
xcodegen generate                        # after changing project.yml or adding/removing files under App/
Samples/make-samples.sh                  # after changing anything in Samples/ (rewrites App/Samples)
scripts/sync-strings.py                  # after changing UI text, once the app is built (updates App/Localizable.xcstrings)
xcodebuild -project Zeig.xcodeproj -scheme Zeig -destination 'generic/platform=iOS Simulator' build
swift test --package-path Packages/ZeigKit --scratch-path "$TMPDIR/zeigkit-build"
CARGO_TARGET_DIR=~/Library/Caches/Zeig/native/cargo cargo test --manifest-path Native/rars-ffi/Cargo.toml --lib
```

- The checkout lives in an iCloud-synced folder. **Never** put build output inside the repo
  (`-derivedDataPath ./build`, a plain `swift build` without `--scratch-path`, Cargo's `target/`):
  iCloud tags the files and code signing fails. Native intermediates go to
  `~/Library/Caches/Zeig/native` (the scripts do this).
- Before finishing a change: build the app for the simulator and run the package tests. After
  touching `Native/rars-ffi`, also run `cargo test` and `Native/scripts/build-rars.sh`.
- Don't run `-allowProvisioningUpdates` without asking: it changes the owner's developer account.

## Module map

| Module | Owns | May import |
|---|---|---|
| `ZeigCore` | `ArchiveFormat`, `FormatDetector`, `BackendRouter` + `BackendCapabilities` (the routing rule), `ArchiveBackend` protocol, `ArchiveEntry`, `ArchiveContents`/`ArchiveInfo`/`ArchiveStatistics`, `ArchiveError`, `PackRequest`, `FormatOptions` (advanced settings), `GuideTopic` (the App Guide's and Format Guide's explanations, in titled sections), `GuideDemo` + plans (the guide's Try it arithmetic), `ArchiveTree`, `FileNaming`, `NavigationHistory` (back/forward), `ZeigLog` (developer console log), `NativeOutputCapture`, `PictureInPictureState`, `PlayQueue` (the audio player's order), `PlayerIdleRule` (when the player goes away by itself), `TopBarButtons` (when the progress ring, Now Playing and console buttons come and go), `TransferEstimate` + `OperationActivityState` (a job's speed and time left; all jobs as one for the Live Activity), `TestData` (Developer's test archives) | Foundation |
| `ZeigBackends` | `SevenZipBackend`, `LibArchiveBackend`, `RarsBackend`, `ArchiveService` (routing, fallback, background work, rars check) | ZeigCore, CSevenZip, CLibArchive, ZeigRars |
| `ZeigRars` | UniFFI's **generated** Swift for rars. Never edit; run `build-rars.sh`. | ZeigRarsFFI |
| `ZeigStore` | `AppSettings`, `FileLibrary` (the app folder), `RecentStore`, `RecentDay`, `StorageReport` (Settings › Storage), `FileSort`/`FileViewStyle`/`FileKind` (⋯ menu, Browse's Kinds), `FileTag`/`TagAttribute`/`TagStore` (tags); `FileLibrary.addSamples` (the sample files) | ZeigCore |
| `ZeigDesign` | `PageHeader`, glass helpers (from HNReader), `ScopeSwitcher`, `LargeTitleItem`, `FileIcon`, `FileThumbnail`, `ExperimentalBadge` (Font Lab only), `OperationModel`/`OperationOverlay`, `OperationCenter` + `OperationsButton` + `OperationsSheet` (background compress/extract jobs: the top bar's ring, the progress sheet, the Live Activity), `AudioPlayer` + `AudioPlayerView` + `NowPlayingButton` (folder audio, background play), `FontTheme` (Font Lab roles), `ConsoleView` + `ConsolePictureInPicture` (developer console), `TopBarCover` + `coversTopBar()` (a sheet is up: the top bar's buttons wait), `hidesTabBar`, `keepsSwipeBack`, `showSettings`/`showConsole` | ZeigCore, ZeigActivity |
| `ZeigActivity` | `ArchiveActivityAttributes` (the Live Activity's attributes, shared with the `Widgets/` extension), `ArchiveActivityActions` (what its stop button reaches in the app) | ZeigCore, ActivityKit |
| `ArchiveFeature` | Navigation and the screens every tab pushes: `LibraryRoute`, `LibraryNavigator` (path + back/forward, one per tab), `LibraryStack`/`LibraryDestination`, `libraryTopBar` (every screen's bar and ⋯ menu), `FolderModel`/`FolderContent`/`FolderView`/`FolderMenu` (Files-style list or icons), `fileActions` (shared by every file list), `FileMenu`, `SelectionToolbar`, `TagSheet`/`TagDot`, `FileInfoSheet`, `filePreview` (every file preview, a sheet), `RenameField` (rename in place), `FilePasteboard`, `ArchiveView`, `PackSheet`, guide views (`AppGuideView`, `FormatGuideView`), `ArchiveActions` | ZeigCore, ZeigBackends, ZeigStore, ZeigDesign |
| `BrowseFeature` / `RecentFeature` / `SearchFeature` | One tab each; Browse also has the Browse page and the wide layout's `LibrarySidebar` (with Edit Sidebar) | the above + ArchiveFeature |
| `SettingsFeature` | Settings sheet, Storage, Backends, Developer (console, Font Lab, test archives), About (with the icon easter egg) / Privacy / Open Source, `WelcomeView` | the above + ArchiveFeature |
| `App/` | Entry point; the tab bar or sidebar layout and the navigators above both; "Open in Zeig"; the first-launch welcome; the progress sheet and `zeig://operations` | everything |
| `Widgets/` | The widget extension `ZeigWidgets`: only the Live Activity (`ArchiveActivityWidget`, laid out like Safari's downloads), and `StopArchiveJobsIntent` (also compiled into the app) | ZeigActivity, ZeigCore |
| `CSevenZip`, `CLibArchive`, `ZeigRarsFFI` | Binary targets built by `Native/scripts` | — |

Dependencies only point downwards. Feature modules don't import each other (except
ArchiveFeature, as listed). `Package.swift` is the source of truth; keep this table in sync.

## Conventions

- **Swift 6 strict concurrency.** Stores and view models are `@MainActor @Observable final class`.
  Backends are `Sendable` structs whose methods block; only `ArchiveService` calls them, from a
  detached task (`background`). Don't silence isolation errors with `@unchecked Sendable` or
  `nonisolated(unsafe)` unless a comment says why.
- **Typed throws for archive work:** backends and the service throw `ArchiveError`. Use
  `do throws(ArchiveError)` so `catch` blocks keep the type.
- **Routing lives in one place**: `BackendRouter` (rule) and `BackendCapabilities` (tables).
  Never choose a backend at a call site. `CapabilityTests` keeps the tables honest.
- **Views never call a backend directly.** They use `ArchiveService` through `ArchiveActions`
  (open, extract, test with password prompt and progress) or, in the create sheet, `create`.
- **Files stay in the app folder.** `FileLibrary` is the only code that copies files in
  (`importFiles`, `adoptOpenedFile`, `addSamples`); archives extract next to themselves. No security-scoped
  bookmarks anywhere else.
- **Advanced settings:** add a `FormatOption` in `FormatOptions` (stable `id`, one-line
  `summary`, a `guide` topic), read it with `request.value(id)` in the backend that creates the
  format, and add or reuse a `GuideTopic`. `everyOptionHasAGuideTopic` enforces the last part.
- **rars writes RAR and nothing else:** RAR is a normal format in the create sheet (App Review
  rejected "beta"/"experimental" wording under guideline 2.2, so don't bring it back). Every
  archive rars writes goes through `ArchiveService.verifyWithSevenZip`; the create sheet says some
  RAR apps may not open every archive fully and to keep originals (once as an alert, then under
  the format). Opening RAR stays with 7-Zip; rars opens it only through Developer's switch
  (`AppSettings.rarsOpensRar`, gated on developer mode in `routing`). The UI says "RAR", not
  "rars", except in Backends, Open Source and Developer.
- **Top bar:** every screen in a stack uses `.libraryTopBar(title:subtitle:menu:)`: back and
  forward in one capsule (the system back button is hidden; `keepsSwipeBack` keeps the swipe), a
  large title that collapses on scroll over the soft edge, the progress ring (while something is
  compressed or extracted), Now Playing (while the player has something loaded) and the console
  (developer mode) each in a capsule of their own
  (`RootView` hands them down as `topBarButtons`, changed only while no sheet covers the bar:
  every sheet's content gets `.coversTopBar()`, or a button changed behind it pops in or vanishes
  unseen; the bar animates them itself with `.animation(.topBar, value:)`, never `withAnimation`
  or a delay at the call site, since a change made as a sheet goes away carries no animation;
  Select ↔ ✓ uses the same `Animation.topBar`; the items have ids, or the bar matches
  them by position and a new one takes over its neighbor's slot), and
  one ⋯ menu whose items depend on the screen, with Settings added at the end. Extra rows under the bar go in
  `.pinnedTopBar { … }` (Search's switch, the archive's Extract All). No + or gear buttons of
  their own. `PageHeader` stays in ZeigDesign, unused by the tabs.
- **Navigation:** push with the stack's `LibraryNavigator` (`push`, `showFolder`, `show`), or a
  `NavigationLink(value: LibraryRoute…)`. Never a `navigationDestination` per screen: the
  back/forward history would miss it. New screens get a `LibraryRoute` case and a view in
  `LibraryDestination`.
- **Search field:** on iOS 26+ `.searchable` goes on `SearchView`'s NavigationStack, never on the
  `TabView` (that breaks the other tabs' list bounce). See `SearchSession`.
- **Liquid Glass:** for custom controls use `hnGlass(in:)`, `pageHeaderControl(in:)`,
  `hnGlassContainer()`. Never call `glassEffect` directly: the helpers carry the pre-26 fallback.
- **File lists work like Files** (icons or list, from the ⋯ menu; the list is): `List(selection:)` with
  `.contextMenu(forSelectionType:menu:primaryAction:)`. The primary action opens (tap), the menu
  is the long-press menu, and the selection binding gives two-finger drag selection. While
  selecting, `SelectionToolbar` (a `.bottomBar` toolbar) replaces the tab bar. Moving goes
  through the system's move sheet (`fileMover`). Don't put
  `Button`s or `NavigationLink`s in rows: a `Button` row takes the long press and the menu never
  appears. Selecting is the list's edit mode, mirrored by `FolderModel.isSelecting`, which
  animates every change: set it plainly, and the circles, the bar's Select All/✓
  (`TopBarSelection`) and the selection toolbar come and go together, both ways.
- **Previews are sheets:** open a file with `.filePreview($url)` (Quick Look in a sheet with ×
  and Share), never `.quickLookPreview` (a full-screen cover). Audio the player takes goes to
  `AudioPlayer.play`, which opens the player's own half-height sheet; a song from inside an
  archive is played from a temporary copy the player owns and removes. There's no mini player:
  a minimized player comes back through the top bar's Now Playing button.
- **Renaming happens in place** (`FolderModel.renaming` → the row's or tile's `RenameField`),
  like Files: no rename alert.
- **Sheets close with × at the top left** (`.cancellationAction`, `xmark`), not Done. Task
  sheets use icons too: × to cancel, ✓ (`checkmark`, `.confirmationAction`) for the verb.
- **Compressing and extracting are background jobs** (`OperationModel.runJob` →
  `OperationCenter`): no overlay; the top bar's ring, the progress sheet and the Live Activity
  show them. A sheet that starts one closes at once; report its errors with
  `OperationCenter.shared.post`. Opening and testing still use the overlay (`run`); getting a
  file out of an archive to preview it shows a ring on its row instead (`ArchiveModel.previewing`).
- **Swipe actions that ask first don't use `role: .destructive`**: that role removes the row at
  once, and removing it again after the confirmation crashes the list ("invalid number of
  items"). Use `.tint(.red)`. A destructive role is fine only when the data goes immediately.
  Deleting files asks first (`FolderModel.confirmingDelete`; it can't be undone), so the file
  list's swipe uses `.tint(.red)`.
- **Fonts:** text in lists, headers and guides uses `@Environment(\.fontTheme)`
  (`fonts.font(.fileName)`, `.title`, `.subtitle`, `.indicator`, `.guide`) so the Font Lab applies
  everywhere. The theme is set at the app's root so sheets get it too.
- **Logging:** engines and the router log through `ZeigLog` (shown by the developer console).
  Log decisions, timings and errors; never passwords or file contents.
- **UI text:** sentence case, short, plain. Say what happens, not how it works.
- **Translations (en, zh-Hans, ja, ko):** one String Catalog, `App/Localizable.xcstrings`, for
  the app, the widget extension (which compiles it too) and every module: they look text up in
  the main bundle, so no `bundle:` arguments. Literals in `Text`, `Button`, `Label`… are
  translated as they are. Text held as a `String` (titles, alerts, subtitles, anything a model
  builds) must be `String(localized:)` where it's made, or a `String.LocalizationValue`
  parameter that the type translates (`GuideTopic`, `FormatOption`); a plain `"…"` there stays
  English. Whole sentences with interpolation (`"Delete “\(name)”?"`), never glued pieces, since
  word order differs (`OperationKind.doing`, `RecentEntry.Action.detail`). File names, format
  names and log messages aren't translated. After changing text: build, run
  `scripts/sync-strings.py`, and translate what it reports into all three languages. Check a
  language with `simctl launch … -AppleLanguages "(ja)"`.
- **Accessibility:** every icon-only button gets an `accessibilityLabel`.

## Native code

- `Native/zeig7z` (C/C++, LGPL like 7-Zip) and `Native/rars-ffi` (Rust + UniFFI) each have a
  README with the full workflow. `docs/native-builds.md` covers the build scripts.
- 7-Zip paths: UTF-8 straight into `FString`; never `us2fs`/`fs2us`.
- libarchive calls run inside `withUTF8Locale`.
- Keep `zeig7z.h` fully documented: ownership and lifetime of every pointer, error behavior.

## Documentation rules

- Every public type gets a doc comment saying what it's for and any non-obvious constraint.
  Comments explain *why*, not what the next line does.
- Each module folder has a `README.md`: what it owns, its main types, how to extend it. Update
  it in the same change as the code.
- Behavior the user can see (formats, limits, defaults) is documented in the root README.

## Tests

Swift Testing (`import Testing`) in `Packages/ZeigKit/Tests`:

- `ZeigCoreTests`: routing rule (format by format), detection, naming, option mapping.
- `ZeigStoreTests`: library, Recent, settings (temporary folders, in-memory stores).
- `ZeigBackendsTests`: real round trips through all three libraries for every creatable format,
  passwords, zip-slip, cancellation, cross-reading between backends, capability tables, and
  `RarFixtureTests` (archives made by RARLAB's rar; run `Native/scripts/make-rar-fixtures.sh`).

Logic and backend behavior must have tests. A bug found in a backend gets a test that reproduces
it, and a `differences(…)` message so failures say what differs.

## Gotchas

- Foundation has its own `ProgressReporter` (26 SDKs); ours is `ArchiveProgress`.
- Several `.alert`s on one view work, but the Simulator's screenshots lag behind: wait before
  concluding one didn't show. Simulator taps on a `Toggle` sometimes need a short hold.
- `ArchiveEntry.index` is the backend's index. Pass entries back to the same backend
  (`ArchiveListing.backend`) that listed them.
- Single-file formats (gzip, xz, zstd, …) take exactly one file; `PackSheet` prevents anything else.
- `.environment` modifiers apply inward only: a `.sheet` attached outside one doesn't see it.
- A modifier on a `Form` or `List` `Section` applies to every row in it: a `.sheet` there presents
  once per row, UIKit refuses the extras and the sheet underneath closes too (Developer's Show
  Welcome Guide closed Settings). Attach sheets to the whole form (`SettingsView`), not a section.
- `PageHeader`'s title has `minimumScaleFactor(0.6)`; give short root titles `.fixedSize()` or they
  shrink next to the controls.
- The console's picture-in-picture window is video (`ConsolePictureInPicture` draws the log into
  frames). The Simulator reports PiP as unsupported, so the option is hidden there: test it on a
  device, and keep the press rules in `PictureInPictureState`, where tests can reach them. It
  needs the `audio` background mode, which the app declares for its audio player.
- Background audio is there for `AudioPlayer` (a folder's songs in order, on in the background,
  with Lock Screen controls). App Review rejected 0.3.1 for declaring it with no audio feature
  (guideline 2.5.4): keep the player working in the background, or remove the mode. The player
  and the console's PiP share one audio session: PiP leaves it alone while the player is active,
  and the player puts PiP's mixable category back when it stops.
- `App/Samples` is generated by `Samples/make-samples.sh` and bundled as a folder reference;
  don't edit it by hand: the set lives in `Samples/files/`. Every file there needs its credit and
  license in its Read Me (`SampleFileTests.readMeCreditsEveryFile`). Homebrew's `7zz` has no RAR codec ("Unsupported Method" on any RAR):
  test RAR with the app's 7-Zip (`SampleFileTests`, `RarFixtureTests`), not with `7zz`.
- The app icon is `App/App.icon` (Icon Composer). XcodeGen 2.44 doesn't know `.icon` and would add
  its PNGs as loose files, so `project.yml` declares it under `options.fileTypes` as one file.
  `App/AppSplash.icon` is an alternate icon (`ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`). The
  Simulator changes it but fails to show iOS's confirmation alert, reports an error, and may then
  refuse to change it back: check icon switching on a device.
- The app's name is "Zeig!" (`CFBundleDisplayName`, `AppInfo.displayName`); the target, modules and
  bundle ID stay `Zeig`. Text the user reads says "Zeig!".
- Sizes in archive headers are untrusted and can be anything: sum them with
  `addingSaturating`, never `+` (two huge ones trap and crash the app on opening).
- `fileMover` and friends set `isPresented` to false *before* their completion handler runs. Don't
  derive that flag from data the handler needs (`FolderModel.moving` is separate for this reason:
  deriving it dropped moved files from Recent).
- Hide the tab bar with `hidesTabBar(_:)`, never `.toolbar(.hidden, for: .tabBar)` or UIKit
  yourself. It uses SwiftUI's `toolbarVisibility` (UIKit's `setTabBarHidden` raced SwiftUI on
  iOS 27 and the bar came back over the selection toolbar), except under the Search tab
  (`hidesTabBarThroughUIKit()`), where SwiftUI's modifier ends the search for good. `.bottomBar` toolbars don't exist on macOS, where the package builds for tests: keep
  them behind `#if os(iOS)`.
- Two-finger selection is a drag that the list keeps following only while the rows stay put:
  don't change what's above the list when selecting starts (the folder's subtitle stays; it
  disappearing shifted the rows and ended the drag after one row). In a `List` with rows that
  can't be selected, mark them `.selectionDisabled()` (Storage crashed when the drag crossed
  into another section).
- The app resizes: iPad windows, and the iPhone Duo, whose narrow outer screen and wide inner one
  swap when it folds (the "iPhone Duo" simulator; its hinge is set with the simulator tools).
  `RootView` switches between the tab bar and the sidebar by size class (and back to the tab bar
  when the sidebar is hidden on a wide screen), which rebuilds every view: that's safe only because each tab's `LibraryNavigator`, the chosen tab and the search
  live in `RootView`, above both layouts. Keep any state that must survive folding there (or in
  a store), never in `@State` below the switch.
- Beside the sidebar, screens pushed in the detail column don't inherit the environment set
  around their `NavigationStack` (a missing navigator crashed the app). `LibraryStack` hands the
  navigator and `libraryLayout` to every destination; anything else a pushed screen needs from
  the stack must be handed over the same way.
- On the Duo the system puts the status bar, the tab bar and the bars' buttons in a column at
  the side, so the top has no safe area. System bars handle it; a custom bar pinned to the top
  needs room of its own (as `PageHeader`'s `VerticalBarTopMargin`) or it touches the edge.
- Tags live on the files, in the `com.apple.metadata:_kMDItemUserTags` extended attribute
  (`TagAttribute`), so renames and moves keep them with no bookkeeping. `TagStore` only holds the
  list of tags; renaming or deleting one rewrites the files (`FileLibrary.renameTag`, `removeTag`).
- A `UIColor` dynamic provider written inside a view is main-actor isolated, and SwiftUI
  resolves colors on its render thread: Swift 6's runtime check crashes the app. Mark the
  closure `@Sendable` (see `SidebarBackground`).
- Beside the sidebar, `.pinnedTopBar` (a `safeAreaBar` on 26+) takes away a `List`'s leading
  margin: all of it on the Duo, part of it on iPad. Give each row
  `.pinnedListRowMargin(besideSidebar: layout == .split)`; on the `List` itself it does nothing,
  and padding adds to what's left, so it lands differently per device.
- Hiding the system back button (for our back/forward) also turns off the edge swipe back.
  `LibraryStack` puts it back with `keepsSwipeBack()`.

- The Live Activity (`ArchiveActivityAttributes`, drawn by `Widgets/`) only shows outside the
  app: in the Dynamic Island and on the Lock Screen. iOS lets the app start one only while it's on
  screen, so `OperationCenter` starts it with the first job. The extension has its own bundle ID
  (`top.kitsune.zeig.widgets`), which a device build has to register (automatic signing in Xcode;
  ask before `-allowProvisioningUpdates`). Its stop button is an App Intent
  (`Widgets/StopArchiveJobsIntent.swift`) compiled into both targets: the extension names it, iOS
  runs it in the app, and it reaches the jobs through `ArchiveActivityActions`. With no job
  running (iOS ended the app mid-job) the button takes the leftover activity away. Updates carry
  a stale date (`freshFor`, kept fresh by a `heartbeat`): once iOS suspends the app in the
  background they stop, and the activity says the job is paused. The sample files finish too
  fast to see it: use Developer › Make Test Archive. An overloaded Mac (several simulators,
  heavy swapping) can starve the app so it misses the background-time expiry and iOS kills it
  (`0x2182BAD2`): shut down the simulators you aren't using before judging that.
- iCloud's Optimize Mac Storage can turn files in the checkout into cloud-only placeholders
  (`ls -lO` says `dataless`; `find … -flags +dataless` lists them), including
  `Packages/ZeigKit/Frameworks`. Builds and `grep -r` then hang instead of failing. Get them
  downloaded (Finder › Download Now) before building.

## Don't

- Don't add third-party Swift packages, or new native libraries, without asking.
- Don't commit the generated `.xcodeproj`, `App/Info.plist` or `Packages/ZeigKit/Frameworks`.
- Don't edit `Sources/ZeigRars/ZeigRars.swift` by hand.
- Don't change the bundle ID (`top.kitsune.zeig`) or team ID without asking.
- Don't make rars the default for anything, or the one that opens RAR outside Developer mode.
