import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/audio_service.dart';
import '../core/core_library.dart';
import '../game/controls_config.dart';
import '../services/save_repository.dart';
import '../ui/palette.dart';
import '../ui/pixel_ui.dart';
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
  bool _soundOn = true;

  @override
  void initState() {
    super.initState();
    _run = widget.saves.loadRun();
    _soundOn = AudioService.instance.enabled;
    try {
      _world = CoreWorld.create();
    } catch (e) {
      _coreError = e.toString();
    }
  }

  Future<void> _play({required bool fresh}) async {
    final world = _world;
    if (world == null || _busy) return;
    AudioService.instance.playClick();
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
    AudioService.instance.playClick();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ControlsScreen(config: widget.controls, prefs: widget.prefs),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _toggleSound() async {
    final audio = AudioService.instance;
    await audio.toggle();
    AudioService.instance.playClick();
    if (mounted) setState(() => _soundOn = audio.enabled);
  }

  @override
  Widget build(BuildContext context) {
    final run = _run;
    final coreReady = _world != null;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: _HomeBackdropPainter()),
          SafeArea(
            child: Stack(
              children: [
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(text: 'K', style: TextStyle(color: K2Palette.bone)),
                              const TextSpan(text: '2', style: TextStyle(color: K2Palette.vermilion)),
                              const TextSpan(text: 'RAN', style: TextStyle(color: K2Palette.bone)),
                            ],
                            style: const TextStyle(
                              fontSize: 64,
                              fontWeight: FontWeight.w700,
                              height: 1.0,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'ROOM-CLEARING SIDESCROLLER',
                          style: TextStyle(fontSize: 10, color: K2Palette.boneDim, letterSpacing: 1.5),
                        ),
                        const SizedBox(height: 12),
                        Container(width: 110, height: 4, color: K2Palette.vermilion),
                        const SizedBox(height: 16),
                        PixelButton(
                          key: const ValueKey('play'),
                          label: run == null ? 'START RUN' : 'CONTINUE  ·  ROOM ${run.roomIndex + 1}',
                          tone: PixelTone.primary,
                          width: 300,
                          height: 54,
                          fontSize: 16,
                          onPressed: coreReady && !_busy ? () => _play(fresh: false) : null,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelButton(
                              key: const ValueKey('new-run-menu'),
                              label: 'NEW RUN',
                              tone: PixelTone.ghost,
                              width: 144,
                              height: 44,
                              fontSize: 12,
                              onPressed: coreReady && !_busy ? () => _play(fresh: true) : null,
                            ),
                            const SizedBox(width: 12),
                            PixelButton(
                              key: const ValueKey('controls'),
                              label: 'CONTROLS',
                              tone: PixelTone.ghost,
                              width: 144,
                              height: 44,
                              fontSize: 12,
                              onPressed: _busy ? null : _openControls,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          run == null
                              ? 'NO RUN IN PROGRESS'
                              : 'RUN ${run.roomIndex + 1}  ·  SEED ${run.seed}',
                          style: const TextStyle(fontSize: 10, color: K2Palette.bone),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'ONE SAVE  ·  DYING WIPES THE RUN',
                          style: TextStyle(fontSize: 8, color: K2Palette.boneDim, letterSpacing: 0.5),
                        ),
                        if (_coreError != null) ...[
                          const SizedBox(height: 10),
                          PixelPanel(
                            borderColor: K2Palette.vermilion,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Text(
                                'CORE ERROR: $_coreError',
                                style: const TextStyle(fontSize: 8, color: K2Palette.bone),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 6,
                  child: PixelButton(
                    label: _soundOn ? 'SOUND ON' : 'SOUND OFF',
                    tone: PixelTone.ghost,
                    height: 32,
                    fontSize: 9,
                    onPressed: _toggleSound,
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 6,
                  child: Text(
                    coreReady ? 'K2RAN SLICE' : 'CORE MISSING',
                    style: const TextStyle(fontSize: 8, color: K2Palette.boneDim),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Flat cut-paper horizon backdrop: ink sky, stars, crescent moon, two stepped
/// skyline layers and a bone-edged ground strip. No gradients.
class _HomeBackdropPainter extends CustomPainter {
  const _HomeBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = K2Palette.ink);

    final rng = math.Random(7);
    final star = Paint()..color = K2Palette.bone.withValues(alpha: 0.30);
    for (var i = 0; i < 46; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height * 0.55;
      canvas.drawRect(Rect.fromLTWH(x, y, 2, 2), star);
    }

    final moon = Offset(size.width * 0.82, size.height * 0.26);
    final moonR = math.min(size.width, size.height) * 0.12;
    canvas.drawCircle(moon, moonR, Paint()..color = K2Palette.boneDim);
    canvas.drawCircle(
      moon + Offset(moonR * 0.42, -moonR * 0.16),
      moonR * 0.95,
      Paint()..color = K2Palette.ink,
    );

    void skyline(double step, double minH, double maxH, Color color, int salt) {
      final paint = Paint()..color = color;
      final baseY = size.height * 0.86;
      var i = 0;
      for (var x = -step; x < size.width + step; x += step) {
        final h = ((salt * 7919 + i * 104729) % 1000) / 1000.0;
        final height = (minH + h * (maxH - minH)) * size.height;
        canvas.drawRect(Rect.fromLTWH(x, baseY - height, step + 1, height), paint);
        i++;
      }
      canvas.drawRect(Rect.fromLTWH(0, baseY, size.width, size.height - baseY), paint);
    }

    skyline(58, 0.10, 0.28, K2Palette.ink2, 3);
    skyline(42, 0.05, 0.17, K2Palette.ink2b, 11);

    // Ground slab.
    final groundY = size.height * 0.90;
    canvas.drawRect(Rect.fromLTWH(0, groundY, size.width, size.height - groundY), Paint()..color = K2Palette.ink3);
    canvas.drawRect(Rect.fromLTWH(0, groundY, size.width, 6), Paint()..color = K2Palette.bone);
  }

  @override
  bool shouldRepaint(covariant _HomeBackdropPainter oldDelegate) => false;
}
