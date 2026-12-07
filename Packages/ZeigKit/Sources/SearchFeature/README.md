# SearchFeature

The Search tab (`Tab(role: .search)` in the tab layout, the sidebar's Search beside it): file
names anywhere in the library, with a switch (`ScopeSwitcher` in `.pinnedTopBar`) between
**All Files** and **Archives**, each with its count. It has the shared top bar (`libraryTopBar`: back and forward, a large
title that collapses; no ⋯, nothing to offer there yet), and its own `LibraryNavigator` for
what it opens. Audio results play in the `AudioPlayer`, with the other audio results after them;
other files open in `filePreview`.

`SearchSession` holds the field's state and explains where `.searchable` must go on iOS 26+
(on this tab's NavigationStack, never on the TabView). In the tab layout the field is in the tab
bar (`fieldInTabBar`); beside the sidebar, and on iOS 18, it's in the page's own bar. Learned in
HNReader.
