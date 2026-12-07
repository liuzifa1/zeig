# App

The thin app target: `ZeigApp` creates `AppSettings`, `FileLibrary` and `RecentStore` and puts
them in the environment. `RootView` holds everything that says where you are, one
`LibraryNavigator` per tab, the chosen tab and the search, and shows one of two layouts:

- **Narrow** (`horizontalSizeClass` compact: an iPhone, a folded iPhone Duo, a narrow iPad
  window): a tab bar with Browse, Recent, and Search in the tab bar's search slot.
- **Wide** (regular: an open iPhone Duo, a wide iPad window): like Files, `LibrarySidebar`
  (Recent, Search, Locations, Kinds, Tags) beside the chosen screen, with no tab bar. Hiding
  the sidebar (`sidebarHidden`) shows the tab layout instead, with `\.showSidebar` set so every
  top bar has a button to bring the sidebar back.

Swapping the layouts rebuilds the views, which is fine only because the navigators live here,
above both: folding a Duo keeps your place. Beside the sidebar, Browse's first screen is the
sidebar's choice (`pinnedDepth` 1).

It also creates the `TagStore` (in `ZeigApp`), opens the app in the Zeig! folder, adds the
sample files on a fresh install (`App/Samples`, made by `Samples/make-samples.sh`, copied in by
`FileLibrary.addSamples` once: `AppSettings.hasAddedSamples`, and only if the welcome guide was
never seen, so updating users don't get them), shows the welcome guide (a sheet) on the first
launch,
presents Settings and the console, and handles "Open in Zeig" (`onOpenURL` →
`FileLibrary.adoptOpenedFile` → the file shown on Browse inside its folders). `Info.plist` is
generated from `project.yml`, with the `audio` background mode for the audio player (and the
console's picture in picture). The player is a sheet here (opened by `AudioPlayer.play`, or by
the top bar's Now Playing button after it was minimized); there's no mini player. `RootView`
also decides the top bar's console and Now Playing buttons (`TopBarButtons`): one switched on
behind Settings or the player comes in with a bounce once that sheet has closed. `AudioPlayer.shared` is put in the environment by `ZeigApp`.
