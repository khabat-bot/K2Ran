import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/core_layout.dart';
import '../core/core_library.dart';
import 'controls_config.dart';

/// Live input written by the touch controls and read once per simulation step.
class InputState {
  double moveStickX = 0;
  double moveStickY = 0;
  double aimStickX = 0;
  double aimStickY = 0;
  bool aimStickActive = false;
  bool leftHeld = false;
  bool rightHeld = false;
  bool jumpHeld = false;
  bool dashHeld = false;
  bool fireHeld = false;
  bool tapActive = false;
  double tapWorldX = 0;
  double tapWorldY = 0;

  void reset() {
    moveStickX = 0;
    moveStickY = 0;
    aimStickX = 0;
    aimStickY = 0;
    aimStickActive = false;
    leftHeld = false;
    rightHeld = false;
    jumpHeld = false;
    dashHeld = false;
    fireHeld = false;
    tapActive = false;
  }
}

@immutable
class HudState {
  const HudState({
    required this.room,
    required this.enemiesLeft,
    required this.hp,
    required this.maxHp,
    required this.kills,
    required this.gateOpen,
    required this.dead,
    required this.seed,
    required this.playerX,
    required this.levelW,
  });

  final int room;
  final int enemiesLeft;
  final double hp;
  final double maxHp;
  final int kills;
  final bool gateOpen;
  final bool dead;
  final int seed;
  final double playerX;
  final double levelW;

  double get progress => levelW <= 0 ? 0 : (playerX / levelW).clamp(0.0, 1.0).toDouble();

  @override
  bool operator ==(Object other) {
    return other is HudState &&
        other.room == room &&
        other.enemiesLeft == enemiesLeft &&
        other.hp == hp &&
        other.maxHp == maxHp &&
        other.kills == kills &&
        other.gateOpen == gateOpen &&
        other.dead == dead &&
        other.seed == seed &&
        other.playerX == playerX &&
        other.levelW == levelW;
  }

  @override
  int get hashCode =>
      Object.hash(room, enemiesLeft, hp, maxHp, kills, gateOpen, dead, seed, playerX, levelW);
}

typedef RoomUnlockedCallback = Future<void> Function(int seed, int roomIndex);
typedef RunLostCallback = Future<void> Function();

/// Drives the Blood simulation at a fixed 60 Hz step and publishes HUD state.
class GameController {
  GameController({
    required this.world,
    required this.input,
    required this.preset,
    required this.onRoomUnlocked,
    required this.onRunLost,
    this.onEvents,
  });

  final CoreWorld world;
  final InputState input;
  final ControlPreset preset;
  final RoomUnlockedCallback onRoomUnlocked;
  final RunLostCallback onRunLost;
  final ValueChanged<int>? onEvents;

  final ValueNotifier<HudState> hud = ValueNotifier(
    const HudState(
      room: 1,
      enemiesLeft: 0,
      hp: 100,
      maxHp: 100,
      kills: 0,
      gateOpen: false,
      dead: false,
      seed: 0,
      playerX: 0,
      levelW: 1,
    ),
  );

  static const double fixedStep = 1.0 / 60.0;

  int runSeed = 0;
  int lastSavedRoom = -1;
  bool _deadNotified = false;
  double _accumulator = 0;
  double _hitstop = 0;
  double _hudClock = 0;

  void startRun({
    required int seed,
    required int roomIndex,
    required double viewWidth,
    required double viewHeight,
  }) {
    input.reset();
    runSeed = seed;
    _deadNotified = false;
    _accumulator = 0;
    world.init(seed: seed, roomIndex: roomIndex, width: viewWidth, height: viewHeight);
    lastSavedRoom = world.roomIndex;
    _hitstop = 0;
    _hudClock = 0;
    _publishHud(force: true);
  }

  /// Advance real time by [elapsedSeconds], stepping the fixed simulation.
  /// Returns true when at least one simulation step ran, so the renderer can
  /// skip repainting on in-between display ticks and during hitstop.
  bool advance(double elapsedSeconds) {
    if (elapsedSeconds <= 0) return false;
    if (elapsedSeconds > 0.1) elapsedSeconds = 0.1;
    _hudClock += elapsedSeconds;
    // Hitstop: freeze the simulation for a few frames on kills and damage so
    // impacts have weight. The UI and audio keep running.
    if (_hitstop > 0) {
      _hitstop -= elapsedSeconds;
      if (_hitstop < 0) _hitstop = 0;
      _publishHud();
      return false;
    }
    _accumulator += elapsedSeconds;
    var steps = 0;
    var stepped = false;
    // Cap catch-up at two steps per frame so a slow device never death-spirals.
    while (_accumulator >= fixedStep && steps < 2 && _hitstop <= 0) {
      _step(fixedStep);
      _accumulator -= fixedStep;
      steps++;
      stepped = true;
      if (world.dead) break;
    }
    if (_accumulator > fixedStep * 2) _accumulator = 0;
    _publishHud();
    return stepped;
  }

  void _step(double dt) {
    if (world.dead) return;

    double moveX;
    if (preset.usesMoveStick) {
      moveX = input.moveStickX;
    } else {
      moveX = (input.rightHeld ? 1.0 : 0.0) - (input.leftHeld ? 1.0 : 0.0);
    }

    var aimX = 0.0;
    var aimY = 0.0;
    var fire = false;

    final f = world.floats;
    final playerX = f[CoreLayout.pfX];
    final playerY = f[CoreLayout.pfY];

    if (preset.usesTapShoot && input.tapActive) {
      aimX = input.tapWorldX - playerX;
      aimY = input.tapWorldY - (playerY - 8.0);
      final len = math.sqrt(aimX * aimX + aimY * aimY);
      if (len > 8.0) {
        aimX /= len;
        aimY /= len;
        fire = true;
      } else {
        aimX = 0;
        aimY = 0;
      }
    } else if (preset.usesAimStick && input.aimStickActive) {
      aimX = input.aimStickX;
      aimY = input.aimStickY;
      fire = true;
    } else {
      fire = input.fireHeld;
    }

    world.step(
      moveX: moveX,
      aimX: aimX,
      aimY: aimY,
      jumpHeld: input.jumpHeld,
      fireHeld: fire,
      dashHeld: input.dashHeld,
      dt: dt,
    );

    final events = world.events;
    if (events != 0) {
      onEvents?.call(events);
      if ((events & CoreLayout.evHurt) != 0) {
        _hitstop = 0.065;
      } else if ((events & CoreLayout.evKill) != 0) {
        _hitstop = 0.035;
      }
    }

    if (world.roomIndex != lastSavedRoom) {
      lastSavedRoom = world.roomIndex;
      onRoomUnlocked(runSeed, lastSavedRoom);
    }
    if (world.dead && !_deadNotified) {
      _deadNotified = true;
      onRunLost();
    }
  }

  void _publishHud({bool force = false}) {
    final next = HudState(
      room: world.roomIndex + 1,
      enemiesLeft: world.dead ? 0 : world.enemyCount,
      hp: world.hp,
      maxHp: world.maxHp,
      kills: world.killCount,
      gateOpen: world.gateOpen,
      dead: world.dead,
      seed: runSeed,
      playerX: world.playerX,
      levelW: world.roomW,
    );
    final prev = hud.value;
    final discrete = prev.room != next.room ||
        prev.enemiesLeft != next.enemiesLeft ||
        prev.hp != next.hp ||
        prev.maxHp != next.maxHp ||
        prev.kills != next.kills ||
        prev.gateOpen != next.gateOpen ||
        prev.dead != next.dead ||
        prev.seed != next.seed;
    // Progress moves every step while walking; only push it ~12 times a second.
    final progressDue = _hudClock >= 0.08 && (prev.playerX != next.playerX || prev.levelW != next.levelW);
    if (force || discrete || progressDue) {
      _hudClock = 0;
      hud.value = next;
    }
  }

  void dispose() {
    hud.dispose();
  }
}
