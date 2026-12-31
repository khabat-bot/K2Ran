# K2Ran

K2Ran is a 2D co-op room-clearing sidescroller for 1–8 players. Rooms are procedurally generated, clearing a room opens the gate to the next one, and dying is permanent: one shared save covers single player and co-op, and a lost run wipes everything.

**Current state (first slice):** a playable single-player slice for iPhone and Android. For now GitHub Actions builds the **iOS IPA** automatically (the test device is an iPhone); the Android APK workflow is kept manual-only (`workflow_dispatch`). Co-op, the full weapon/accessory catalog, PC and browser builds come next (see the roadmap at the bottom of the chat).

> **Art direction:** flat three-colour pixel print — ink, bone, vermilion, with ochre/teal as small accents. Hard 3 px outlines, no gradients, no glows, no glass cards. Silkscreen pixel font everywhere. Placeholder art, but deliberately styled rather than default Material/neon.

---

## What is in this slice

- **Multi-screen levels, not single-screen rooms** — each level is 4.4 view-widths wide (about 4–5 screens). It has a continuous base floor (no bottomless pits), terraced plateaus with 85 px steps, one-way platform routes, jumpable pillar pairs, arenas and a flat exit clearing with the gate at the far right. Layout and spawns are deterministic from `(run seed, room index)`.
- **Reachability by construction** — the movement envelope is fixed first (run 440, variable jump ~188 px, double jump ~328 px total, dash), then the generator keeps every step, gap and platform inside it: step height 85 px, platform rise up to 96 px with 118 px gaps, pillars ≤ 170 px with an entry step. A traversal test in Blood CI drives a run-and-jump bot across a generated level and asserts it makes progress.
- **Scrolling camera** — the core tracks the camera with smoothing, gated directional look-ahead and level clamping. The painter, tap-to-shoot aiming and HUD progress line all read that same camera.
- **Clear to advance** — the gate stays locked until every enemy is dead, then opens (the last few enemies hunt across the level so there is no long search). Walking into it unlocks the next room and checkpoints the shared save.
- **Thousands of enemies** — rooms scale from 60 enemies at room 1 up to 2,400 alive at once, spread across the whole level, simulated in Blood with dense arrays and a spatial hash (no allocation per frame). Enemies patrol their home lane/platform and only aggro within 720 px (1,150 px leash), so the level reads instead of zerg-rushing.
- **Fast, forgiving movement** — acceleration-based run speed, variable-height jump, double jump, coyote time, jump buffering, softer gravity near the jump apex while holding jump, **jump corner correction** (nudges you around a ceiling corner instead of bonking), **dash ledge correction** (pops you onto a ledge clipped during a dash) and a dash with 0.55 s cooldown and brief invulnerability.
- **Game feel / juice** — hits and kills freeze the simulation for 35–65 ms (hitstop), damage shakes the screen briefly, kills and hits throw square particles, enemies flash bone on hit, bullets have tracers and stop on solid terrain, muzzle flashes, landing dust, squash/stretch on the player sprite, and a full set of synthesized sound effects plus a looping chiptune track (fixed pitch, not pitch-varied). Sound can be turned off on the home screen and in the pause menu; the game reads the same information from visual cues too.
- **One shared permadeath save** — `SaveRepository` stores one run `{seed, roomIndex}` in shared preferences. Single player and (later) co-op use the same record. Clearing a room saves the new unlocked room. Dying wipes the save; a new run starts from room 1 with a new seed.
- **Touch controls** — built around mobile-platformer findings (precise move buttons beat sticks for platforming; cluster actions for the right thumb; visible pressed states; haptics on jump/dash/fire). Four presets plus full per-control customization:
  - **Buttons + Auto-aim** — left/right move buttons, fire (auto-aim), jump and dash in a right-thumb cluster. Default.
  - **Stick + Fire** — left move stick (14% deadzone + rescaling), fire button (auto-aim), jump and dash.
  - **Twin Sticks** — move stick + aim stick (aim and fires while held), with jump and dash buttons.
  - **Stick + Tap** — move stick and tap or drag the level to aim and shoot (touch is mapped through the camera), with jump and dash buttons.
  - Every control (sticks, move buttons, jump, dash, fire, pause) can be dragged to a new position and given its own size and opacity. Layouts are stored per preset. All controls are flat ink/bone/vermilion shapes with a 3 px press offset.
  - The aim/shoot styles cover tap, aim joystick, auto-aim and joystick + fire button.

### Not in this slice yet

- Online co-op (1–8 players, peer to peer, room code/link, shared save, respawn in the unlocked room)
- Hundreds of weapons and hundreds of accessories (only one starter pulse rifle exists right now)
- PC and browser builds
- Real art and audio assets (current art is flat shapes; audio is synthesized in-repo)

---

## Architecture: what runs where, and why

| Part | Technology | Why |
| --- | --- | --- |
| App shell, menus, HUD, settings | **Flutter / Dart** | One codebase for iOS, Android, PC and web in the requested platform order. Mature, reliable mobile tooling and very solid touch input handling. |
| Game rendering (flat pixel shapes) | **Flutter `CustomPainter` + Canvas** | GPU-accelerated on both phones, zero extra dependencies. Entities are read straight out of the core's float buffer and drawn in batched square points; level geometry is flat rects with 3 px ink outlines. |
| Touch input and control customization | **Flutter widgets + raw `Listener`** | Multi-touch joysticks and buttons without a gesture-arena fight; positions/size/opacity are plain data saved to preferences. |
| Simulation, enemy AI, collision, game logic, camera | **Blood** (`core/`) | CPU-heavy work on weak phones: level generation, movement physics, collision forgiveness, spatial hash, enemy AI, bullets, camera, events, gate and permadeath state. Compiled to native code and called over a tiny C ABI. |
| UI kit / palette | **`lib/ui/`** | Custom flat `PixelButton`, `PixelPanel`, slider theme and one palette. No default Material buttons, chips, cards or gradients. |
| Audio | **Native AVAudioPlayer engine + synthesized WAVs** | `tool/gen_sfx.dart` writes every SFX and the music loop into `assets/sfx/` at build time. On iOS, `tool/prepare_ios.sh` injects `tool/ios_k2audio.swift` into `AppDelegate.swift`: it preloads pooled AVAudioPlayer voices and loops music over a tiny `k2ran/audio` method channel, so playback never loads assets or swaps players mid-game. No third-party audio plugin, assets, network or account. (The manual Android workflow is silent until a matching native channel is added.) |
| Networking (next milestone) | **Flutter + WebRTC data channels** | Flutter has packages for WebRTC on iOS/Android/desktop/web. Host-authoritative simulation in Blood; peers send input and receive snapshots. See the online plan below. |
| Save / settings storage | **`shared_preferences`** | One small JSON record for the shared run and one for controls; reliable on iOS and Android, works on desktop later. |

### What Blood can really do (checked before committing)

Blood is early pre-alpha (we pin **v0.0.28**), so the architecture only relies on parts that are real today:

- **Supported and used:** native code compilation, `@export` C ABI with a generated header, `staticlib` and `cdylib`, stable `i64`/`f32`/slices/scalars across the ABI, and WASM output for the future browser build.
- **iOS target:** `--target ios-arm64 --emit staticlib` (cross-compiled on macOS with the Xcode SDK). Blood's iOS target emits only `staticlib`/`ir`; that is exactly what the app links.
- **Android target:** `--target android-arm64 --emit cdylib` with the Android NDK (API 28+). The `.so` is packaged in `jniLibs/arm64-v8a`.
- **Not used:** Blood's `ui` package. It lists only macOS, Linux and web, so Flutter owns all UI on phones.
- **Risk, stated plainly:** upstream marks iOS and Android targets as build-only/untested. Our CI proves the core compiles for both targets, runs the logic tests on the host, and (on iOS) that the `k2ran_*` symbols are exported in the built app binary. Runtime behaviour on real devices still needs the user's device tests; keeping the ABI small and memory caller-owned means a Blood bug cannot corrupt Dart-managed objects.
- **No Blood runtime library underneath:** Blood's generated static/cdylib bundles its own runtime; Dart calls only `k2ran_version`, `k2ran_init`, `k2ran_step` (plus `blood_last_trap_code` to detect traps). On iOS the library is force-loaded and symbols kept; on Android it is loaded with `DynamicLibrary.open`.

### The core ABI

The Flutter side allocates two buffers once and passes them into every call — no allocation happens inside the core per frame:

- `i64[6688]` — header (room index, seed, RNG, counts, gate/dead/kill flags, dash direction, per-step **event bitfield**) and a 2,560-cell spatial hash grid (`heads` + `next` links) covering a 12,800 px wide level.
- `f32[68672]` — fixed sections for the player and camera header, 256 platforms, up to 4,096 enemies (12 floats each: position, velocity, hp, kind, radius, flash, home point, aggro state, patrol direction), 2,048 bullets and 1,024 particles.

Exports: `k2ran_version()`, `k2ran_init(ints, floats, seed, roomIndex, viewWidth, viewHeight)`, `k2ran_step(ints, floats, moveX, aimX, aimY, buttons, dt)`. The width/height passed to `k2ran_init` are the logical viewport; the core generates a level 4.4 view-widths wide and reuses that viewport for camera clamping. `buttons` bit 0 = jump held, bit 1 = fire held, bit 2 = dash held; the core edge-detects jump and dash presses itself and auto-aims at the nearest live enemy within 1,000 px when fire is held with no aim vector.

`ints[piEvents]` is cleared at the start of each step and reports what happened: jump, double jump, dash, shoot, enemy hit, kill, player hurt, gate opened, death, next room, hard landing. The shell turns those bits into sounds, haptics and hitstop — the core stays platform-agnostic. Layout constants live in `core/core.blood` and `lib/core/core_layout.dart` and share `ABI_VERSION = 3`.

The core is simulated at a fixed 60 Hz step from a Flutter `Ticker`; rendering reads the state buffers directly, including the core's camera.

### Performance notes

- The renderer repaints only when a simulation step actually ran (at most 60 fps even on 120 Hz ProMotion screens), and not at all during hitstop or pause.
- Catch-up is capped at two simulation steps per frame, so a slow device never death-spirals.
- The HUD rebuilds on discrete changes, while the level progress marker is throttled to about 12 updates per second instead of every step.
- The painter reuses a single `Paint` object and pre-allocated float buffers: frames allocate almost nothing, and only platforms/enemies/bullets inside the camera window are drawn.
- Sound effects are throttled (shoot/hit/kill/land) and played from preloaded native voice pools with no per-sound file or channel-plugin work; music loops on its own player. The audio session uses `playback` + `mixWithOthers` and is reactivated when the app becomes active again.

### Design notes from research

- **Player movement / forgiveness** (Celeste-style): lock the movement envelope; give coyote time and jump buffering; soften gravity at the jump peak while jump is held; add jump corner correction and dash ledge correction so near-misses feel like clutch plays instead of physics gotchas.
- **Game juice**: layered feedback — short hitstop on hits/kills, small decaying screenshake, restrained square particles, solid-colour hit flashes, squash/stretch on the player, and sound effects on every event, with visual cues carrying the same information.
- **UI restraint**: show only what the current moment needs, keep the centre clear, anchor HUD to the edges, one clear primary action in menus, and make every surface match the game's art direction (flat ink/bone/vermilion, one pixel font, no default Material styling).
- **Level design**: place every gap, ledge and platform inside the measured jump envelope; give each jump a readable landing; verify traversal in an automated test rather than by eye alone.
- **Touch controls**: precise move buttons for platforming, a right-thumb action cluster for jump/dash/fire, joystick as an option, visible pressed feedback and haptics.
- **Reference style**: minimalist limited-palette pixel games (Downwell's red/white/black approach) informed the three-colour ink/bone/vermilion look.

### Online plan (next milestone, not in this slice)

- **1–8 players, peer to peer, host-authoritative.** One player hosts the Blood simulation; up to 7 others connect over WebRTC data channels (star topology). Peers send compact input messages; the host broadcasts the state delta/snapshot.
- **Room code or link.** Hosting allocates a short room code. Joining takes a code or a link that carries it (deep link / custom scheme). The code is a rendezvous name, not a server.
- **Free relay only.** Signaling uses a free public MQTT-over-WebSocket broker (no account, no key, no paid tier); game data goes peer to peer over WebRTC with free public STUN. No TURN is planned at first, so Wi-Fi/LAN and cooperative NATs are the target, matching the "mobile data not a priority" requirement.
- **Shared save and permadeath.** The host owns the one shared save. Clearing a room checkpoints the new room for the team. A dead player becomes a spectator and respawns in the newly unlocked room once the team clears it; if the team wipes, everyone resets together.
- **Platforms.** WebRTC data channels work on iOS, Android and (later) desktop and browser through Flutter plugins. Desktop builds can additionally offer direct LAN join.

### Weapons and accessories plan (after co-op)

The goal is Terraria-scale content (hundreds of each) without hand-authoring hundreds of assets. The intended model is data-driven: a small set of weapon archetypes (projectile, spread, piercing, orbit, melee, explosive, beam…) combined with generated modifier combinations into a deterministic catalog in Blood; accessories likewise compose stat/behaviour modifiers. Picking one up adds it to a run inventory; equipping modifies the Blood simulation's parameters. That keeps simulation cost in native code and lets placeholder shapes stand in until real art arrives.

---

## Repository layout

```
core/                       Blood simulation core (package.blood, core.blood, in-file tests)
lib/
  audio/                    MethodChannel bridge to the native sound engine
  core/                     C ABI bindings, buffer layout, FFI loader
  game/                     controller (fixed step, hitstop, events), painter, touch widgets, controls config
  screens/                  home, game, controls editor
  services/                 shared permadeath save
  ui/                       flat palette + PixelButton/PixelPanel slider kit
assets/
  fonts/                    Silkscreen Regular/Bold (OFL) + OFL.txt
  sfx/                      generated at build time by tool/gen_sfx.dart
tool/
  gen_sfx.dart              synthesizes all SFX + the looping music track (pure Dart)
  ios_k2audio.swift         native preloaded AVAudioPlayer engine injected into AppDelegate.swift
  scaffold_platforms.sh     generates android/ios with the current Flutter SDK
  prepare_android.sh        minSdk 28, copies libk2ran_core.so into arm64-v8a jniLibs, app label
  prepare_ios.sh            links libk2ran_core.a, iOS 17.4 floor, landscape, display name, injects K2Audio
.github/workflows/
  core.yml                  Blood check/test + host build
  android.yml               manual: Blood android-arm64 + Flutter analyze/test + release APK
  ios.yml                   Blood ios-arm64 + Flutter analyze + unsigned IPA (generates SFX first)
```

The native `android/` and `ios/` folders are generated during CI by `tool/scaffold_platforms.sh` with the current Flutter stable templates and are intentionally gitignored. `assets/sfx/` is generated by `tool/gen_sfx.dart` before builds (and gitignored).

---

## Builds and testing

All builds run on GitHub Actions (public repo, free minutes) with caching for the Blood toolchain, Flutter SDK, Gradle and CocoaPods. Flutter is pinned to 3.44.9 and Blood to 0.0.28 so builds stay reproducible.

- **iPhone (built automatically on push/PR)** — `iOS` workflow uploads artifact `k2ran-ios-unsigned-ipa` (`k2ran-ios-unsigned.ipa`, release, unsigned, arm64, iOS 17.4+). Install with a free Apple ID using Sideloadly or AltStore (it re-signs the unsigned IPA on your computer; free-account installs need re-signing every 7 days).
- **Android (manual for now)** — `Android` workflow is `workflow_dispatch` only while the test device is an iPhone. When run, it uploads artifact `k2ran-android-apk` (`k2ran-android.apk`, release, arm64-v8a, minSdk 28, debug-signed so it installs directly). On the phone: allow installing from the source you downloaded with, then open the APK.

### Local development

```sh
# Blood core: check, test and build for the host
(cd core && blood check && blood test)

# Generate the sound assets (needed before Flutter builds)
dart tool/gen_sfx.dart

# Android
bash tool/scaffold_platforms.sh android
(cd core && blood build k2ran_core --release --emit cdylib --emit-header build/k2ran_core.h --target android-arm64 -o build/libk2ran_core.so)
bash tool/prepare_android.sh core/build/libk2ran_core.so
flutter pub get && flutter build apk --release --target-platform android-arm64

# iOS (macOS 15+ Apple Silicon, Xcode)
bash tool/scaffold_platforms.sh ios
(cd core && blood build k2ran_core --release --emit staticlib --emit-header build/k2ran_core.h --target ios-arm64 -o build/libk2ran_core.a)
bash tool/prepare_ios.sh core/build/libk2ran_core.a
flutter pub get && flutter build ios --release --no-codesign
```

Blood 0.0.28 installs from its GitHub release archives (`blood-0.0.28-linux-x86_64.tar.gz` or `blood-0.0.28-macos-arm64.tar.gz`, extracted to `~/.blood`).

### Credits

- Font: **Silkscreen** by Jason Kottke, SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
- All sound effects and the music loop are synthesized by `tool/gen_sfx.dart`; playback uses the small native `K2Audio` engine in `tool/ios_k2audio.swift`.

---

## What to test in this build

1. Home screen: flat ink/bone pixel-print title screen (K2RAN), PLAY / NEW RUN / CONTROLS, sound toggle top-right, run info line. No core error panel.
2. Start Run: explore the multi-screen level — smooth camera with look-ahead, HUD progress line toward the gate on the far right, health segments top-left, enemy counter top-centre.
3. Platforming feel: climb plateaus, jump the pillars, try to clip a ceiling corner (should nudge around it), dash into a ledge (should pop onto it), dash through gaps. Hold jump near the apex for a softer landing.
4. Combat juice: hits flash enemies, kills freeze for a beat and burst particles, damage shakes the screen; sounds and music play; toggle sound off/on in pause.
5. Clear enemies (patrolling until you approach; the last few hunt you); walk into the glowing gate for the next level.
6. Die on purpose: RUN LOST overlay and shared save wiped; NEW RUN restarts at room 1 with a new seed. Kill/reopen the app mid-run: Continue resumes at the last cleared room.
7. Controls: default Buttons + Auto-aim, then Stick + Fire, Twin Sticks, Stick + Tap; drag/resize/fade every control (including Dash) in the flat controls editor and play with the changed layout.
8. Performance feel as enemy counts grow (60 at room 1, +45 per room, up to 2,400 spread over the level).
