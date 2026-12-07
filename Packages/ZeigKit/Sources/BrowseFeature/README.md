# BrowseFeature

Browse, like the Files app's:

- **`BrowseView`**: the Browse tab (tab layout). Its stack's root is the Browse page
  (`BrowseHome`): **Locations** (the Zeig! folder), **Kinds** (Archives, each archive format
  that has files, Folders, Other Files, with counts) and **Tags**, in sections that fold. The
  app opens the tab already in the Zeig! folder, so the Browse page is one step back. Its ⋯ has
  **Edit**.
- **`LibrarySidebar`**: the sidebar of the wide layout (an open iPhone Duo, a wide iPad window),
  in place of the tab bar: Recent and Search at the top, then Locations, Kinds and Tags, on
  Files' tinted background with icons in the accent color. Its ⋯ has **Edit Sidebar** and the
  app items; the system adds the button that hides it (the app then shows the tab bar).
  `SidebarItem` is what it can pick.
- **`SidebarEditList`**: Edit and Edit Sidebar: every row with a check to show or hide it
  (`AppSettings.hiddenSidebarRows`, ids in `SidebarRow`, shared by both lists), and tags in
  their own order (drag) with delete (asks first: it takes the tag off every file).
- **`TagRowMenu`**: Rename Tag… and Delete Tag on a tag row's long press.

Every row pushes a `LibraryRoute` (a folder, a kind or a tag), shown by `FolderView`
(ArchiveFeature). The tab's `LibraryNavigator` belongs to the app (`RootView`), so the place
survives the layout changing.
