# OutRun Online Arcade for Apple Silicon

![Clarissa and a red convertible on the coast](tools/macos/launcher/Coast.png)

**[Download Save Manager Edition v1.3.0-beta.2 for Mac](https://github.com/FernoArcade/OutRun-Online-Arcade-macOS/releases/tag/v1.3.0-beta.2)** · [Installation guide](tools/macos/launcher/Start%20Here.txt) · [Technical notes](docs/MACOS.md)

This unofficial launcher builds OutRun Online Arcade locally from your Xbox 360 copy. The DMG contains the launcher and project source. You supply the game. This standalone launcher works independently of Recomp Launcher.

## Install and play

1. Use an Apple Silicon Mac with macOS 26 or later. Install [Homebrew](https://brew.sh) and Apple's Command Line Tools (`xcode-select --install` in Terminal). The first build needs internet access.
2. Open the release DMG, drag **OutRun Launcher** to Applications, and open it. This beta is ad hoc signed and has no Apple notarization. macOS may block it.
3. Select your original XBLA base package inside `58410968/000D0000` or the extracted folder containing `default.xex` and all accompanying files. Only the unmodified revision **0.0.1.5** is supported. ZIP files and a lone executable won't work.
4. Allow setup to verify the game, install missing Homebrew packages (LLVM, CMake, Ninja, MoltenVK and the Vulkan loader), fetch dependencies and compile. The game opens when ready. On later launches, press **Play** or Return. Escape closes the launcher.

Choose **Original** or **Japanese** and press **Play**. The launcher remembers your choice. It changes Clarissa in the car during races only. Menu portraits and ending scenes retain the original design.

Replacing the 1.1 or 1.2 launcher in Applications reuses your existing build and saves without recompiling. The updated in-game Mac About and update menus apply to new builds. Existing builds may still show older menu text. Keep that build private. Back up `userdata` and `pc-settings.toml` inside `~/.fernoarcade/outrun/1.1.0-beta.1/out/mac-app/OutRun.app/Contents/MacOS/` before deleting anything. Setup writes `build.log` in the beta folder. Remove personal paths from logs before sharing.

<img src="docs/clarissa-launcher.jpg" width="600" alt="Clarissa Edition launcher showing Play and Close">

*The screenshot shows an earlier launcher. The current Play screen adds the passenger selector, Save Manager and the last verified backup time.*

## Save Manager

**Start the game with Play and leave the launcher running.** When you quit the game, the launcher checks your progress against the latest verified snapshot. If nothing changed, it skips the copy and keeps the previous timestamp.

| Control | What happens |
| --- | --- |
| Back Up Now | Creates a dated copy of your saves, profile, achievements and leaderboards. The launcher verifies the files with SHA-256. |
| Restore… | Choose a date and confirm. The launcher checks the snapshot, backs up existing progress and replaces the current save folder. Scores are replaced along with the save. |
| Open Backup Folder | Opens the dated folders in Finder. Copy a complete folder to another drive for protection against disk failure. |

Quit the game before a manual backup or restore. The launcher keeps the **10 most recent verified automatic backups** and moves older verified automatic copies to Trash. Manual and pre-restore backups stay until you remove them. A verified copy means its files matched when checked. It does not guarantee that the game can load the save.

Backups stay on your Mac in `~/.fernoarcade/outrun/Save Backups/`. The launcher does not upload your progress. Game settings and older standalone installations are separate. Keep your earlier backups and save `pc-settings.toml` separately before removing a build.

To test restore and rotation with disposable data on macOS, run this from the repository root.

```sh
swiftc tools/macos/launcher/Saves.swift tests/save-manager/main.swift -o /tmp/outrun-save-test && /tmp/outrun-save-test
```


## M1 test results

One F50 run per preset on a 16 GB M1 MacBook Air running macOS 26, taking every left turn to Giant Statues. Both used a 2560 × 1440 window and a 60 FPS target. Native ran first. Counts cover complete 1,200-frame intervals after excluding the first interval overlapping the menu.

| Preset | Frames | Average FPS | Gaps ≥ 33.3 ms |
| --- | ---: | ---: | ---: |
| Native 2× Standard | 15,600 | 53.03 | 17 |
| 1× MetalFX Spatial | 18,000 | 59.99 | 7 |

We recommend MetalFX on M1. Both scale and filter changed, so this comparison cannot isolate the effect of either setting. Results may vary on other Macs.

Thanks to [naymapl](https://github.com/CaiusCodes/Outrun-Online-Arcade-XBLA-PC-Recomp/commit/d2a9a8ebb363303c54bdbbc33419211a8ffe88d0) for the SDK build fix for paths containing spaces. See the [roadmap](docs/ROADMAP.md) for experimental work.

The default uses 1× render scale with MetalFX Spatial upscaling 1280 × 720 to 2560 × 1440, 4× texture filtering, 4× MSAA and a 60 FPS target. Rendering uses Plume and Vulkan through MoltenVK. Selecting 2× or 3× render scale with MetalFX switches the filter to Standard and displays a warning.

## Build from source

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

To package the launcher from a Git checkout, run `bash tools/macos/launcher/package.sh`. The DMG appears in `out/beta`. Only distribute the launcher DMG. The locally compiled game contains private data.

Based on [CaiusCodes’ PC recompilation](https://github.com/CaiusCodes/Outrun-Online-Arcade-XBLA-PC-Recomp) and [naymapl’s Apple Silicon port](https://github.com/CaiusCodes/Outrun-Online-Arcade-XBLA-PC-Recomp/pull/7). Fork maintained by FernoArcade.

## Development & Credits

- [ReXGlue](https://github.com/rexglue/rexglue-sdk) by Tom Clay and contributors – Static recompilation framework (with Xenia-derived code).
- [Plume](https://github.com/zolaware/plume) and [XenosRecomp](https://github.com/hedge-dev/XenosRecomp) – Native rendering and shader translation.
- [SDL3](https://www.libsdl.org/), [libmspack](https://github.com/kyz/libmspack), [Tracy](https://github.com/wolfpld/tracy), AMD FidelityFX FSR/CAS and Microsoft's DirectX Shader Compiler.
- Extract-STFS / Velocity – Xbox 360 package (STFS) layout used by the importer.
- [darkuni/outrun-arcade-recomp](https://github.com/darkuni/outrun-arcade-recomp) (MIT) – Fixes for a startup crash, sound start latency and cut-off sounds.

### AI-Assisted Development

**FernoArcade** directed this macOS fork, selected features, tested gameplay on Apple Silicon and made the release decisions.

FernoArcade used OpenAI’s ChatGPT and Codex to help troubleshoot Apple Silicon compatibility, integrate MetalFX Spatial, develop the launcher and installer, and analyze frame timing. AI tools also helped write the documentation and generate the Clarissa Edition artwork from visual references selected by FernoArcade.

Thanks to the original developers and open-source contributors whose work made this fork possible.

The project's own game-port code is released under [The Unlicense](LICENSE). Third-party components keep their own licences; see [packaging/licenses](packaging/licenses).

---

*OutRun and SEGA are trademarks or registered trademarks of SEGA Corporation. Xbox and Xbox 360 are trademarks of Microsoft. This is an independent fan project and is not affiliated with or endorsed by the rights holders.*
