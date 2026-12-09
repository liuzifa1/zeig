#!/usr/bin/env python3
"""Brings App/Localizable.xcstrings up to date with the strings in the code.

The app has one String Catalog for everything: the app target, the widget extension and every
ZeigKit module look their text up in the main bundle (SwiftUI's `Text("…")` and
`String(localized:)` default to it), so it all has to be in the catalog the app and the
extension compile. Xcode only syncs a catalog with its own target's code, so this script does
it for all of them from the `.stringsdata` files the compiler writes (`SWIFT_EMIT_LOC_STRINGS`).

    Build the app for the simulator first (AGENTS.md has the command), then:
    scripts/sync-strings.py [DerivedData folder]   # default ~/Library/Caches/Zeig/DerivedData-checkout

New strings arrive untranslated; strings the code no longer has are removed (with their
translations) and listed. Every entry is marked "manual" afterwards, so Xcode's own sync
(which only sees the app target) never marks the modules' strings stale.

After deleting or renaming a Swift file, clean the build first: its old `.stringsdata` stays
in DerivedData and would keep its strings alive.
"""
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATALOG = ROOT / "App" / "Localizable.xcstrings"
DERIVED = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "~/Library/Caches/Zeig/DerivedData-checkout").expanduser()


def strings_data() -> list[str]:
    found = []
    for path in (DERIVED / "Build" / "Intermediates.noindex").rglob("*.stringsdata"):
        text = str(path)
        # Asset symbols aren't UI text; ZeigRars is generated code with no UI.
        if path.name == "GeneratedAssetSymbols.stringsdata" or "/ZeigRars" in text:
            continue
        found.append(text)
    return sorted(found)


def main() -> None:
    files = strings_data()
    if not files:
        sys.exit(f"No .stringsdata under {DERIVED}. Build the app first.")

    catalog = json.loads(CATALOG.read_text())
    # Let xcstringstool judge every entry again: "manual" ones it would leave alone.
    for entry in catalog["strings"].values():
        if entry.get("extractionState") == "manual":
            del entry["extractionState"]
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2))

    subprocess.run(["xcrun", "xcstringstool", "sync", str(CATALOG), "--stringsdata", *files], check=True)

    catalog = json.loads(CATALOG.read_text())
    stale = sorted(key for key, entry in catalog["strings"].items() if entry.get("extractionState") == "stale")
    for key in stale:
        del catalog["strings"][key]
    for entry in catalog["strings"].values():
        entry["extractionState"] = "manual"
    catalog["strings"] = dict(sorted(catalog["strings"].items()))
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(",", " : ")) + "\n")

    languages = ("zh-Hans", "ja", "ko")
    missing = {
        language: [key for key, entry in catalog["strings"].items()
                   if entry.get("shouldTranslate", True) and language not in entry.get("localizations", {})]
        for language in languages
    }
    print(f"{len(catalog['strings'])} strings from {len(files)} files.")
    if stale:
        print(f"Removed {len(stale)} the code no longer has:")
        for key in stale:
            print("  -", key)
    for language, keys in missing.items():
        if keys:
            print(f"{language}: {len(keys)} untranslated")


if __name__ == "__main__":
    main()
