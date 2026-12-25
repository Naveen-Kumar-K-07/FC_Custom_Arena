# FC Custom Arena v1.0.0 — Android release candidate

## Use the delivered APK
The separate signed FC_Custom_Arena.apk is the game. You can install it on
a compatible Android phone without installing Godot. Source is optional.

1. Copy the APK to your phone, then open it with the phone's file manager.
2. Follow Android's prompts to allow installing the APK from that source.
   Don't disable Play Protect or ignore a security warning.
3. Launch FC Custom Arena. Open **Settings / Database**, choose Eco and
   60 FPS target to start. If your device struggles, try 30 FPS.
4. Open Play Match or Practice Match; use PASS to take kickoff.
5. For two-player local matches, install the same APK on both phones and
   connect them to the same Wi-Fi/hotspot. Open Local Multiplayer. Host on
   one phone, enter its local IP on the other, and start the match.
   No internet connection or account is needed.

Package: org.fccustomarena.game
Version: 1.0.0 (code 10)
Minimum API: 24; target API: 36
CPU architectures: arm64-v8a and armeabi-v7a
Renderer: OpenGL ES 3 Compatibility, landscape
Signing: release-mode engine template signed by a local development key for
personal testing. No Play Store listing or published production signature.
The development private key is intentionally not distributed with the APK
or project. Future personally signed builds need a matching signer to update
an installed app, or a reinstall; uninstalling may erase saved game data.

## Rebuild on Windows (only when modifying the source)

1. Install Godot 4.8 stable, and matching export templates through Editor >
   Manage Export Templates.
2. Install OpenJDK 17 and Android SDK as described by the official Godot
   documentation:
   https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html
   For this build the Android SDK used API 36, build-tools 36.1.0,
   platform-tools 37.0.4 and current command-line tools. OpenJDK 21
   was used successfully in this environment. This preset builds without
   Gradle; NDK and CMake not needed for this specific non-Gradle export.
3. In Editor Settings > Export > Android, provide your JDK and SDK paths.
4. Open this source folder's project.godot. Under Project > Export, select
   the included Android preset. INTERNET permission is included because
   Android applies it to local sockets as well as internet sockets.
5. For quick local testing export debug APK. For a smaller/optimized
   release-mode APK use your own signing key (see below).
6. Apply the finalizer to a newly exported APK if using this Godot 4.8
   exporter. It repairs the observed duplicate FileProvider/InitializationProvider
   authority and missing themed icon resource file, then aligns and signs
   using the same key. It refuses unknown binary manifest formats.

PowerShell example from project root (adjust local paths):
    powershell -ExecutionPolicy RemoteSigned -File .\tools\build_android.ps1 -Godot "C:\Godot\Godot_v4.8-stable_win64_console.exe"

For release-mode builds, set:
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = "C:\private\my-game.keystore"
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = "my-game"
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = Read-Host "Signing password"
    powershell -ExecutionPolicy RemoteSigned -File .\tools\build_android.ps1 -Godot "C:\Godot\Godot_v4.8-stable_win64_console.exe" -Release

Finalize the output using your same chosen key, alias and password:
    $env:FCA_APK_KEY_PASSWORD = $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
    python .\tools\finalize_android.py .\build\FC_Custom_Arena.apk --build-tools "C:\Android\Sdk\build-tools\36.1.0" --keystore $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH --alias $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER
    Remove-Item Env:FCA_APK_KEY_PASSWORD
    Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD

For a debug build use your editor's configured debug keystore (typically
%APPDATA%\Godot\keystores\debug.keystore), alias androiddebugkey, and its
configured password. Never commit real private keys or passwords.
An existing file must have a valid signature after finalization; the helper
uses Android's apksigner and zipalign. If the Godot exporter fixes both
issues in a future release, the helper may return without changes.

Linux/WSL:
    GODOT=godot bash tools/build_android.sh
    # or pass --release with the GODOT_ANDROID_KEYSTORE_RELEASE_* environment
    # variables. Use Python finalizer with SDK build-tools path and your key.

The source archive intentionally does not bundle the Android SDK, engine
templates, private keys, .godot cache or APK. The separately delivered APK
contains all required runtime game assets.

## Physical acceptance — not yet executed

| Test | On device 1 | On device 2 |
|---|---|---|
| Install and open game | pending | pending |
| Menu, collection, all squad formations, club saves | pending | pending |
| Offline match in airplane mode | pending | pending |
| Circular buttons + joystick simultaneously | pending | pending |
| Keeper catches, parries, goals, restarts, both halves | pending | pending |
| Eco/Standard 30 and 60 FPS target for 10+ min | pending | pending |
| Android Back and background/return | pending | pending |
| Same hotspot or router; no external internet | pending | pending |
| Host and join by private IPv4 UDP 24567 | pending | pending |
| Both devices' score, timer, movement and results agree | pending | pending |
| Pause, rematch, disconnect and rejoin | pending | pending |

Record phone model, Android version, selected graphics and FPS target, actual
FPS display, any stuttering/thermal changes, and screenshots or logs for
failures. For desktop diagnosis with authorized USB debugging, use adb logcat.
LAN client isolation or a firewall can block communication; try another
trusted router or hotspot. No port forwarding required.

Actual development results are in TEST_REPORT.txt. Linux headless tests are
not Android installation, gameplay, graphics or physical network acceptance.
