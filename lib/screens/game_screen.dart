import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../core/core_layout.dart';
import '../core/core_library.dart';
import '../game/controls_config.dart';
import '../game/game_controller.dart';
import '../game/game_painter.dart';
import '../game/input_widgets.dart';
import '../services/save_repository.dart';
import '../ui/palette.dart';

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
    _controller.advance(dt);
    _frame.value++;
  }

  void _togglePause() {
    if (_controller.hud.value.dead) return;
    setState(() {
      _paused = !_paused;
      if (_paused) _input.reset();
      _resetClock = true;
    });
  }

  Future<void> _startNewRun() async {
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
      backgroundColor: K2Palette.bgDeep,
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
                          left: 12,
                          right: 12,
                          top: 8,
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
          accent: K2Palette.accent,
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
          accent: K2Palette.accentWarm,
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
          color: K2Palette.accent,
          label: 'JUMP',
          icon: Icons.keyboard_double_arrow_up_rounded,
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
          color: K2Palette.accentGreen,
          label: 'DASH',
          icon: Icons.fast_forward_rounded,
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
          color: K2Palette.accentWarm,
          label: 'FIRE',
          icon: Icons.bolt_rounded,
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
          color: const Color(0xFF7DA2FF),
          label: '',
          icon: Icons.chevron_left_rounded,
          onChanged: (held) => _input.leftHeld = held,
        );
      case ControlId.moveRight:
        return TouchButton(
          key: const ValueKey('ctl-right'),
          size: geom.size,
          opacity: geom.opacity,
          color: const Color(0xFF7DA2FF),
          label: '',
          icon: Icons.chevron_right_rounded,
          onChanged: (held) => _input.rightHeld = held,
        );
      case ControlId.pause:
        return TouchButton(
          key: const ValueKey('ctl-pause'),
          size: geom.size,
          opacity: geom.opacity,
          color: K2Palette.textDim,
          label: '',
          icon: Icons.pause_rounded,
          onTap: _togglePause,
        );
    }
  }

  Widget _buildHud(HudState hud) {
    final hpRatio = hud.maxHp <= 0 ? 0.0 : (hud.hp / hud.maxHp).clamp(0.0, 1.0).toDouble();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Health + run stats card.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: K2Palette.panel.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: K2Palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.favorite_rounded, size: 14, color: K2Palette.accentHot),
                  const SizedBox(width: 6),
                  Text(
                    '${hud.hp.ceil()}/${hud.maxHp.round()}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: K2Palette.textMain,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'ROOM ${hud.room}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: K2Palette.accent,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: 148,
                height: 8,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: hpRatio,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      hpRatio > 0.35 ? K2Palette.accentHot : K2Palette.accentWarm,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'KILLS ${hud.kills}',
                style: const TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                  color: K2Palette.textDim,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        // Level progress + enemies remaining + gate callout.
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: hud.dead
                ? const SizedBox.shrink()
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: hud.gateOpen
                          ? const Color(0xFF0E3D2C).withValues(alpha: 0.9)
                          : K2Palette.panel.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: hud.gateOpen ? K2Palette.accentGreen : K2Palette.border,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 210,
                          height: 10,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 0,
                                top: 0,
                                bottom: 0,
                                width: 210 * hud.progress,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: K2Palette.accent.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: (210 * hud.progress - 5).clamp(0.0, 200.0).toDouble(),
                                top: -3,
                                child: Container(
                                  width: 10,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: K2Palette.textMain,
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: const [
                                      BoxShadow(color: K2Palette.accent, blurRadius: 8),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                right: -2,
                                top: -4,
                                child: Icon(
                                  Icons.flag_rounded,
                                  size: 17,
                                  color: hud.gateOpen ? K2Palette.accentGreen : K2Palette.textDim,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          hud.gateOpen
                              ? 'ROOM CLEAR — GO THROUGH THE GATE →'
                              : 'ENEMIES LEFT ${hud.enemiesLeft}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                            color: hud.gateOpen ? K2Palette.accentGreen : K2Palette.textMain,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 52),
      ],
    );
  }

  Widget _buildPauseOverlay() {
    return Positioned.fill(
      child: ColoredBox(
        color: K2Palette.ink.withValues(alpha: 0.72),
        child: Center(
          child: Container(
            padding: const EdgeInsets.fromLTRB(26, 22, 26, 22),
            decoration: BoxDecoration(
              color: K2Palette.panel,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: K2Palette.borderStrong),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30, offset: Offset(0, 10))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'PAUSED',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3.0,
                    color: K2Palette.textMain,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _togglePause,
                  style: FilledButton.styleFrom(
                    backgroundColor: K2Palette.accent,
                    foregroundColor: K2Palette.ink,
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  ),
                  child: const Text('RESUME', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: K2Palette.textMain,
                    side: const BorderSide(color: K2Palette.borderStrong),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  ),
                  child: const Text('QUIT TO MENU'),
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
        color: K2Palette.ink.withValues(alpha: 0.78),
        child: Center(
          child: Container(
            padding: const EdgeInsets.fromLTRB(28, 22, 28, 22),
            decoration: BoxDecoration(
              color: const Color(0xFF1D1018),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: K2Palette.accentHot.withValues(alpha: 0.8), width: 2),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30, offset: Offset(0, 10))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'RUN LOST',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4.0,
                    color: K2Palette.accentHot,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Permadeath — the shared save was wiped.',
                  style: TextStyle(fontSize: 13, color: K2Palette.textMain),
                ),
                const SizedBox(height: 4),
                Text(
                  'Room ${hud.room} · Kills ${hud.kills}',
                  style: const TextStyle(fontSize: 12, color: K2Palette.textDim),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  key: const ValueKey('new-run'),
                  onPressed: _startNewRun,
                  style: FilledButton.styleFrom(
                    backgroundColor: K2Palette.accentHot,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                  ),
                  child: const Text('START NEW RUN', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
