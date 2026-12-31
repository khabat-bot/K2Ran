import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/core_layout.dart';
import '../core/core_library.dart';
import '../game/controls_config.dart';
import '../services/save_repository.dart';
import '../ui/palette.dart';
import 'controls_screen.dart';
import 'game_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.prefs,
    required this.saves,
    required this.controls,
  });

  final SharedPreferences prefs;
  final SaveRepository saves;
  final ControlsConfig controls;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  CoreWorld? _world;
  String? _coreError;
  RunSave? _run;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run = widget.saves.loadRun();
    try {
      _world = CoreWorld.create();
    } catch (e) {
      _coreError = e.toString();
    }
  }

  Future<void> _play({required bool fresh}) async {
    final world = _world;
    if (world == null || _busy) return;
    setState(() => _busy = true);
    RunSave run;
    if (fresh || _run == null) {
      run = await widget.saves.startNewRun();
    } else {
      run = _run!;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          world: world,
          saves: widget.saves,
          controls: widget.controls,
          run: run,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _run = widget.saves.loadRun();
    });
  }

  Future<void> _openControls() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ControlsScreen(config: widget.controls, prefs: widget.prefs),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final run = _run;
    final coreReady = _world != null;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: _BackdropPainter()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [K2Palette.accent, K2Palette.accentGreen],
                        ).createShader(bounds),
                        child: const Text(
                          'K2RAN',
                          style: TextStyle(
                            fontSize: 58,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 10,
                            color: Colors.white,
                            height: 1.05,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'ROOM-CLEARING SIDESCROLLER · PLACEHOLDER ART SLICE',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 2.0,
                          fontWeight: FontWeight.w700,
                          color: K2Palette.textDim,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildSaveCard(run),
                      if (_coreError != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3A1620),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: K2Palette.accentHot),
                          ),
                          child: Text(
                            'Simulation core unavailable: $_coreError',
                            style: const TextStyle(fontSize: 12, color: Color(0xFFFFC7D1)),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          FilledButton.icon(
                            key: const ValueKey('play'),
                            onPressed: coreReady && !_busy ? () => _play(fresh: false) : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: K2Palette.accent,
                              foregroundColor: K2Palette.ink,
                              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                                fontSize: 14,
                              ),
                            ),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(run == null ? 'START RUN' : 'CONTINUE · ROOM ${run.roomIndex + 1}'),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('new-run-menu'),
                            onPressed: coreReady && !_busy ? () => _play(fresh: true) : null,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: K2Palette.textMain,
                              side: const BorderSide(color: K2Palette.borderStrong),
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            ),
                            icon: const Icon(Icons.restart_alt_rounded),
                            label: const Text('NEW RUN'),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('controls'),
                            onPressed: _busy ? null : _openControls,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: K2Palette.textMain,
                              side: const BorderSide(color: K2Palette.borderStrong),
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            ),
                            icon: const Icon(Icons.tune_rounded),
                            label: const Text('CONTROLS'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: coreReady
                              ? K2Palette.accentGreen.withValues(alpha: 0.12)
                              : K2Palette.accentWarm.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: coreReady
                                ? K2Palette.accentGreen.withValues(alpha: 0.45)
                                : K2Palette.accentWarm.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          coreReady
                              ? 'BLOOD CORE v${CoreLayout.abiVersion} READY · LARGE MULTI-SCREEN LEVELS · DASH · 4 PRESETS'
                              : 'BLOOD CORE NOT LOADED',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w800,
                            color: coreReady ? K2Palette.accentGreen : K2Palette.accentWarm,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveCard(RunSave? run) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: K2Palette.panel.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: K2Palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            run == null ? Icons.fiber_new_rounded : Icons.save_rounded,
            size: 20,
            color: K2Palette.accentWarm,
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'ONE SHARED SAVE · PERMADEATH',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.w900,
                  color: K2Palette.textDim,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                run == null
                    ? 'No active run. Start one — dying wipes everything.'
                    : 'Room ${run.roomIndex + 1} · Seed ${run.seed} · cleared rooms are saved',
                style: const TextStyle(fontSize: 12, color: K2Palette.textMain),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Lightweight dusk backdrop (sky gradient, moon glow, parallax-style ridges).
class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [K2Palette.bgDeep, K2Palette.bg, Color(0xFF17305A), Color(0xFF241535)],
          stops: [0.0, 0.4, 0.78, 1.0],
        ).createShader(rect),
    );
    canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.22),
      size.height * 0.35,
      Paint()..color = K2Palette.accent.withValues(alpha: 0.07),
    );
    canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.22),
      size.height * 0.17,
      Paint()..color = K2Palette.accent.withValues(alpha: 0.10),
    );
    // Deterministic ridges along the bottom edge.
    final path = Path()..moveTo(0, size.height);
    for (var i = 0; i <= 14; i++) {
      final x = size.width * i / 14.0;
      final peak = math.sin(i * 1.7) * 22 + math.cos(i * 0.9) * 16;
      path.lineTo(x, size.height * 0.80 - peak - 30);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF0B1529).withValues(alpha: 0.85));
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter oldDelegate) => false;
}
