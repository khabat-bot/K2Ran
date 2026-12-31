import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/core_layout.dart';
import '../core/core_library.dart';
import '../game/controls_config.dart';
import '../game/game_controller.dart';
import '../game/game_painter.dart';
import '../game/input_widgets.dart';
import '../services/save_repository.dart';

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

  void _updateTap(Offset local, Size size, bool active) {
    final f = widget.world.floats;
    final roomW = f[CoreLayout.pfRoomW];
    final roomH = f[CoreLayout.pfRoomH];
    if (roomW <= 0 || roomH <= 0) return;
    final scale = math.min(size.width / roomW, size.height / roomH);
    final ox = (size.width - roomW * scale) / 2;
    final oy = (size.height - roomH * scale) / 2;
    _input.tapWorldX = (local.dx - ox) / scale;
    _input.tapWorldY = (local.dy - oy) / scale;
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
      backgroundColor: const Color(0xFF070B18),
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
          accent: const Color(0xFF4DE1FF),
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
          accent: const Color(0xFFFF8A3D),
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
          color: const Color(0xFF4DE1FF),
          label: 'JUMP',
          icon: Icons.keyboard_double_arrow_up,
          onChanged: (held) => _input.jumpHeld = held,
        );
      case ControlId.fire:
        return TouchButton(
          key: const ValueKey('ctl-fire'),
          size: geom.size,
          opacity: geom.opacity,
          color: const Color(0xFFFF8A3D),
          label: 'FIRE',
          icon: Icons.bolt,
          onChanged: (held) => _input.fireHeld = held,
        );
      case ControlId.moveLeft:
        return TouchButton(
          key: const ValueKey('ctl-left'),
          size: geom.size,
          opacity: geom.opacity,
          color: const Color(0xFF7DA2FF),
          label: '',
          icon: Icons.chevron_left,
          onChanged: (held) => _input.leftHeld = held,
        );
      case ControlId.moveRight:
        return TouchButton(
          key: const ValueKey('ctl-right'),
          size: geom.size,
          opacity: geom.opacity,
          color: const Color(0xFF7DA2FF),
          label: '',
          icon: Icons.chevron_right,
          onChanged: (held) => _input.rightHeld = held,
        );
      case ControlId.pause:
        return TouchButton(
          key: const ValueKey('ctl-pause'),
          size: geom.size,
          opacity: geom.opacity,
          color: const Color(0xFFB9C7E6),
          label: '',
          icon: Icons.pause,
          onTap: _togglePause,
        );
    }
  }

  Widget _buildHud(HudState hud) {
    final hpRatio = hud.maxHp <= 0 ? 0.0 : (hud.hp / hud.maxHp).clamp(0.0, 1.0).toDouble();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.favorite, size: 14, color: Color(0xFFFF4D6D)),
                  const SizedBox(width: 6),
                  Text(
                    '${hud.hp.ceil()}/${hud.maxHp.round()}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'ROOM ${hud.room}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF4DE1FF),
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              SizedBox(
                width: 132,
                height: 6,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: hpRatio,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      hpRatio > 0.35 ? const Color(0xFFFF4D6D) : const Color(0xFFFF8A3D),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'KILLS ${hud.kills}',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.1,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: hud.dead
                ? const SizedBox.shrink()
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: hud.gateOpen
                          ? const Color(0xFF14532D).withValues(alpha: 0.9)
                          : Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: hud.gateOpen
                            ? const Color(0xFF2FD37A)
                            : Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Text(
                      hud.gateOpen
                          ? 'ROOM CLEAR — GO TO THE GATE →'
                          : 'ENEMIES ${hud.enemiesLeft}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: hud.gateOpen ? const Color(0xFFB9FFD6) : Colors.white,
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 60),
      ],
    );
  }

  Widget _buildPauseOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.65),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF101A30),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'PAUSED',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2.0),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _togglePause,
                  child: const Text('RESUME'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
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
      child: Container(
        color: Colors.black.withValues(alpha: 0.72),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: const Color(0xFF1A0F18),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFF4D6D).withValues(alpha: 0.7)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'RUN LOST',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3.0,
                    color: Color(0xFFFF4D6D),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Permadeath — the shared save was wiped.',
                  style: TextStyle(fontSize: 13, color: Color(0xFFE6D7DC)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Room ${hud.room} · Kills ${hud.kills}',
                  style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.6)),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const ValueKey('new-run'),
                  onPressed: _startNewRun,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFF4D6D),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('START NEW RUN'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
