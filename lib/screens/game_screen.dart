import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../audio/audio_service.dart';
import '../core/core_layout.dart';
import '../core/core_library.dart';
import '../game/controls_config.dart';
import '../game/game_controller.dart';
import '../game/game_painter.dart';
import '../game/input_widgets.dart';
import '../services/save_repository.dart';
import '../ui/palette.dart';
import '../ui/pixel_ui.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.world,
    required this.saves,
    required this.controls,
    required this.run,
  });

  final CoreWorld world;
  final SaveRepository saves;
  final ControlsConfig controls;
  final RunSave run;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  final InputState _input = InputState();
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final RenderScratch _scratch = RenderScratch();

  late final GameController _controller;
  Ticker? _ticker;
  Duration _lastElapsed = Duration.zero;
  bool _resetClock = true;
  bool _started = false;
  bool _paused = false;
  double _viewW = 1280;
  double _viewH = CoreLayout.viewHeight;

  @override
  void initState() {
    super.initState();
    _controller = GameController(
      world: widget.world,
      input: _input,
      preset: widget.controls.preset,
      onRoomUnlocked: (seed, room) async {
        await widget.saves.advanceRoom(seed, room);
      },
      onRunLost: () async {
        await widget.saves.wipeRun();
      },
      onEvents: (events) {
        AudioService.instance.onEvents(events);
        if ((events & CoreLayout.evHurt) != 0) {
          HapticFeedback.mediumImpact();
        }
      },
    );
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (!_started || _paused) return;
    if (_resetClock) {
      _resetClock = false;
      _lastElapsed = elapsed;
      return;
    }
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    if (_controller.advance(dt)) {
      _frame.value++;
    }
  }

  void _togglePause() {
    if (_controller.hud.value.dead) return;
    AudioService.instance.playClick();
    setState(() {
      _paused = !_paused;
      if (_paused) _input.reset();
      _resetClock = true;
    });
  }

  Future<void> _startNewRun() async {
    AudioService.instance.playClick();
    final run = await widget.saves.startNewRun();
    if (!mounted) return;
    _input.reset();
    _controller.startRun(
      seed: run.seed,
      roomIndex: run.roomIndex,
      viewWidth: _viewW,
      viewHeight: _viewH,
    );
    setState(() {
      _paused = false;
      _resetClock = true;
    });
  }

  Future<void> _toggleSound() async {
    final audio = AudioService.instance;
    await audio.toggle();
    if (mounted) setState(() {});
  }

  /// Maps a screen touch to world coordinates using the current camera.
  void _updateTap(Offset local, Size size, bool active) {
    final f = widget.world.floats;
    final viewW = f[CoreLayout.pfViewW];
    final viewH = f[CoreLayout.pfViewH];
    if (viewW <= 0 || viewH <= 0) return;
    final scale = math.min(size.width / viewW, size.height / viewH);
    final ox = (size.width - viewW * scale) / 2;
    final oy = (size.height - viewH * scale) / 2;
    final camX = f[CoreLayout.pfCamX];
    final camY = f[CoreLayout.pfCamY];
    _input.tapWorldX = camX + (local.dx - ox) / scale;
    _input.tapWorldY = camY + (local.dy - oy) / scale;
    _input.tapActive = active;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _controller.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K2Palette.ink,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final screenSize = constraints.biggest;
          if (!_started) {
            _viewH = CoreLayout.viewHeight;
            _viewW = (_viewH * screenSize.width / screenSize.height)
                .clamp(CoreLayout.minViewWidth, CoreLayout.maxViewWidth)
                .toDouble();
            _controller.startRun(
              seed: widget.run.seed,
              roomIndex: widget.run.roomIndex,
              viewWidth: _viewW,
              viewHeight: _viewH,
            );
            _started = true;
          }
          final preset = widget.controls.preset;
          final layout = widget.controls.currentLayout;

          return Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: GamePainter(
                      world: widget.world,
                      scratch: _scratch,
                      repaint: _frame,
                    ),
                  ),
                ),
              ),
              if (preset.usesTapShoot)
                Positioned.fill(
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => _updateTap(e.localPosition, screenSize, true),
                    onPointerMove: (e) => _updateTap(e.localPosition, screenSize, true),
                    onPointerUp: (_) => _input.tapActive = false,
                    onPointerCancel: (_) => _input.tapActive = false,
                  ),
                ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, safe) {
                    return Stack(
                      children: [
                        for (final id in preset.controls)
                          if (layout[id] case final geom?)
                            Positioned(
                              left: geom.x * safe.maxWidth - geom.size / 2,
                              top: geom.y * safe.maxHeight - geom.size / 2,
                              child: _buildControl(id, geom),
                            ),
                        Positioned(
                          left: 10,
                          right: 10,
                          top: 6,
                          child: IgnorePointer(
                            child: ValueListenableBuilder<HudState>(
                              valueListenable: _controller.hud,
                              builder: (context, hud, _) => _buildHud(hud),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              ValueListenableBuilder<HudState>(
                valueListenable: _controller.hud,
                builder: (context, hud, _) {
                  if (!hud.dead || _paused) return const SizedBox.shrink();
                  return _buildDeathOverlay(hud);
                },
              ),
              if (_paused) _buildPauseOverlay(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildControl(ControlId id, ControlGeom geom) {
    switch (id) {
      case ControlId.moveStick:
        return JoystickControl(
          key: const ValueKey('ctl-move-stick'),
          size: geom.size,
          opacity: geom.opacity,
          accent: K2Palette.bone,
          label: 'MOVE',
          onChanged: (v) {
            _input.moveStickX = v.dx;
            _input.moveStickY = v.dy;
          },
          onReleased: () {
            _input.moveStickX = 0;
            _input.moveStickY = 0;
          },
        );
      case ControlId.aimStick:
        return JoystickControl(
          key: const ValueKey('ctl-aim-stick'),
          size: geom.size,
          opacity: geom.opacity,
          accent: K2Palette.ochre,
          label: 'AIM',
          onChanged: (v) {
            _input.aimStickX = v.dx;
            _input.aimStickY = v.dy;
            _input.aimStickActive = true;
          },
          onReleased: () {
            _input.aimStickActive = false;
            _input.aimStickX = 0;
            _input.aimStickY = 0;
          },
        );
      case ControlId.jump:
        return TouchButton(
          key: const ValueKey('ctl-jump'),
          size: geom.size,
          opacity: geom.opacity,
          color: K2Palette.bone,
          label: 'JUMP',
          onChanged: (held) {
            if (held) HapticFeedback.selectionClick();
            _input.jumpHeld = held;
          },
        );
      case ControlId.dash:
        return TouchButton(
          key: const ValueKey('ctl-dash'),
          size: geom.size,
          opacity: geom.opacity,
          color: K2Palette.teal,
          label: 'DASH',
          onChanged: (held) {
            if (held) HapticFeedback.lightImpact();
            _input.dashHeld = held;
          },
        );
      case ControlId.fire:
        return TouchButton(
          key: const ValueKey('ctl-fire'),
          size: geom.size,
          opacity: geom.opacity,
          color: K2Palette.vermilion,
          label: 'FIRE',
          onChanged: (held) {
            if (held) HapticFeedback.selectionClick();
            _input.fireHeld = held;
          },
        );
      case ControlId.moveLeft:
        return TouchButton(
          key: const ValueKey('ctl-left'),
          size: geom.size,
          opacity: geom.opacity,
          color: K2Palette.bone,
          label: '<',
          onChanged: (held) => _input.leftHeld = held,
        );
      case ControlId.moveRight:
        return TouchButton(
          key: const ValueKey('ctl-right'),
          size: geom.size,
          opacity: geom.opacity,
          color: K2Palette.bone,
          label: '>',
          onChanged: (held) => _input.rightHeld = held,
        );
      case ControlId.pause:
        return TouchButton(
          key: const ValueKey('ctl-pause'),
          size: geom.size,
          opacity: geom.opacity,
          color: K2Palette.bone,
          label: 'II',
          onTap: _togglePause,
        );
    }
  }

  Widget _buildHud(HudState hud) {
    final ratio = hud.maxHp <= 0 ? 0.0 : (hud.hp / hud.maxHp).clamp(0.0, 1.0).toDouble();
    final segments = 10;
    final lit = (ratio * segments).ceil();
    final low = ratio <= 0.35;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Health segments + run info.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: K2Palette.ink.withValues(alpha: 0.55),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  for (var i = 0; i < segments; i++)
                    Container(
                      width: 12,
                      height: 16,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: i < lit ? (low ? K2Palette.vermilion : K2Palette.bone) : K2Palette.ink3,
                        border: Border.all(color: K2Palette.ink, width: 2),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'ROOM ${hud.room}  ·  KILLS ${hud.kills}',
                style: const TextStyle(fontSize: 8, color: K2Palette.boneDim),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Enemy counter + level progress toward the gate.
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: hud.dead
                ? const SizedBox.shrink()
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    color: K2Palette.ink.withValues(alpha: 0.55),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          hud.gateOpen ? 'GATE OPEN' : 'ENEMIES ${hud.enemiesLeft}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: hud.gateOpen ? K2Palette.ochre : K2Palette.bone,
                          ),
                        ),
                        const SizedBox(height: 5),
                        SizedBox(
                          width: 200,
                          height: 12,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: K2Palette.ink3,
                                    border: Border.all(color: K2Palette.bone, width: 2),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 2,
                                top: 2,
                                bottom: 2,
                                width: 196 * hud.progress,
                                child: ColoredBox(color: K2Palette.bone.withValues(alpha: 0.35)),
                              ),
                              Positioned(
                                left: (2 + 196 * hud.progress - 4).clamp(0.0, 196.0).toDouble(),
                                top: -3,
                                child: Container(
                                  width: 8,
                                  height: 18,
                                  color: hud.gateOpen ? K2Palette.ochre : K2Palette.vermilion,
                                ),
                              ),
                              Positioned(
                                right: -2,
                                top: -5,
                                child: Container(
                                  width: 6,
                                  height: 22,
                                  color: hud.gateOpen ? K2Palette.ochre : K2Palette.bone,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 50),
      ],
    );
  }

  Widget _buildPauseOverlay() {
    final soundOn = AudioService.instance.enabled;
    return Positioned.fill(
      child: ColoredBox(
        color: K2Palette.ink.withValues(alpha: 0.82),
        child: Center(
          child: PixelPanel(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'PAUSED',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: K2Palette.bone,
                  ),
                ),
                const SizedBox(height: 16),
                PixelButton(
                  label: 'RESUME',
                  tone: PixelTone.primary,
                  width: 220,
                  height: 46,
                  fontSize: 13,
                  onPressed: _togglePause,
                ),
                const SizedBox(height: 10),
                PixelButton(
                  label: soundOn ? 'SOUND: ON' : 'SOUND: OFF',
                  tone: PixelTone.ghost,
                  width: 220,
                  height: 42,
                  fontSize: 11,
                  onPressed: _toggleSound,
                ),
                const SizedBox(height: 10),
                PixelButton(
                  label: 'QUIT TO MENU',
                  tone: PixelTone.ghost,
                  width: 220,
                  height: 42,
                  fontSize: 11,
                  onPressed: () {
                    AudioService.instance.playClick();
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeathOverlay(HudState hud) {
    return Positioned.fill(
      child: ColoredBox(
        color: K2Palette.ink.withValues(alpha: 0.86),
        child: Center(
          child: PixelPanel(
            borderColor: K2Palette.vermilion,
            padding: const EdgeInsets.fromLTRB(28, 22, 28, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'RUN LOST',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: K2Palette.vermilion,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'THE RUN IS OVER',
                  style: TextStyle(fontSize: 11, color: K2Palette.bone),
                ),
                const SizedBox(height: 6),
                Text(
                  'ROOM ${hud.room}  ·  KILLS ${hud.kills}',
                  style: const TextStyle(fontSize: 9, color: K2Palette.boneDim),
                ),
                const SizedBox(height: 18),
                PixelButton(
                  key: const ValueKey('new-run'),
                  label: 'NEW RUN',
                  tone: PixelTone.primary,
                  width: 230,
                  height: 48,
                  fontSize: 14,
                  onPressed: _startNewRun,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
