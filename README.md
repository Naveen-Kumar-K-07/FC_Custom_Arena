# FC Custom Arena

An original offline-first 3D arcade football game for Android and desktop, built with Godot 4.8 and GDScript. This single project contains all ten development phases. Version 1.0.0 is a release candidate prepared for local testing.

## Features

- Collect 40 fictional players rated 120–130 OVR across four card categories.
- Build a squad using 4-3-3, 4-2-3-1, 4-4-2 or 3-5-2, with positions and chemistry.
- Customize an original club badge and kits.
- Explore a 3D arena and play 11-v-11 timed matches or unlimited practice.
- Control players with a joystick and circular, context-sensitive attack/defence actions. Movement uses articulated animation, acceleration and stamina.
- Play with a friend over a shared Wi-Fi network or phone hotspot using ENet and a local IPv4 address.
- Choose Eco or Standard graphics, 30 or 60 FPS target and optional FPS display.
- Keep collections, club settings and squads saved locally. Internet access is not required for offline matches or local networking.

The visuals are original stylized procedural models. The laws of football, animations and AI are simplified. The LAN mode has passed automated host/client tests on loopback and still requires acceptance testing on two physical Android phones.

## Run the source project

1. Install **Godot 4.8 stable** (standard edition).
2. Clone this repository or extract the source archive.
3. In Godot Project Manager, select **Import** and open `project.godot` at the repository root.
4. Wait for the initial asset import, then press **F5**.
5. Choose **Play Match**, **Practice Match**, or **Local Multiplayer** in the main menu.

The 40-player catalogue is located at `data/players.json`. Game saves use the local Godot user-data directory, separate from the repository.

## GitHub repository

See [GitHub push instructions](GITHUB_PUSH.md) to publish this source. The included GitHub Actions workflow runs the same full regression command on push and pull requests. The workflow itself has not been run on GitHub yet.

## Android installation and build

The APK compiled previously is a separate artifact. If publishing on GitHub, attach the APK to a release. Keep generated APKs and private signing keys out of Git history. For rebuilding the Android app, follow [Android build instructions](ANDROID_BUILD.md). The included Android export preset enables the local-network permission and uses the Compatibility renderer.

For the first phone test, use Eco, 60 FPS target, FPS display enabled and broadcast camera. Try 30 FPS if the device struggles. These are rendering targets rather than measured Android performance.

## Tests

Linux or WSL with Godot 4.8, Python 3, Bash and GNU coreutils:

```bash
GODOT=godot bash tests/run_all_tests.sh
```

Each suite uses isolated temporary game saves. Phase 9 starts two distinct Godot processes connected by ENet on localhost (UDP 24567 by default, configurable using `FCA_LAN_PORT`). Individual scripts can also be run under `tests/`.

See [the verification report](TEST_REPORT.txt) for the original archive tests, combined-project regression tests and APK asset smoke checks. Physical Android installation, gameplay appearance, device performance, thermals and two-phone LAN gameplay still need manual testing.

## Project layout

| Path | Purpose |
| --- | --- |
| `project.godot` | Main Godot project configuration |
| `scenes/` | Menu, collection, squad, customizer, stadium and match scenes |
| `scripts/` | GDScript gameplay, UI, storage and networking |
| `assets/` | Original procedural art, launcher icons, fonts and notices |
| `data/players.json` | Editable player database |
| `tests/` | Phase suites, combined runner and packaged-asset smoke test |
| `tools/` | Android APK build and verification helpers |
| `export_presets.cfg` | Android export preset |
| `docs/PHASE_GUIDE.md` | Detailed development guide for all phases |
| `licenses/` | Godot and third-party license notices |

## Development phases

| Phase | Scope |
| --- | --- |
| 1 | Project structure, main menu and player database |
| 2 | Player collection and cards |
| 3 | Squad builder, formations and chemistry |
| 4 | Club badges and kits |
| 5 | Stadium preview |
| 6 | Training match and football movement/physics |
| 7 | Timed matches, rules and restarts |
| 8 | Touch controls, animations and keeper balancing |
| 9 | Local Wi-Fi multiplayer |
| 10 | Android export, device settings and performance options |

All game assets and code are included in the source project. Font and engine notices are retained. A project-wide open-source license has not been selected by the author.
