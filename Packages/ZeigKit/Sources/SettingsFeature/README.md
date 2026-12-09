# SettingsFeature

The Settings sheet, laid out like Filz!'s: a Form in its own NavigationStack with a close
button at the top right. Opened from every ⋯ menu (the sidebar's in the wide layout).

| View | Content |
|---|---|
| `SettingsView` | Creating Archives (default format, level), Storage, Help (App Guide, Format Guide), About (the app's version, and the pages below). |
| `WelcomeView` | The welcome guide, copied in format from Filz!'s first-run setup (`InitialSetupView` in the Filz! project): a sheet that can't be swiped away, the step ("1/5") as its title, one page at a time swapped with a blur, each a 104 pt accent symbol that bounces once on appear above a left-aligned large title and message, and a glass capsule button (Continue, then Get Started). Five pages: welcome, where your files are, open and make archives, making RAR too, enjoy. On the first launch (`AppSettings.hasSeenWelcome`, shown by the app) and from Developer › Show Welcome Guide. |
| `BackendsView` | Each engine's role and version, and who opens and creates each format right now. |
| `DeveloperSection`, `FontLabView` | Developer mode (seven taps on the App version): the console sheet, its picture-in-picture window, native output capture, the Font Lab, the welcome guide again, Add Sample Files, Make Test Archive (a 7z of made-up data, 100 MB to 2 GB, made as a background job: big enough to watch the progress ring and the Live Activity with), and exporting, sharing and clearing the log. In developer mode Creating Archives also gets Open RAR with rars (`rarsOpensRar`). |
| `StorageView` | Settings › Storage: the app folder's bytes by kind (`StorageReport` in ZeigStore) and the device's free space (not in the Simulator, where the volume is the Mac's disk; free never exceeds the total), archives already extracted next to themselves, temporary files (Clear), and the largest files, with swipe to delete and Select to delete several (asks first, with how much it frees). Select turns into ✓ and back (one toolbar item id), like a file list's ⋯. |
| `AboutAppView`, `PrivacyPolicyView`, `OpenSourceView` | About (Filz!'s layout; the logo is the Splash artwork, `Splash` in the app's asset catalog; three taps on it switch the home screen icon to App/AppSplash.icon and back, `AppIconChanger`), privacy (no data collected, no network), and every bundled component with its license. |
| `AppInfo` | Name, version, copyright, and `sourceURL` (set it when the repository is public). |

When a native library is updated, update its version in `OpenSourceView`.
