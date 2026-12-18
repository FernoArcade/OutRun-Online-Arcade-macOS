#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
export COPYFILE_DISABLE=1
L=tools/macos/launcher
mkdir -p out
temp="$(mktemp -d "/tmp/ferno-beta.XXXXXX")"
root="$temp/disk"
app="$root/OutRun Launcher.app"
r="$app/Contents/Resources"
mkdir -p "$r" "$app/Contents/MacOS"
swiftc -swift-version 5 -O -target arm64-apple-macos26.0 -module-cache-path "$PWD/out/swift-cache" "$L/main.swift" "$L/Saves.swift" -o "$app/Contents/MacOS/Launcher"
cat > "$app/Contents/Info.plist" <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIconFile</key><string>Clarissa.icns</string>
<key>CFBundleName</key><string>OutRun Launcher</string>
<key>CFBundleExecutable</key><string>Launcher</string>
<key>CFBundleIdentifier</key><string>io.github.fernoarcade.outrun.launcher</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.3.0</string>
<key>CFBundleVersion</key><string>5</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PL
plutil -lint "$app/Contents/Info.plist"
bash "$L/icons.sh" tools/macos/icon.png "$r/Clarissa.icns"
cp "$L/Coast.png" "$r/"
cp "$L/setup.sh" "$L/Start Here.txt" LICENSE "$r/"
cp "$L/Start Here.txt" "$root/"
ln -s /Applications "$root/Applications"
# Include only project sources. Never archive a working game, SDK, generated code, or saves.
git ls-files -- src tests native patches packaging/licenses tools/\*.cpp tools/BuildInfo.cmake tools/Apply-SdkPatches.py tools/extract_stfs.py tools/macos/\*.sh tools/macos/\*.toml Build-Mac.command CMakeLists.txt VERSION LICENSE outrun_manifest.toml generated/rexglue.cmake >"$temp/list"
printf '%s\n' tools/macos/icon.png "$L/icons.sh" "$L/Coast.png" tests/macos_filter_test.cpp tools/macos/import_game.py "$L/main.swift" "$L/Saves.swift" "$L/package.sh" "$L/setup.sh" "$L/Start Here.txt" >>"$temp/list"
LC_ALL=C sort -u "$temp/list" > "$temp/files"
tar --no-mac-metadata --uid 0 --gid 0 --uname root --gname wheel -czf "$r/source.tar.gz" -T "$temp/files"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
image="$temp/OutRun-Launcher-1.3.0-beta.2-arm64.dmg"
hdiutil makehybrid -hfs -hfs-volume-name 'OutRun Save Manager' -o "$temp/base.dmg" "$root"
hdiutil convert "$temp/base.dmg" -format UDZO -o "$image"
hdiutil verify "$image"
mkdir -p out/beta
cp "$image" out/beta/
echo "$image"
