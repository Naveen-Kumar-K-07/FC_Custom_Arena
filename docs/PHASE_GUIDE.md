# FC Custom Arena — detailed Phase 1–10 guide

This document preserves the development guide from the cumulative Phase 10 release. All code paths are relative to the repository root.

Cumulative original Godot 4 / GDScript source project based on the saved Phase 9 release.
Phases 1–10 are included. The 40-player editable catalogue is unchanged.
No proprietary football game assets, third-party game files, online services or
accounts are required. Cards are original procedural geometric portraits.

## Install on an Android phone

The separately delivered signed **FC_Custom_Arena.apk** is the compiled
release-mode test build. You do not need Godot, an SDK, an account, or the
source ZIP to play it. Transfer/download the APK onto the phone, open it
with the Android package installer, permit installation from that trusted
file-opening app if prompted, and launch **FC Custom Arena**. Do not disable
Play Protect. If the phone refuses the install, record the exact error and
Android version. The manifest targets Android API 36, sets minimum API 24,
requires OpenGL ES 3 and includes ARM64 and ARMv7 native binaries.

The APK is locally test-signed, not a Google Play release. Someone rebuilding
with a different signing key cannot install that differently signed APK over
this copy without first uninstalling it, which can erase local game data.
Keep the source and your own signing key safely for future personal releases.
No private signing key is included.

## Phase 10 — mobile release preparation

- Android export preset, version 1.0.0 / code 10, original launcher icon and
  adaptive foreground/background/monochrome artwork, landscape immersive mode,
  GL Compatibility, ETC2/ASTC import support and local network permission.
- A release-template APK is actually built, aligned and signed with a local
  testing certificate. The Android SDK build tools independently inspect its
  manifest, signature and native libraries. A narrowly scoped finalizer in
  `tools/finalize_android.py` corrects the observed Godot 4.8 duplicate provider
  authority and restores a referenced missing themed-icon XML, then re-aligns
  and signs with the same key.
- **Settings / Database** now includes persistent graphics and 30/60 FPS target
  options and an optional actual frame-rate readout. Android defaults to Eco
  with a 60 FPS target; desktop defaults to Standard. 60 Hz match physics and
  network rates are unchanged even at the 30 FPS cap.
- Eco hides expensive stadium decoration/shadows as before and now shares
  simplified mesh resources across players. Animation joints, colliders,
  goalkeeper rules and ball physics remain the same. Pitch texture is cached.
- App backgrounding clears held inputs, pauses an offline match until manual
  resume, and ends an active LAN session instead of running unseen.
- Android Back routes to the main menu, preserves the club editor's unsaved
  changes dialog, and disconnects a LAN match before leaving its lobby.
- **Not verified:** installation/launch on a physical phone, actual Android touch
  layout, sustained FPS, device thermals and two-phone Wi-Fi gameplay.
  The game is a stylized arcade football release candidate, not a finished
  photorealistic football simulator.

See `ANDROID_BUILD.md` for the exact build and physical-device checklist.
The APK is separate from this source ZIP to avoid forcing a large duplicate
download.

## Run on Windows

1. Install the standard Godot 4 editor. This release was tested with Godot 4.8.
2. Extract this entire ZIP into a separate folder (keep the previous ZIP backups).
3. Open Godot Project Manager > Import > select `FC_Custom_Arena/project.godot`.
4. Allow asset import to complete, then press **F5**.
5. Open **PLAYER COLLECTION** to inspect, filter, acquire or release fictional players.
6. Open **SQUAD BUILDER** from Home.
7. Open **CUSTOMIZE CLUB** to edit the club name, badge and three kits.
8. Use **SAVE CLUB** to keep the design on this device.
9. Open **STADIUM PREVIEW** to inspect the original 3D arena.
10. Open **PLAY MATCH** for the new timed 11-v-11 arcade match. Wait briefly
    for kickoff, then use PASS (J) to begin. At halftime choose PLAY SECOND HALF
    (J also works). At full time choose PLAY AGAIN or RETURN HOME.
11. Open **PRACTICE MATCH** for the unlimited training session with the same Phase 8 improvements.
    HOME returns to management. Use the keyboard or touchscreen controls below.
12. Open **LOCAL MULTIPLAYER** for a two-player, local-IP head-to-head match.

The app name and Godot user-data location are unchanged, so previous ownership
and squad saves are used automatically on the same device/profile. The club
save is a new separate file; extracting the source does not erase existing saves.

## Phase 9 — local head-to-head multiplayer

This release implements an ENet local-network prototype. There is no matchmaking
server, internet account, relay, cloud save, port forwarding or online mode.
Both devices must use the same Phase 10 game build and connect to the same Wi-Fi
network or phone hotspot.

### Play with a friend

1. Set up your own club, kits and starting XI on each device before connecting.
2. Device A: open **LOCAL MULTIPLAYER** > **HOST MATCH**.
3. Share the host's Wi-Fi IPv4 address shown in the lobby (for example,
   192.168.1.20; use your real address, not the example).
4. Device B: open the same lobby, enter that address and select **JOIN MATCH**.
   The port is UDP 24567. Do not enter an external public IP.
5. After both club names appear, Device A selects **START MATCH**. A ready
   barrier keeps the match from starting until both stadiums have loaded.
6. Host controls Home; guest controls Away. Both see a mirrored pitch
   orientation appropriate to their own attack direction, medium circular
   attack/defence controls, tactical radar, timers and the same score.
7. The host controls pause/resume, second-half start and rematch. Either
   device can select **LEAVE**, ending the match for both peers.

Both players have their saved starting XI and chosen formation; if the home
and away kit colors clash, a contrasting saved kit or original fallback is
used. The game exchanges only the required roster/club data and does not
alter your collection, squad, or club saves. It uses the existing Phase 8
movement, goalkeeper physics, touch controls and simplified rules.

### Network architecture

- `scripts/lan_protocol.gd`: versioned validated roster, local IPv4 check,
  quantized 462-byte state payload for 22 players (not total network packet size).
- `scripts/lan_session.gd`: ENet server/client, one guest, handshake, shared
  configuration, loaded barrier, validated sequenced inputs, timeouts and cleanup.
- `scripts/lan_lobby.gd`, `scenes/lan_lobby.tscn`: touch-friendly host/join lobby.
- `scripts/lan_match.gd`, `scenes/lan_match.tscn`: host-only authoritative
  60 Hz game simulation; both teams' actions follow the same gameplay rules.
- `scripts/lan_match_hud.gd`: shared scoreboard, connection status, restart
  permissions and interval/results display.
- Guest sends movement/held buttons at up to 30 Hz using unreliable ordered
  ENet messages, and discrete football actions reliably on a separate channel.
  Host sends live state at 20 Hz, with guest-side smoothing and snap resets
  at restarts. Guest does not simulate competing ball collisions.
- The host alone judges goals, time, possession, fouls and restarts; the guest
  cannot send a score, teleport command or player position. Invalid action names,
  non-finite input, old sequence/epoch and excessive message rates are rejected.
  Stale movement becomes neutral. This is a trusted LAN model, not a secure,
  encrypted, ranked competitive system; the host is trusted and the roster
  remains editable. No client-side prediction or live reconnection yet.

### Testing on two physical Android devices (required)

The Android export preset needs **Permissions > Internet** enabled
(`android.permission.INTERNET`), even though no external internet access is
used. Export templates, SDK and JDK are required; see the Android setup below.
Use the same APK on both devices. On routers with client/AP isolation, local
clients may be unable to reach one another. Try a personal hotspot or another
Wi-Fi network. If running a desktop host, allow the Godot game through the
private-network firewall for inbound UDP 24567. Never forward the port to the
public internet.

Physical acceptance checklist (not yet performed):
- Connect both phones to the same Wi-Fi or hotspot with internet unavailable.
- Confirm host, join, squad exchange and the loaded barrier.
- Play both sides continuously, test simultaneous joystick and sprint, passes,
  shots, tackles, keeper saves, fouls and restarts.
- Compare score, possession and time at both ends; test both halves and rematch.
- Check both 60 FPS target and Eco mode during sustained play; observe input
  delay, stutter, battery and thermal behavior, and landscape control fit.
- Disconnect Wi-Fi from either phone and check lobby recovery. Re-host/rejoin.
- Confirm local collection, squad and club data are preserved.

The included two-process headless tests exercise real ENet UDP traffic on
loopback plus authoritative 3D physics; they cannot approve real Android
Wi-Fi, OEM network restrictions, touch fit, frame rate, latency or battery use.

## Phase 8 — mobile controls, movement and keeper balance

Both PLAY MATCH and PRACTICE MATCH now use the refined gameplay system.
The original mobile-football reference provides familiar action conventions;
our circular cluster, colors, original footballer artwork and UI presentation
are distinct rather than a pixel-for-pixel copy.

### Circular match actions

Four medium 90 × 90 logical-pixel **circular** touch targets appear during
regular play on the right side of the 1280 × 720 landscape interface.
The left joystick has a 68-pixel radius. The action cluster stays inside
the viewport and uses actual circular hit-testing; transparent corners
do not activate actions. The compact header utilities are circular too.
The match-mode controls switch automatically with possession:

| Attack | Action | Defence | Action |
| --- | --- | --- | --- |
| PASS | Ground pass to assisted teammate | SWITCH | Select closest eligible outfield teammate |
| THROUGH | Through ball into space | 2ND DEF | Hold to call a supporting defender |
| SHOOT | Assisted goal shot | SLIDE | Sliding challenge |
| SPRINT & SKILL | Hold for sprint; short tap for body feint | SPRINT & TACKLE | Press to tackle, hold to sprint/challenge when close |

Sprint & Skill tap threshold: 230 ms; body feint has a 1.1-second cooldown.
Long hold never triggers the feint on release. Sprint & Tackle can chase
the opposing ball carrier while held with a neutral joystick, or follow
your manual joystick direction. It tries another standing tackle within
range only when the tackle cooldown allows. Attack and defence change
without treating a held attacking action as a defensive one. Touch
cancellation, window focus loss and pauses clear stuck inputs. The set-piece
mode displays only valid actions, as separate round controls. Keyboard I
still provides loft/clear in ordinary play; these are not extra normal-play
touch buttons (they appear when relevant at set pieces).

### Player movement and animation

- Original rounded/tapered body geometry with articulated hips, knees,
  ankles, shoulders and elbows; player height approximately 1.75 m.
  Existing saved kit materials remain integrated.
- Fixed 60 Hz physics with interpolation, 10.2 m/s² movement acceleration,
  14 m/s² braking, and 8 rad/s maximum body turning rate. Final movement
  is capped at 8.3 m/s. Pace, dribbling, stamina and analog magnitude affect
  the target; a sharp turn loses speed instead of instant direction change.
- Walk/run gait phase follows measured velocity, with blended animation,
  alternating stance/swing, two-joint leg positioning, limited knee flex,
  ankle correction, arm swing, torso lean and small pelvis movement.
  Braking blends back to idle. Kick, body feint, slide and keeper catch/parry
  poses are implemented. These are procedural animations, not professional
  motion capture or guaranteed foot locking.
- AI runs toward tactical anchors with approach deceleration; rival shooters
  aim away from the keeper. Second-defender pressure influences the home
  supporting player's chase. The two match modes share these improvements.

### Goalkeeper behaviour

Both sides use the same deterministic, stat-based rules from
`scripts/keeper_rules.gd`. Keepers position relative to goal and ball,
predict incoming direct shots and step out only for a nearby loose slow ball.
They do not chase the ball across the pitch. Reaction delay ranges from
0.17–0.34 seconds, horizontal reach from 0.92–1.48 m, and vertical reach
from 1.68–2.13 m. Physical proximity, reach, direction, ball speed and
recovery determine the result: catch, parry, or miss. Faster/outer shots
can beat even the best keeper; slower central shots can be caught.
Parries deflect the actual free ball sideways/outward and record keeper
last touch for restarts. Catches hold it near chest height and protect
the keeper from tackles; after four active seconds of holding, an automatic
distribution prevents indefinite delay. Keepers cannot use hand-save logic
outside their penalty area. These are modeled arcade limits, **not empirically
calibrated real-life save rates**. Physical device and human playtesting are
still needed to tune difficulty and feel.

### Performance-oriented changes

- Cached geometry and skin/boot resources shared by all 22 footballers;
  inexpensive original radial shadow textures rather than per-limb shadows.
- Shared procedural grass grain texture with mipmaps and existing field stripes.
- Tactical radar updates at 20 Hz, touch overlay redraws only on input/state
  changes, and smooth camera tracking with reset on scene transitions.
- STD/ECO in-match graphics toggle; Eco hides decorative seat batches and
  disables match sunlight shadows. Android defaults to Eco. Neither preset
  is a tested Android FPS guarantee.
- 60 Hz fixed physics interpolation improves continuity between render
  frames. Render FPS is separate; actual performance depends on phone GPU,
  display and thermal behaviour. Phase 10 APK export is now available; no physical-phone benchmark yet.

## Timed offline match and set pieces (Phase 7)

**PLAY MATCH** opens `scenes/full_match.tscn`, a separate match mode
that extends the Phase 6 controller. The existing **PRACTICE MATCH**
remains available. Both use your active formation, saved starting XI,
kit materials, 22 independent player models and the original stadium.

### Match flow

- First half starts with your kickoff. Match clock runs from 00:00 to 45:00.
  The default 90 real seconds of active play per half scale to 45 virtual
  minutes; change `half_real_seconds` on the scene root in Godot to tune
  this (30–300 seconds per half). Restarts, halftime and pause are excluded
  from active play. There is no stoppage time.
- At halftime, the score and statistics are retained; PLAY SECOND HALF
  resets the lineups on swapped sides, reverses home and rival attack
  directions, and gives the rival kickoff. Camera and radar also reverse
  to keep your attacking direction to the right.
- At 90:00 the ball and all player motion stop. The full-time overlay shows
  the score, win/loss/draw and shot/foul/offside totals. PLAY AGAIN resets
  the match or RETURN HOME returns to the management screen.
- A goal awarded through the whole-ball crossing gate starts a kickoff
  for the team that conceded. Match stats are session-only; no new save file.

### Restart system

| Situation | Result | Home controls |
| --- | --- | --- |
| Ball fully crosses the touchline | Throw-in for opposite last-touch team, at crossing location | PASS (J), CHIP (I) |
| Defender last touch over own goal line, outside goal | Corner at nearest corner arc | PASS, CHIP, SHOOT (L) |
| Attacker last touch over goal line outside goal | Defending goalkeeper goal kick | PASS, CHIP |
| Rear slide challenge within tackle range outside penalty area | Direct free kick to fouled team | PASS, CHIP, SHOOT |
| Same challenge in offender's penalty area | Penalty at correct 11 m mark | SHOOT |
| Offside involvement or restart taker touches twice | Indirect free kick | PASS, CHIP |
| Kickoff | Centre spot | PASS, CHIP |

The ball is held at the restart spot and players are frozen. A short
0.45 second readiness delay prevents unintended immediate kicks.
Opponent restarts use AI after 1.25 seconds. Your own restarts wait for
a permitted action. The left analog MOVE pad/keyboard aims the pass or,
on shooting set pieces, adjusts the horizontal aim (displayed in the
HUD); press L/SHOOT to kick. Free kicks and penalties use a closer camera
behind the taker. Near-goal free kicks place a three-player wall at about
9.4 m; penalties position the goalkeeper on their goal line and the
remaining footballers outside the penalty area. Restart ball flight is
simulated by the existing RigidBody3D. The throw-in is launched from hand
height, not animated hand tracking.

The arcade rules evaluate the first fully crossed boundary, last touch
and goal direction (including swapped sides). Offside snapshots are
captured at kick time using ball position, opponent half and second-last
opponent, then an indirect restart is awarded only if a flagged player
receives the ball. Direct throw-ins, corners and goal kicks are exempt.
No direct goal is allowed from a throw-in or indirect restart; direct
own goals from restarts award corners. A second touch by the restart
taker before another player touches produces an indirect restart.

### New code and testing

- `scripts/match_laws.gd`: pure geometry/decision functions (boundaries,
  penalty area, offside, fouls and permitted restart actions).
- `scripts/full_match.gd`: state machine, game clock, half changes,
  restart positioning, offside snapshots, goal/foul/shot statistics,
  set-piece controls, AI restarts, camera and results.
- `scripts/full_match_hud.gd`: timer, restart action hints, aim feedback,
  halftime/full-time panel and rematch.
- `scenes/full_match.tscn`: new full-match scene.
- `tests/phase7_test.gd`: pure-rule and integrated match tests.
- Phase 6 tests now use PRACTICE MATCH; its controller gained reusable
  direction/HUD/launch hooks and no save changes.

This is still an arcade implementation, not a complete implementation of
association-football laws. See limitations below.

## Playable football training match (Phase 6)

**PRACTICE MATCH** instantiates an independent 3D match scene using the original
stadium from Phase 5. This is the first playable match prototype, not a finished
football simulation.

- 11 home and 11 rival footballers with distinct original articulated
  stylized models, all driven by independent CharacterBody3D controllers.
- Uses the active formation, saved owned starting XI, home kit and goalkeeper
  kit. Missing squad slots are filled with temporary fictional training
  guests; they are never added to the collection or squad save. The rival
  uses a fictional 4-3-3 and a contrasting kit.
- Camera-relative analog movement and sprint/stamina; pace and dribbling
  affect run speed. Passing, shooting and defending attributes affect ball
  kick speed and tackle reach.
- Assisted foot-level possession; physical free-ball travel, ground passes,
  directional teammate assistance, through passes, lofted passes, shots
  and clearances. Nearby players receive loose balls.
- Basic AI for teammate shape movement, opponent pursuit, passing and shots.
  Phase 8 adds bounded goalkeeper positioning, reaction, catch and parry logic.
- Tackle/slide possession recovery, player switching, selected player marker,
  name display, stamina bar, score and elapsed practice timer.
- Smooth tracking broadcast camera, a wide-view toggle and a tactical radar.
- Original landscape HUD uses a left analog pad and four medium circular
  action buttons, with attack and defence modes. Distinct art and layout;
  no commercial-game UI, player art, characters, logos or files copied.
- Goal detection uses the existing whole-ball predicate. Goals grant the
  other side a kickoff. Out-of-play gives a simplified midfield restart.
  Pause, reset and return to Home are supported.

### Controls

| Keyboard | Touch action | Result |
| --- | --- | --- |
| WASD or arrow keys | MOVE pad | Move in screen-relative direction |
| Shift (hold) | SPRINT & SKILL / SPRINT & TACKLE (hold) | Run faster, drain stamina |
| Q | Short tap SPRINT & SKILL | Body feint in possession |
| J | PASS / SPRINT & TACKLE (press) | Assisted ground pass or standing tackle |
| K | THROUGH / SLIDE | Through pass or slide challenge |
| L (hold on defence) | SHOOT / 2ND DEF | Shot or second defender pressure |
| I | CHIP (set pieces only) | Lofted pass or clear nearby loose ball in normal play with keyboard |
| Tab | SWITCH | Select nearby home footballer |
| P | PAUSE / RESUME | Pause or resume practice |
| R | RESET | Reset score, clock and kickoff |
| — | VIEW | Toggle broadcast / wide camera |
| — | STD / ECO | Toggle display quality |
| — | HOME | Return to menu |

On Android, the input router handles simultaneous movement and action
pointers independently; releasing the sprint pointer does not release the
movement pointer. Desktop can also use mouse-emulated touch. The game is
landscape 1280 × 720 logical units, scaled to the display using Godot stretch
settings. Actual device touch feel and display fit remain unverified.

For best control, aim the movement stick toward the intended teammate and
press PASS or THROUGH. Control transfers to the assisted intended receiver;
move them to intercept the pass. SHOOT aims toward the goal with slight
directional assistance. Defending controls appear when the ball is not in
home possession. Close in before attempting a tackle. SWITCH cycles to a
nearby teammate based on distance to the ball.

### Gameplay files

- `scenes/training_match.tscn`, `scripts/training_match.gd`: scene lifecycle,
  roster construction, input bindings, practice state, possession, AI,
  pass/shot decisions, scoring and camera.
- `scripts/gameplay_rules.gd`: isolated gameplay constants, attribute
  conversions, original training rosters and directional pass selection.
- `scripts/match_player.gd`: articulated procedural meshes, original kit
  materials, movement, stamina, collision and animations.
- `scripts/match_hud.gd`, `scripts/match_touch.gd`,
  `scripts/match_radar.gd`: display state, overlay actions, multitouch and radar.
- `tests/phase6_test.gd`, `tests/run_phase6_tests.sh`: headless integration suite
  using a separate temporary save directory.

The training scene never writes to collection, squad or club saves. Scores
and practice settings are session-only. No network, accounts or downloads
are needed to play after installation. The APK is delivered separately from the source archive.

## 3D stadium preview

The game now contains an original reusable Godot Node3D environment. Open
**STADIUM PREVIEW** from Home. Use the top-bar menus to change camera,
lighting or graphics quality. HOME returns to the existing management menu.
This is an environment preview, not a playable 11-v-11 match.

### Environment

- Metric 105 × 68 m football field with 14 alternating turf stripes,
  touchlines, goal lines, halfway line, 9.15 m center circle, penalty and
  goal areas, penalty spots, arcs, corner arcs and flags.
- Two goals with 7.32 m opening width and 2.44 m bar underside height.
  Original low-poly frame geometry, net-line meshes, three frame colliders,
  and simple rear/side/top net collision surfaces per goal.
- Four modular stepped spectator stands, four seat multimesh batches with
  2,208 decorative seats, separate roof structures, concourses and original
  floodlight towers. The saved club colors and name/abbreviation appear in
  stadium trim and banners. No real stadium was copied.
- Procedural sky, directional sunlight, four emissive lamp arrays and up to
  four real spotlights in dusk mode.
- Original panelled football mesh (20 hexagonal and 12 pentagonal panels),
  0.11 m spherical collision radius and 0.43 kg RigidBody3D mass.
  The preview remains frozen at the kickoff position. Phase 5 tests
  actually unfreeze, drop, impulse and reset the ball in headless physics.
- 22 invisible reusable starter spawn markers, generated from the selected
  home formation and a default opponent formation. Both sets are within
  their respective halves; the preview does not instantiate footballers.
  PRACTICE MATCH uses the Phase 6 controller; PLAY MATCH uses its Phase 7 extension.

### Preview controls

| Control | Choices |
| --- | --- |
| Camera | Broadcast, Aerial (orthographic), Goal view, Ball view |
| Light | Day, Dusk |
| Graphics | Eco, Standard |

Standard uses the four seated batches, directional shadows and all four
dusk spotlights. Eco hides decorative seat batches, turns off the sun's
shadows and limits dusk to two spotlights. The mobile feature tag defaults
to Eco; desktop defaults to Standard. Both use the existing Godot
Compatibility renderer. These are intended reductions in visual workload,
not measured Android frame-rate guarantees.

The 3D environment is constructed from native primitive meshes,
batched line/triangle meshes and multimesh instances; it has no internet
or externally fetched assets. The management saves are unchanged. Preview
camera/lighting/quality settings are session-only.

### Reusable stadium API

`scenes/arena_stadium.tscn` is a standalone environment resource separate
from the preview UI. Instantiate at world origin; +Y is up, X is across
the pitch and Z is along its length. Home starts in +Z and attacks -Z;
Away starts in -Z and attacks +Z.

```gdscript
const Arena = preload("res://scenes/arena_stadium.tscn")
const Rules = preload("res://scripts/stadium_rules.gd")
var stadium := Arena.instantiate()
add_child(stadium)
# After _ready:
stadium.build_spawn_markers(SquadStore.active_formation, "4-3-3")
var home_positions := Rules.formation_positions(SquadStore.active_formation, true)
stadium.ball.reset_ball()
stadium.ball.enable_physics()
# The standalone preview has no shot/pass controller; PLAY MATCH does.
var crossed: bool = Rules.ball_crossed_goal_line(stadium.ball.global_position, 1)
```

Static environmental collisions use bit layer 1; ball layer 2; goal
candidate areas layer 4, monitoring ball layer 2. The Area3D candidate
zones detect possible entries; the whole-ball predicate additionally
checks that the ball is completely beyond the line, between the inside
faces of the posts and below the bar. The Phase 6 training match uses the whole-ball predicate to award/reset
practice scores and restarts. The separate stadium preview still does not
award scores, run a timer or move players.

## Club customization

- **IDENTITY**: enter a club name (1–32 printable characters) and abbreviation
  (2–5 ASCII letters/digits, normalized to uppercase).
- **BADGE**: choose one of four original crest shapes (Shield, Round, Diamond,
  Hexagon), one of five original symbols (Peak, Bolt, Orbit, Crown, Monogram)
  and custom base, field and trim RGB colors.
- **HOME KIT**, **AWAY KIT**, **GK KIT**: each kit stores its own seven selectable
  shirt patterns (Solid, Center stripe, Hoops, Sash, Split, Chevron, Pinstripes)
  and five independent colors (shirt, pattern accent, trim, shorts and socks).
- Tap a color swatch to use Godot's RGB picker, or type an exact 6-digit
  `#RRGGBB` value in the adjacent field. Invalid values block Save, show an
  error, and remain visible when you revisit that editor tab. Use a color picker
  or a valid hex code to fix the error.
- The right side previews the crest and all three original **2D front-view
  shirt, shorts and socks** designs together. Tap a preview heading to switch
  to its editor. Preview apparel uses an illustrative number 10; per-player
  jersey numbers and 3D footballer meshes are not implemented yet.
- A simple RGB distance check warns if two kits' base shirt colors are similar.
  This is a nonblocking design aid, not a guarantee of color-blind accessibility,
  contrast during matches or FIFA kit-compliance.
- Changes are a draft until **SAVE CLUB** is pressed. **RESET DEFAULTS** asks
  for confirmation and resets the draft only. Leaving an unsaved draft asks
  whether to discard. Existing club saves are not silently replaced.
- The saved badge and name appear at Home and the abbreviation appears on
  the squad builder. All data is local. The player collection and saved
  formations are stored independently and are not changed by club edits.

The designs are custom native Godot drawings, not images or replicas of real
clubs' badges or proprietary kits. A procedural image sampler creates each
shirt pattern. The same texture is available to 3D footballer meshes
through the material API below. No 3D match or player model is included yet.

## Squad builder controls

- Select one of four formations: **4-3-3**, **4-2-3-1**, **4-4-2**, **3-5-2**.
  Each contains 11 starting slots and seven substitute slots.
- Tap a pitch or bench slot, then choose a player in the right-hand owned-player
  list. Tap an already assigned player to swap them with the selected slot;
  if the selected slot is empty, the player moves. Each player can occupy only
  one slot within the active formation.
- Search by name, player ID or position. Select All owned, Fit only or Unused
  to filter the list. Players are sorted by fit then OVR.
- REMOVE clears the selected lineup slot but leaves the player owned.
- AUTO PICK asks for confirmation before replacing the active lineup. It picks
  high-OVR natural-position players first, related positions second, then other
  outfield options if needed. It will not automatically assign a goalkeeper
  outfield or an outfield player in goal; the goalkeeper slot may remain vacant.
  It then fills up to seven substitutes from unused owned players. This is a
  deterministic greedy heuristic, not a globally optimized solver.
- A formation's first visit creates an auto-picked lineup. Subsequent visits
  restore its independent saved lineup. Modifying one does not alter another.
- Add more players in Player Collection to build a larger bench. The default
  starter pool owns only eleven players, so its seven substitute slots are empty.
- The selected slot is highlighted. Player chips show slot, OVR and chemistry
  points; green means natural position, amber means related, red means out of
  position. The side panel also states the position fit in text.

The pitch here is an original 2D tactical screen, not a playable 3D match.

## Team OVR and custom chemistry

**Team OVR**: arithmetic mean of assigned starting-player OVR values, rounded to
the nearest integer. Substitutes do not count. Empty positions do not reduce the
average, but the starter counter reveals incomplete lineups. An empty team shows
a dash (the underlying OVR value is 0).

**Position fit**: exact/natural role = 2 points; related role = 1; mismatch = 0.
The relationship map is directional (e.g. LW can fit LM, CM can fit CDM).
GK is only natural at GK. Manual out-of-position assignment is allowed and marked.

**Custom chemistry**: each occupied starting slot receives its fit points, plus
one point each if at least one *other assigned starter* shares its club, nation
or league. Those link bonuses only apply if the receiving player has a natural
or related position. Unfilled and out-of-position slots earn zero chemistry.
Other starters can establish common-identity links regardless of their own fit.
Each slot therefore earns 0–5; the eleven starters produce a total of 0–55.
The screen also reports rounded percentage = 100 × total / 55.
The bench is excluded. Chemistry is a squad-building metric for now; it does not
yet modify gameplay attributes. This is an original simplified rule, not EA's
rating or chemistry system.

Example: starting players with OVR 120, 130 and 127 produce OVR 126.
A natural-position player sharing club, nation and league with other starters
earns 2 + 1 + 1 + 1 = 5 points. A related-position player with the same links
earns 4. An out-of-position player earns 0.

## Previous phase features

- Original Legendary (gold), Icon (silver), Hero (violet) and Modern (teal)
  card families with stylized portraits, 40 fictional players and 120–130 OVR.
- Search by name, club, nation, league or ID. Combined category, position and
  ownership filters, four sort orders and seven player attributes.
- 11 initial owned players, free acquisition/release for development, local
  ownership persistence. No currency or economy.
- Home navigation and database reload settings.
- Landscape 1280×720 logical layout, large controls and scrollable lists.

## Project files

```
FC_Custom_Arena/
  project.godot
  README.md
  TEST_REPORT.txt
  assets/
    icon.svg, pitch.svg, fonts/
  data/
    players.json              # Original unchanged editable catalogue
  scenes/
    main_menu.tscn
    player_collection.tscn
    squad_builder.tscn
    club_customizer.tscn
    arena_stadium.tscn        # reusable 3D environment
    stadium_preview.tscn      # camera + preview HUD
    training_match.tscn       # unlimited practice
    full_match.tscn           # timed match and set pieces
  scripts/
    main_menu.gd
    player_db.gd
    collection_store.gd
    collection_query.gd
    collection_screen.gd
    player_card.gd
    arena_ui.gd
    squad_rules.gd            # tactical geometry, fit, OVR, chemistry, auto-pick
    squad_store.gd            # per-formation save, assignment & swaps
    squad_pitch.gd            # original tactical field rendering
    squad_screen.gd           # pitch, substitutes, owned player picker
    club_rules.gd             # club schema, pattern generation, 3D material resources
    club_store.gd             # independent club save and future integration API
    club_badge_art.gd         # original native crest art
    club_kit_art.gd           # original shirt, shorts and socks preview
    club_screen.gd            # draft editor, native controls and live previews
    stadium_rules.gd          # metric field, markings, goal gate, formation geometry
    arena_stadium.gd          # modular arena, lighting, collisions and spawn markers
    stadium_ball.gd           # original ball panels and reusable rigid-body physics
    stadium_camera.gd         # four view presets
    stadium_preview.gd        # 3D preview UI and controls
    gameplay_rules.gd         # player stats, rosters, passing assistance
    match_player.gd           # player movement and procedural mesh
    training_match.gd         # practice scene controller
    match_hud.gd, match_touch.gd, match_radar.gd
    keeper_rules.gd           # pure keeper prediction, range and parry rules
    match_laws.gd             # restart and foul/offside predicates
    full_match.gd             # timed match and restart state machine
    full_match_hud.gd         # set piece, period and full time display
  tests/
    test_database.py
    phase2_test.gd, phase2_test.tscn, run_phase2_tests.sh
    phase3_test.gd, phase3_test.tscn, run_phase3_tests.sh
    phase4_test.gd, phase4_test.tscn, run_phase4_tests.sh
    phase5_test.gd, phase5_test.tscn, run_phase5_tests.sh
    phase6_test.gd, phase6_test.tscn, run_phase6_tests.sh
    phase7_test.gd, phase7_test.tscn, run_phase7_tests.sh
    phase8_test.gd, phase8_test.tscn, run_phase8_tests.sh
```

## Local data and save recovery

Open **Project > Open User Data Folder** in Godot to locate the desktop user
data files. Android data is app-private; a mobile import UI is not implemented.

- `res://data/players.json`: bundled catalogue (editable while developing).
- `user://players.json`: optional editable catalogue override; reload via
  Settings. A malformed reload preserves the last valid catalogue in memory.
  Remove or repair an invalid override if necessary and restart.
- `user://collection.json`: owned IDs, schema version 1.
- `user://squads.json`: active formation and one lineup array per visited
  formation. Each array has exactly 18 strings (indices 0–10 = the XI in
  the order defined by squad_rules.gd; indices 11–17 = substitutes).
  An empty string represents an empty slot.
- `user://club.json`: schema version 1 and a profile with club name,
  abbreviation, badge configuration and home/away/goalkeeper kit configurations.
  Colors are normalized to uppercase RGB hex strings. A corrupt or unsupported
  club save locks editing; back up the file and repair or remove it, then restart.
  Missing club save creates the fictional default club. No personal club data
  is bundled in the source archive.

The catalogue must retain schema_version 1, stable unique IDs and valid
positions/categories, integer OVR 120–130 and integer attributes 0–150.
Name, nation, club and league must be nonempty strings.

All three save services write to a temporary file then rename after a successful
write. Corrupt or invalid files lock edits instead of silently overwriting the
data. Close the game, back up a damaged save, repair it or delete it to start
fresh. Do not change IDs casually when editing the catalogue: they identify
owned players and squad slots. Releasing a player removes their assignments
from all formations. A temporarily absent but still owned catalogue ID is
retained in squads.json and hidden from the visible XI until it is available
again (unless the slot is replaced). The active lineup, ownership and club identity are
independently stored; no credentials or network are required.

## Integration API for future phases

```gdscript
var owned_players: Array = CollectionStore.get_owned_players()
var formation: String = SquadStore.active_formation
var slots: Array[String] = SquadStore.get_lineup() # sanitized IDs: 11 XI + 7 bench
var stats: Dictionary = SquadStore.get_metrics()
var player: Dictionary = PlayerDB.get_player(slots[0])
var success: bool = SquadStore.assign(11, "FCA040") # if available and owned
# SquadStore.changed emitted when lineups change or load.
var club := ClubStore.get_profile() # Deep copy of saved name, badge, all designs
var away_style := ClubStore.get_match_style("away") # typed Color fields, pattern, badge
var kit_materials := ClubStore.get_match_materials("home") # StandardMaterial3D resources
# keys: shirt (procedural albedo texture), accent, trim, shorts, socks
# ClubStore.changed emitted after load/save.
```

The Phase 6 training match consumes sanitized formation and slots, using
temporary training guests for empty slots. The material API generates
resources used by the 3D player models. The club customization preview
remains separate from the match scene.

## Android export and installation

The included `export_presets.cfg` already defines the Android package. A
signed release-mode APK was created for this release candidate. Rebuild only
if you modify the game. See `ANDROID_BUILD.md` for the Windows/Linux command
line, SDK/templates, signing and finalizer instructions. Physical acceptance
is still required on your actual Android device.

## Automated tests

Linux / WSL with Godot installed (isolated temporary user-data directories):
```sh
GODOT=godot bash tests/run_phase2_tests.sh
GODOT=godot bash tests/run_phase3_tests.sh
GODOT=godot bash tests/run_phase4_tests.sh
GODOT=godot bash tests/run_phase5_tests.sh
GODOT=godot bash tests/run_phase6_tests.sh
GODOT=godot bash tests/run_phase7_tests.sh
GODOT=godot bash tests/run_phase8_tests.sh
GODOT=godot bash tests/run_phase9_tests.sh
GODOT=godot bash tests/run_phase10_tests.sh
python3 tests/test_database.py
```

Phase 2–4 Godot runners launch a second process for restart-persistence checks.
Phase 5 runs headless geometry, UI and actual physics checks. Phase 6 tests
real scene loading, input, possession, physics kicks, AI, scoring, HUD, and
unchanged saves. Phase 7 adds rules and integration tests for the timed match,
set pieces, physical launches, halftime, results and save preservation.
Phase 8 exercises circular geometry and touch routing, movement limits,
actual gait joints, goalkeeper reaction/positioning/catch/parry/miss and
physical shot outcomes. The Phase 6 assertions now expect four circle
actions and their new action names. Phase 5 still checks match navigation,
Phase 6 uses PRACTICE MATCH. Phase 9 launches independent host and guest
Godot processes with separate temporary saves and actual ENet localhost
traffic. Test-only fixture barriers position players on the host for
repeatable game events; no network match state is exchanged through those files.
Phase 10 adds a separate device_settings.cfg; existing club, squad, collection and player database schemas remain unchanged.
Packaged app smoke checks operate on the assets extracted from the final APK using the Linux Godot runtime, not an Android runtime.
Do not manually run the test scenes against your ordinary game save. The tests
guard against a non-isolated user-data directory. See TEST_REPORT.txt for
the actual results.

## Status and limitations

See TEST_REPORT.txt for the Phase 10, APK and regression results. Headless Godot
runtime/physics tests verify gameplay state and resource construction, not
actual rendered appearance, graphical artifacts or frame rate. The players
and stadium are original stylized procedural geometry, not photorealistic
assets or motion-captured animation. There has been no physical Android
touch or performance test or physical two-device LAN test. The APK was built and its contents/signature inspected, not installed on Android.

PLAY MATCH uses simplified arcade football rules: rear slides are the
only fouls judged, offside is judged at reception (not interference or
deflections), restarting teams are repositioned by a simple geometric
layout, AI and goalkeeping are simplified, and foul/shot/offside/keeper
stop statistics reflect these modeled events. Back-pass handball rules are
not simulated, and there is no hand-specific physics collision. Rules for misconduct/cards, substitutions,
advantage, injury/stoppage time, penalty shootouts, complex free-kick
infractions, referee animations and all other details of real laws are
not implemented. Free-kick/throw-in animations are not realistic yet.
Practice remains unlimited training with refined Phase 8 gameplay. Scores
and stats are not persisted. Phase 9 adds the LAN prototype; Phase 10 delivers an actual release-mode test APK. Physical-device acceptance and profiling are outstanding. The target is smooth, responsive gameplay, but
no actual phone frame-rate, graphical appearance or human gameplay feel has
been verified.
