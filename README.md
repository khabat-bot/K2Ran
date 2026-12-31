# K2Ran

K2Ran is a 2D co-op room-clearing sidescroller for 1–8 players. Rooms are procedurally generated, clearing a room opens the gate to the next one, and dying is permanent: one shared save covers single player and co-op, and a lost run wipes everything.

**Current state (first slice):** a playable single-player slice for iPhone and Android. For now GitHub Actions builds the **iOS IPA** automatically (the test device is an iPhone); the Android APK workflow is kept manual-only (`workflow_dispatch`). Co-op, the full weapon/accessory catalog, PC and browser builds come next (see the roadmap at the bottom of the chat).

> Placeholder art only right now: rectangles, circles and batched points. Movement, room generation, combat, permadeath save and the control editor are real.

---

## What is in this slice

- **Procedural rooms** — each room is generated from `(run seed, room index)` in the Blood core: three platform tiers, a floor, an exit gate and a mix of crawlers, flyers and brutes. The layout and spawns are deterministic for a given seed and room, so co-op clients will agree on the room without sharing geometry.
- **Clear to advance** — the gate stays locked until every enemy is dead, then opens. Walking into it unlocks the next room and checkpoints the shared save.
- **Thousands of enemies** — rooms scale from 60 enemies at room 1 up to 2,400 alive at once, simulated in Blood with dense arrays and a spatial hash (no allocation per frame). The renderer batches enemies, bullets and particles into a handful of `drawRawPoints` calls.
- **Fast movement** — acceleration-based run speed, variable-height jump, double jump, coyote time and jump buffering.
- **One shared permadeath save** — `SaveRepository` stores one run `{seed, roomIndex}` in shared preferences. Single player and (later) co-op use the same record. Clearing a room saves the new unlocked room. Dying wipes the save; a new run starts from room 1 with a new seed.
- **Touch controls** — four presets plus full per-control customization:
  - **Twin Sticks** — move stick + aim stick (aim joystick, fires while held) + jump.
  - **Stick + Fire** — move stick + fire button (auto-aim) + jump. Default.
  - **Buttons + Auto-aim** — left/right move buttons + fire button (auto-aim) + jump.
  - **Stick + Tap** — move stick + tap/drag anywhere on the play field to aim and shoot (tap, aim joystick, auto-aim and joystick + fire button are all covered).
  - Every control (sticks, buttons and pause) can be dragged to a new position and given its own size and opacity. Layouts are stored per preset.

### Not in this slice yet

- Online co-op (1–8 players, peer to peer, room code/link, shared save, respawn in the unlocked room)
- Hundreds of weapons and hundreds of accessories (only one starter pulse rifle exists right now)
- PC and browser builds
- Real art and audio

---

## Architecture: what runs where, and why

| Part | Technology | Why |
| --- | --- | --- |
| App shell, menus, HUD, settings | **Flutter / Dart** | One codebase for iOS, Android, PC and web in the requested platform order. Mature, reliable mobile tooling and very solid touch input handling. |
| Game rendering (placeholder shapes) | **Flutter `CustomPainter` + Canvas** | GPU-accelerated on both phones, zero extra dependencies. Entities are read straight out of the core's float buffer and drawn in batched points; level geometry is a few rounded rects. |
| Touch input and control customization | **Flutter widgets + raw `Listener`** | Multi-touch joysticks and buttons without a gesture-arena fight; positions/size/opacity are plain data saved to preferences. |
| Simulation, enemy AI, collision, game logic | **Blood** (`core/`) | CPU-heavy work on weak phones: room generation, movement physics, platform collision, spatial hash, enemy AI, bullets, gate and permadeath state. Compiled to native code and called over a tiny C ABI. |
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

- `i64[4640]` — header (room index, seed, RNG, counts, gate/dead/kill flags) and a 512-cell spatial hash grid (`heads` + `next` links).
- `f32[48448]` — fixed sections for the player, platforms, up to 4,096 enemies, 2,048 bullets and 512 particles.

Exports: `k2ran_version()`, `k2ran_init(ints, floats, seed, roomIndex, width, height)`, `k2ran_step(ints, floats, moveX, aimX, aimY, buttons, dt)`. `buttons` bit 0 = jump held, bit 1 = fire held; the core edge-detects jump presses itself and auto-aims at the nearest live enemy when fire is held with no aim vector. Layout constants live in `core/core.blood` and `lib/core/core_layout.dart` and share `ABI_VERSION = 1`.

The core is simulated at a fixed 60 Hz step from a Flutter `Ticker`; rendering reads the state buffers directly.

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
  core/                     C ABI bindings, buffer layout, FFI loader
  game/                     controller (fixed step), painter, touch widgets, controls config
  screens/                  home, game, controls editor
  services/                 shared permadeath save
tool/
  scaffold_platforms.sh     generates android/ios with the current Flutter SDK
  prepare_android.sh        minSdk 28, copies libk2ran_core.so into arm64-v8a jniLibs, app label
  prepare_ios.sh            links libk2ran_core.a, iOS 17.4 floor, landscape, display name
.github/workflows/
  core.yml                  Blood check/test + host build
  android.yml               Blood android-arm64 + Flutter analyze + release APK
  ios.yml                   Blood ios-arm64 + Flutter analyze + unsigned IPA
```

The native `android/` and `ios/` folders are generated during CI by `tool/scaffold_platforms.sh` with the current Flutter stable templates and are intentionally gitignored. A local build needs the same two commands shown in the workflow.

---

## Builds and testing

All builds run on GitHub Actions (public repo, free minutes) with caching for the Blood toolchain, Flutter SDK, Gradle and CocoaPods. Flutter is pinned to 3.44.9 and Blood to 0.0.28 so builds stay reproducible.

- **iPhone (built automatically on push/PR)** — `iOS` workflow uploads artifact `k2ran-ios-unsigned-ipa` (`k2ran-ios-unsigned.ipa`, release, unsigned, arm64, iOS 17.4+). Install with a free Apple ID using Sideloadly or AltStore (it re-signs the unsigned IPA on your computer; free-account installs need re-signing every 7 days).
- **Android (manual for now)** — `Android` workflow is `workflow_dispatch` only while the test device is an iPhone. When run, it uploads artifact `k2ran-android-apk` (`k2ran-android.apk`, release, arm64-v8a, minSdk 28, debug-signed so it installs directly). On the phone: allow installing from the source you downloaded with, then open the APK.

### Local development

```sh
# Blood core: check, test and build for the host
(cd core && blood check && blood test)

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

---

## What to test in this build

1. Home screen loads and says **BLOOD CORE v1 READY**.
2. Start Run: move, jump (tap again for double jump), shoot, and clear the room. The gate turns green and pulses; walk into it to load room 2.
3. Die on purpose: the run-lost overlay appears and the shared save is wiped; Start New Run starts at room 1 with a new seed.
4. Kill the app mid-run and reopen: Continue resumes at the last cleared room.
5. Controls: switch presets, drag controls, change size and opacity, then play with the changed layout. Try Twin Sticks, Stick + Tap and Buttons + Auto-aim.
6. Performance feel: rooms grow by 45 enemies per room (up to 2,400); watch how movement, aiming and frame rate hold up on the phone.
