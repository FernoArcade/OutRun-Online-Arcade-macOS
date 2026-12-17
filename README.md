# OutRun Online Arcade for Apple Silicon

Build a native Mac app from your own Xbox 360 copy of OutRun Online Arcade. This experimental fork adds a guided build, a startup fix and graphics defaults tested on an M1 MacBook Air.

**You need the original XBLA base package** for title ID `58410968`, revision `0.0.1.5`. The game, its assets and generated game code are excluded from this repository.

## Build on your Mac

Use an Apple Silicon Mac running macOS 26 or later with [Homebrew](https://brew.sh), Xcode Command Line Tools and Python 3. Run `xcode-select --install` if the command line tools are missing.

1. In Terminal, clone the fork and start the guided build.

   ```sh
   git clone https://github.com/FernoArcade/OutRun-Online-Arcade-macOS.git
   cd OutRun-Online-Arcade-macOS
   bash Build-Mac.command
   ```

2. Choose your unpacked Xbox package in the file picker. Look inside the `58410968/000D0000` folder for a file with a long hexadecimal name. Keep the original package intact.
3. Wait for the build to finish. The script installs missing Homebrew dependencies (LLVM, CMake, Ninja, MoltenVK and the Vulkan loader), fetches pinned source revisions, applies the patches and compiles locally.
4. Open `out/mac-app/OutRun.app` from Finder. Keep it in a writable folder. The app is locally built and has no Apple notarization.

**Keep the built app private.** It contains your game files, and saves and settings live inside it. Back it up before replacing it. To retry an interrupted build, run `bash Build-Mac.command` again. It reuses the extracted files and stops if an app already exists.

## Playing on M1

| Action | Keyboard |
| --- | --- |
| Start | Escape |
| Confirm / Back | Return / Backspace |
| Steer | Left / Right |
| Accelerate | Up |
| Brake | Down or Space |

Tested on a 16 GB M1 MacBook Air running macOS 26.7.3. The game launched, ran races and detected an Xbox Series X controller. The preset uses Plume through MoltenVK, 1440p, 2× MSAA and a 60 FPS target. Frame rates sometimes dipped into the mid-50s. New shader pipelines can cause brief pauses. For persistent slowdowns, try reducing anti-aliasing in the graphics settings.

## Changes in this fork

- Reserve the full guest memory range before mapping individual views so a fixed mapping cannot overwrite an existing Mac heap allocation.
- Isolate SDK patch validation from the parent Git checkout and use macOS-compatible pipes in the update checker.
- Enable the native renderer by default and automate the build from a local game package.

The gameplay test used the individual build steps. The combined launcher still needs a complete trial on a clean Mac. See [macOS technical notes](docs/MACOS.md) for details.

Based on [CaiusCodes’ PC recompilation](https://github.com/CaiusCodes/Outrun-Online-Arcade-XBLA-PC-Recomp) and [naymapl’s Apple Silicon port](https://github.com/CaiusCodes/Outrun-Online-Arcade-XBLA-PC-Recomp/pull/7). Fork maintained by FernoArcade.

## Development & Credits

- [ReXGlue](https://github.com/rexglue/rexglue-sdk) by Tom Clay and contributors – Static recompilation framework (with Xenia-derived code).
- [Plume](https://github.com/zolaware/plume) and [XenosRecomp](https://github.com/hedge-dev/XenosRecomp) – Native rendering and shader translation.
- [SDL3](https://www.libsdl.org/), [libmspack](https://github.com/kyz/libmspack), [Tracy](https://github.com/wolfpld/tracy), AMD FidelityFX FSR/CAS and Microsoft's DirectX Shader Compiler.
- Extract-STFS / Velocity – Xbox 360 package (STFS) layout used by the importer.
- [darkuni/outrun-arcade-recomp](https://github.com/darkuni/outrun-arcade-recomp) (MIT) – Fixes for a startup crash, sound start latency and cut-off sounds.

The project's own game-port code is released under [The Unlicense](LICENSE). Third-party components keep their own licences; see [packaging/licenses](packaging/licenses).

---

*OutRun and SEGA are trademarks or registered trademarks of SEGA Corporation. Xbox and Xbox 360 are trademarks of Microsoft. This is an independent fan project and is not affiliated with or endorsed by the rights holders.*
