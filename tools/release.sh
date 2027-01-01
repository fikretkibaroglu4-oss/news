#!/bin/sh
# Builds the downloads of a release into build/release and prints its tag. Needs Godot and its export templates.
# The version comes from game/project.godot ("Alpha 1.0" becomes the tag alpha-1.0), the text from docs/releases/TAG.md.
set -eu
cd "$(dirname "$0")/.."
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' game/project.godot)
tag=$(echo "$version" | tr 'A-Z ' 'a-z-')
name=Statecraft-$(echo "$version" | tr ' ' '-')
test -s "docs/releases/$tag.md"
rm -rf build
mkdir -p build/linux build/windows build/macos build/release
godot --headless --path game --import >build/log.txt 2>&1
for system in Linux Windows macOS; do godot --headless --path game --export-release "$system" >>build/log.txt 2>&1; done
for file in linux/Statecraft.x86_64 windows/Statecraft.exe macos/Statecraft.zip; do
	# Godot can report success without writing a complete file
	test "$(wc -c <"build/$file")" -gt 50000000 || { echo "build/$file is missing or too small" >&2; exit 1; }
done
tar -czf "build/release/$name-Linux.tar.gz" -C build/linux Statecraft.x86_64
(cd build/windows && zip -q -9 "../release/$name-Windows.zip" Statecraft.exe)
cp build/macos/Statecraft.zip "build/release/$name-macOS.zip"
(cd build/release && sha256sum -- * >SHA256SUMS.txt)
echo "$tag"
