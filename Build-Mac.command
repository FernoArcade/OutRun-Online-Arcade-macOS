#!/bin/bash
# Local build only. The resulting app contains the player's private game data.
set -euo pipefail
umask 077
export PATH="/opt/homebrew/bin:$PATH"
G="$(cd "$(dirname "$0")" && pwd)"
D="$G/out/dependencies"
S="$D/rexglue-sdk"
W="$S/.git/outrun-build"
DEST="$G/out/mac-app"
APP="$DEST/OutRun.app"
BIN="$APP/Contents/MacOS"
fail() { echo "$*" >&2; exit 1; }
[[ $(uname -m) == arm64 && $(sw_vers -productVersion | cut -d. -f1) -ge 26 ]] || fail "Requires macOS 26+ on Apple Silicon."
command -v brew >/dev/null || fail "Install Homebrew first."
xcode-select -p >/dev/null || fail "Install Xcode Command Line Tools first."
[[ ! -e "$APP" && ! -L "$APP" ]] || fail "Move the existing $APP to a safe place first. Saves live inside it."
package="${1:-}"
if [[ -n "$package" ]]; then
  package="$(cd "$(dirname "$package")" && pwd)/$(basename "$package")"
fi
cd "$G"
mkdir -p private "$D"
if [[ ! -e private/assets ]]; then
  if [[ -z "$package" ]]; then
    package="$(osascript -e 'POSIX path of (choose file with prompt "Choose your OutRun Online Arcade XBLA base package")')"
  fi
  echo "== Checking game files"
  python3 tools/macos/import_game.py "$package" "$G/private/assets"
elif [[ -n "$package" ]]; then
  fail "Existing private/assets found. Run without an argument to reuse it."
fi
test -s private/assets/default.xex || fail "Check private/assets for default.xex."
checkout_pin() {
  local folder="$1" url="https://github.com/$2.git" pin="$3"
  if [ ! -d "$folder/.git" ]; then git init -q "$folder"; git -C "$folder" remote add origin "$url"; fi
  test "$(git -C "$folder" remote get-url origin)" = "$url"
  if ! git -C "$folder" rev-parse --verify HEAD >/dev/null 2>&1; then
    git -C "$folder" fetch --depth=1 origin "$pin"
    git -C "$folder" checkout --detach "$pin"
  fi
  test "$(git -C "$folder" rev-parse HEAD)" = "$pin"
}
apply_layer() {
  local patch="$G/patches/$2.patch"
  test -s "$patch"
  if ! git -C "$1" apply --reverse --check "$patch" 2>/dev/null; then
    git -C "$1" apply --whitespace=nowarn "$patch"
  fi
}
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 JOBS="${JOBS:-4}"
echo "== Checking build tools"
for dep in llvm cmake ninja molten-vk vulkan-loader; do
  if ! brew list --versions "$dep" >/dev/null 2>&1; then brew install "$dep"; fi
done
export LLVM="$(brew --prefix llvm)"
test -x "$LLVM/bin/clang++"
echo "== Preparing renderer and SDK"
checkout_pin "$S" rexglue/rexglue-sdk 3eb9b511b4140d2769e27be63eae57d41bfa2afa
mkdir -p "$W"
if [ ! -f "$W/sdk-ready" ]; then
  git -C "$S" submodule update --init --jobs 4 -- thirdparty/{cli11,libmspack,FFmpeg,tomlplusplus,simde,xxHash,spdlog,fmt,snappy,utfcpp,imgui,sdl3,tracy,o1heap,inja,volk,vulkan-headers,vulkan-memory-allocator,spirv-headers,spirv-tools,glslang}
  if [ ! -f "$W/base-ready" ]; then
    python3 tools/Apply-SdkPatches.py "$S"
    touch "$W/base-ready"
  fi
  for layer in sdk-linux xma-start-latency sdk-deck-freeze sdk-thread-start sdk-timer-queue-linux sdk-procmap-query sdk-macos; do
    if [ ! -f "$W/$layer.done" ]; then
      apply_layer "$S" "$layer"
      touch "$W/$layer.done"
    fi
  done
  touch "$W/sdk-ready"
fi
checkout_pin "$D/plume" zolaware/plume e0c8871b930dc1a6544bf457f2348c456b9d7e13
checkout_pin "$D/XenosRecomp" hedge-dev/XenosRecomp 990d03b28a27b50277ee5d8d942e1c5f873869d1
for lib in plume XenosRecomp; do
  git -C "$D/$lib" submodule update --init --recursive --jobs 4
done
apply_layer "$D/plume" plume
apply_layer "$D/XenosRecomp" xenosrecomp
apply_layer "$S" sdk-macos-reserve
bash tools/macos/build-sdk.sh
"$S/out/mac-arm64/rexglue" codegen outrun_manifest.toml
bash tools/macos/build-game.sh reconfigure
echo "== Packaging your private app"
mkdir -p "$DEST"
stage="$(mktemp -d "$DEST/assembly.XXXXXX")"
BIN="$stage/OutRun.app/Contents/MacOS"
COPY_ASSETS=1 bash tools/macos/make-app.sh "$stage" "$(cd private/assets && pwd -P)"
plutil -lint "$stage/OutRun.app/Contents/Info.plist"
for f in outrun libMoltenVK.dylib libdxcompiler.dylib assets/default.xex; do test -s "$BIN/$f"; done
for binary in "$BIN/outrun" "$BIN"/*.dylib; do
  lipo "$binary" -verify_arch arm64
done
if ! codesign -v "$BIN/libdxcompiler.dylib" 2>/dev/null; then
  codesign --force --sign - "$BIN/libdxcompiler.dylib"
fi
mv "$stage/OutRun.app" "$APP"
rmdir "$stage"
echo "Open $APP in Finder. Keep this copy private."
