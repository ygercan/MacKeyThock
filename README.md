# MacKeyThock

A lightweight, native macOS menu bar utility that plays studio-recorded mechanical keyboard switch sounds with zero-latency polyphony, live 3-band EQ tone shaping, and spatial stereo panning — built with Liquid Glass and a clean macOS System Settings-style sidebar.

## Features

- **5 Built-in Studio Sound Packs:** Lossless 48 kHz mono FLAC sprites derived from Mechvibes (CC BY 4.0) with instant key-release (up-stroke) playback:
  - **EG Oreo** — Creamy, deep, and warm
  - **Topre Purple Hybrid PBT** — Deep Topre thock with PBT keycaps
  - **EG Crystal Purple** — Balanced tactile with crisp housing
  - **Cherry MX Black PBT** — Heavy linear with dark PBT resonance
  - **Cherry MX Blue PBT** — Classic crisp clicky mechanical switch
- **Custom Mechvibes Sound Packs:** Drop any Mechvibes v2 pack folder (`config.json` + audio file) into `~/Library/Application Support/MacKeyThock/Packs`, then click **Reload Packs**.
- **Low-Latency Audio Engine:** 12-voice polyphonic `AVAudioEngine` with live 3-band `AVAudioUnitEQ` tone presets (**Natural**, **Thocky**, **Crisp**), optional up-stroke playback, and physical horizontal stereo panning.
- **Native Liquid Glass UI & Sidebar Settings:** Compiled with the macOS 26 SDK for native Liquid Glass and concentric continuous corners on macOS 26+, with a clean `.continuous` fallback on macOS 15 Sequoia. Settings use a macOS-native `NavigationSplitView` sidebar (`General`, `Sound & Packs`, `Permissions`, `Updates & Privacy`).
- **Launch at Login:** Optional native `SMAppService.mainApp` integration (off by default; offered in onboarding and Settings).
- **Privacy First:** Listen-only local keystroke timing detection that stays silent in Secure Input (password) fields. Zero keystroke logging, zero telemetry, zero crash reporting, and zero background network activity by default (manual **Check for Updates…** plus an opt-in weekly check toggle, off by default).

## Requirements

- **macOS 15.0 (Sequoia) or later**
- Universal Binary supporting **Apple Silicon (`arm64`)** and **Intel (`x86_64`)**
- **Input Monitoring permission** (required by macOS to detect keydown/keyup events globally)

## Installation

### Option 1: Homebrew (Recommended)

```bash
brew install --cask ygercan/tap/mackeythock
```

To upgrade later:

```bash
brew upgrade --cask mackeythock
```

The personal tap verifies the release SHA-256 checksum and automatically clears `com.apple.quarantine` via `postflight_steps` (since Homebrew 6+ removed `--no-quarantine`), so no Gatekeeper warning appears on launch.

### Option 2: Direct Download (DMG / ZIP)

1. Download the latest `MacKeyThock-v*.dmg` (or `.zip`) from [GitHub Releases](https://github.com/ygercan/MacKeyThock/releases/latest).
2. Drag `MacKeyThock.app` into `/Applications`.
3. **First launch on macOS 15+ (ad-hoc signed build):** Because releases are ad-hoc signed rather than Apple Developer ID notarized, macOS Gatekeeper will block the first launch:
   - Click **Done** on the Gatekeeper dialog (do **not** click Move to Trash), then open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to MacKeyThock.
   - Alternatively, remove the quarantine attribute in Terminal before launching:
     ```bash
     xattr -cr /Applications/MacKeyThock.app
     ```

### Input Monitoring Permission (Both Options)

Grant **Input Monitoring** permission when prompted:
- **System Settings → Privacy & Security → Input Monitoring → enable MacKeyThock**.
- Relaunch MacKeyThock if prompted after granting permission for the first time.

> **Note after updating:** Because builds are ad-hoc signed, macOS may keep an outdated Input Monitoring entry after an update. Toggle **MacKeyThock** off and back on (or remove it with `−` and re-add it) in **Input Monitoring** settings, then relaunch.

## Building from Source

```bash
git clone https://github.com/ygercan/MacKeyThock.git
cd MacKeyThock

# Run pure-Swift domain unit tests
swift test

# Build MacKeyThock.app (native architecture)
./scripts/build.sh

# Build Universal Binary + ZIP + DMG + SHA-256 checksums
UNIVERSAL=1 CREATE_ZIP=1 CREATE_DMG=1 ./scripts/build.sh
```

Release artifacts are written to `build/`.

## Architecture

MacKeyThock is structured into three layers via Swift Package Manager:

- **`MacKeyThockCore`** — Pure Swift domain layer (zero AppKit/SwiftUI/AVFoundation/IOKit dependencies, unit tested in `MacKeyThockCoreTests`): `SwitchProfile`, `BuiltInSoundPackCatalog`, `KeyboardLayoutMapper`, `MechvibesManifest`, `AudioSliceMath`, `SwitchWaveformGenerator`, `AppSettings`, `SemanticVersion`, `GitHubReleaseURLParser`, `UpdateCheckScheduler`.
- **System Adapters (`Sources/MacKeyThock/System`)** — `KeyEventListener`, `InputMonitoringPermissionService`, `SwitchSynthesizer`, `SoundPackLoader`, `SoundEngine`, `LaunchAtLoginService`, `GitHubUpdateChecker`, `SystemLifecycleObserver`.
- **Coordinator & UI (`Sources/MacKeyThock/Coordinator`, `UI`)** — `MacKeyThockCoordinator`, `LiquidGlassStyles`, `MenuBarView`, `SettingsView` (`NavigationSplitView` sidebar), `PermissionOnboardingView`, `AppWindowController`.

## Credits

The built-in mechanical keyboard sound packs are derived from [Mechvibes](https://mechvibes.com) and licensed under **Creative Commons Attribution 4.0 International (CC BY 4.0)** — see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for full details.

## License

MIT License — see [LICENSE](LICENSE).
