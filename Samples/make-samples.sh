#!/bin/bash
# Builds the sample files Zeig! puts in its folder on a fresh install (App/Samples, copied by
# FileLibrary.addSamples), and the same set zipped for App Review (Samples/out).
#
# Samples/files/ is the set as people see it, copied as is: the music, the picture, the poem
# and the Read Me (which credits each file and its license). Change the set there, never in
# App/Samples, which this script replaces.
# Password_zeig.zip is made here from texts/Secret Note.txt, locked with the password "zeig"
# (AES-256, with 7-Zip, as people would receive it).
#
# Needs: 7zz (Homebrew: sevenzip). Run it again after changing anything here, then rebuild.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
output="$here/../App/Samples"
build="${TMPDIR:-/tmp}/zeig-samples-build"
export COPYFILE_DISABLE=1   # no ._ AppleDouble files in the zips

command -v 7zz >/dev/null || { echo "missing: 7zz (brew install sevenzip)" >&2; exit 1; }

rm -rf "$build"
mkdir -p "$build"

echo "• Password_zeig.zip"
(cd "$here/texts" && 7zz a -tzip -mem=AES256 -pzeig "$build/Password_zeig.zip" "Secret Note.txt" >/dev/null)

echo "• App/Samples"
rm -rf "$output"
mkdir -p "$output"
# Every file in files/, but none of Finder's leftovers.
find "$here/files" -maxdepth 1 -type f ! -name '.*' -exec cp {} "$output/" \;
cp "$build/Password_zeig.zip" "$output/"
# Readable by everyone: the app copies these out of its bundle.
chmod 644 "$output"/*
xattr -c "$output"/* 2>/dev/null || true

echo "• Samples/out (for App Review)"
mkdir -p "$here/out"
rm -f "$here/out/Zeig! Samples.zip"
(cd "$output/.." && zip -qrX "$here/out/Zeig! Samples.zip" Samples -x '*/.*')

ls -l "$output"
du -sh "$output"
