# ZeigCore

What Zeig knows about archives, with no UI and no native code: Foundation only, so it's quick
to test and every other module can use it.

## Main types

| Type | Purpose |
|---|---|
| `ArchiveFormat` | Every format Zeig names: display name, extensions, single-file or not, password support, the common four. |
| `FormatDetector` | Format from the first bytes (signatures), with the name only breaking ties (gzip vs tar.gz). |
| `BackendCapabilities` | **Tune here:** what each engine reads and writes *as Zeig uses it*. `CapabilityTests` checks them against the real libraries. |
| `BackendRouter` | **The routing rule** (see its doc comment and the root README), plus the fallback engine and the creatable formats in display order. |
| `RoutingSettings` | What the router needs from settings: whether rars may create RAR (the app always says yes; tests say no to check 7-Zip-only routing) and whether it opens RAR (Developer). |
| `ArchiveBackend` | The protocol the three engines implement: list, extract, test, create. Blocking. |
| `ArchiveEntry`, `ArchiveListing` | One item in an archive (with `sanitizedPath`), and what opening found. |
| `ArchiveContents`, `ArchiveInfo`, `ArchiveStatistics` | What a backend's `list` returns: entries plus what the engine knows about the whole (format name, method, solid, size, volumes, comment); counts, sizes and ratio for the Info sheet. |
| `ArchiveError` | Every engine's errors mapped to one set, with a user message, a detail and `allowsFallback`. |
| `ArchiveProgress` | Progress callback; return `false` to cancel. (Not `ProgressReporter`: Foundation has one.) |
| `CompressionLevel` | Store … Ultra, mapped onto each engine's scale. |
| `PackRequest` | Everything needed to create an archive. `value(_:)` falls back to option defaults. |
| `FormatOptions`, `FormatOption` | **Add advanced settings here:** per-format options with a one-line summary and a guide topic. |
| `GuideTopic` | The full explanations: `formats` and `settings` for the Format Guide and the ⓘ buttons, `app` for the App Guide (Settings › Help). Every topic is a summary plus titled `sections` (a symbol each) and an optional `footnote`; `body` is the same text as paragraphs. `GuideTopicTests` keeps them sectioned. |
| `GuideDemo`, `SplitPlan`, `RecoveryPlan`, `SolidPlan`, `DictionaryPlan` | The arithmetic behind the guide's "Try it" examples (split parts and their names, recovery record size and what it repairs, what a solid archive decompresses or loses, whether the dictionary reaches a repeat). Made-up sizes in binary units, like the create sheet. `GuideDemoTests` checks every number the views show. To add one: a `GuideDemo` case, its topic in `forTopic`, a plan here with tests, and its view in `GuideDemoViews`. |
| `ArchiveTree` | An archive's flat entry list as folders (implicit folders included), for browsing and extracting a folder. |
| `PictureInPictureState` | What a press on the console's picture-in-picture control means, without AVKit, so it can be tested: if the window isn't up, a press brings it up. "On" is only what iOS confirmed. |
| `PlayQueue` | The audio player's order: the audio files of a list (others skipped), where it started, next/previous, and the back button's rule (restart a song a few seconds in). Pure, so tests reach it. `isAudio` is the formats every system plays; `oggExtensions` (Ogg, Opus) count only where the system decodes the codec inside: `oggCodec(header:)` reads it from the file's first bytes and `AudioPlayer.canPlay` asks the system (iOS has Opus, not Vorbis). |
| `TopBarButtons` | Which of the top bar's optional buttons show (progress ring, Now Playing, console). While Settings or the player covers the bar none is added, so the button comes in, animated, once the sheet has closed; removing one happens at once. |
| `OperationKind`, `OperationSnapshot`, `TransferEstimate`, `OperationActivityState` | Background compress and extract jobs: what a job does, one job's state, speed and time left from the backend's byte counts (smoothed, samples at least half a second apart, a count going backwards starts over), and every job as one for the top bar's ring and the Live Activity (the activity's `ContentState`). `OperationProgressTests` covers them. |
| `TestData` | Made-up file contents (hex digits: half compressible, quick to make) for Developer › Make Test Archive, in binary sizes from 100 MB to 2 GB. |
| `PlayerIdleRule` | When the player and its Now Playing button go away by themselves: 5 minutes unused with nothing playing, or 5 other files previewed since it was last used. Never while music plays. |
| `ZeigLog`, `NativeOutputCapture` | The developer console's log (thread-safe ring buffer, also sent to the unified log), and copying stdout/stderr into it. |
| `FileNaming` | "name 2.ext", compound extensions, archive names, extraction folders. `unique` treats an existing split set ("name.part1.rar") as taken. |
| `NavigationHistory` | A stack's path plus the screens to go forward to again, like a browser: it works out back, swipe, push, forward and jumps from the path before and after, so the stack can change the path on its own (the swipe back). |
| `UInt64.addingSaturating` | Adds sizes that come from archive headers without trapping: an archive can claim any size. |

## Extending

- **New format:** add a case to `ArchiveFormat` (with extensions), a signature in
  `FormatDetector` if it has one, the format to `BackendCapabilities` for the engine(s) that
  handle it, and handler names in `SevenZipBackend.handlerNames` or the writer setup in
  `LibArchiveBackend.configure`. The router needs no change. Add it to the router tests.
- **New advanced setting:** see `FormatOptions`' doc comment.
- **Text the user reads** is translated where it's made: `String(localized:)`, or a
  `String.LocalizationValue` parameter (`GuideTopic`, `FormatOption` and its choices take one and
  translate it). The translations are in the app's catalog (`App/Localizable.xcstrings`); run
  `scripts/sync-strings.py` after changing any. Log messages and engine details stay English.
