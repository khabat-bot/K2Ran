import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/core_layout.dart';
import '../core/core_library.dart';
import '../game/controls_config.dart';
import '../services/save_repository.dart';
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF070B18), Color(0xFF0F1B36), Color(0xFF1B1230)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'K2RAN',
                      style: TextStyle(
                        fontSize: 54,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 8,
                        color: Color(0xFF4DE1FF),
                        shadows: [Shadow(color: Color(0x804DE1FF), blurRadius: 24)],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '2D co-op room-clearing sidescroller · placeholder art',
                      style: TextStyle(
                        fontSize: 13,
                        letterSpacing: 1.0,
                        color: Colors.white.withValues(alpha: 0.65),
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
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFF4D6D)),
                        ),
                        child: Text(
                          'Simulation core unavailable: $_coreError',
                          style: const TextStyle(fontSize: 12, color: Color(0xFFFFC7D1)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        FilledButton.icon(
                          key: const ValueKey('play'),
                          onPressed: coreReady && !_busy ? () => _play(fresh: false) : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF4DE1FF),
                            foregroundColor: const Color(0xFF04121F),
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(run == null ? 'START RUN' : 'CONTINUE · ROOM ${run.roomIndex + 1}'),
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('new-run-menu'),
                          onPressed: coreReady && !_busy ? () => _play(fresh: true) : null,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                          ),
                          icon: const Icon(Icons.restart_alt),
                          label: const Text('NEW RUN'),
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('controls'),
                          onPressed: _busy ? null : _openControls,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                          ),
                          icon: const Icon(Icons.tune),
                          label: const Text('CONTROLS'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      coreReady
                          ? 'BLOOD CORE v${CoreLayout.abiVersion} READY · SINGLE PLAYER SLICE'
                          : 'BLOOD CORE NOT LOADED',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: coreReady
                            ? const Color(0xFF2FD37A)
                            : const Color(0xFFFF8A3D),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSaveCard(RunSave? run) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'ONE SHARED SAVE · PERMADEATH',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFFB9C7E6),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            run == null
                ? 'No active run. Start one — dying wipes everything.'
                : 'Room ${run.roomIndex + 1} · Seed ${run.seed} · cleared rooms are saved',
            style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
          ),
        ],
      ),
    );
  }
}
