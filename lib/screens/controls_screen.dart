import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/controls_config.dart';
import '../ui/palette.dart';

class ControlsScreen extends StatefulWidget {
  const ControlsScreen({super.key, required this.config, required this.prefs});

  final ControlsConfig config;
  final SharedPreferences prefs;

  @override
  State<ControlsScreen> createState() => _ControlsScreenState();
}

class _ControlsScreenState extends State<ControlsScreen> {
  ControlId? _selected;

  ControlsConfig get _config => widget.config;

  @override
  void initState() {
    super.initState();
    _selected = _config.preset.controls.first;
  }

  void _save() {
    _config.saveTo(widget.prefs);
  }

  Color _accentFor(ControlId id) {
    switch (id) {
      case ControlId.moveStick:
      case ControlId.jump:
        return K2Palette.accent;
      case ControlId.aimStick:
      case ControlId.fire:
        return K2Palette.accentWarm;
      case ControlId.dash:
        return K2Palette.accentGreen;
      case ControlId.moveLeft:
      case ControlId.moveRight:
        return const Color(0xFF7DA2FF);
      case ControlId.pause:
        return K2Palette.textDim;
    }
  }

  IconData _iconFor(ControlId id) {
    switch (id) {
      case ControlId.moveStick:
      case ControlId.aimStick:
        return Icons.control_camera_rounded;
      case ControlId.jump:
        return Icons.keyboard_double_arrow_up_rounded;
      case ControlId.dash:
        return Icons.fast_forward_rounded;
      case ControlId.fire:
        return Icons.bolt_rounded;
      case ControlId.moveLeft:
        return Icons.chevron_left_rounded;
      case ControlId.moveRight:
        return Icons.chevron_right_rounded;
      case ControlId.pause:
        return Icons.pause_rounded;
    }
  }

  String _labelFor(ControlId id) {
    switch (id) {
      case ControlId.moveStick:
        return 'Move stick';
      case ControlId.aimStick:
        return 'Aim stick';
      case ControlId.moveLeft:
        return 'Move left';
      case ControlId.moveRight:
        return 'Move right';
      case ControlId.jump:
        return 'Jump';
      case ControlId.dash:
        return 'Dash';
      case ControlId.fire:
        return 'Fire';
      case ControlId.pause:
        return 'Pause';
    }
  }

  @override
  Widget build(BuildContext context) {
    final preset = _config.preset;
    final layout = _config.currentLayout;
    final selected = _selected != null && preset.controls.contains(_selected) ? _selected : null;
    final geom = selected == null ? null : layout[selected];

    return Scaffold(
      backgroundColor: K2Palette.bgDeep,
      appBar: AppBar(
        backgroundColor: K2Palette.bgMid,
        foregroundColor: K2Palette.textMain,
        title: const Text(
          'CONTROLS',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2.0),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _config.resetPreset(preset);
              });
              _save();
            },
            child: const Text('RESET LAYOUT', style: TextStyle(color: K2Palette.accent)),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 5,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF0A1226), Color(0xFF142A4A)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: K2Palette.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final w = box.maxWidth;
                      final h = box.maxHeight;
                      final scale = (h / 400.0).clamp(0.55, 1.5).toDouble();
                      return Stack(
                        children: [
                          // Mini ground strip so the preview reads as a game screen.
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 18,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: K2Palette.terrain,
                                border: Border(top: BorderSide(color: K2Palette.terrainTop, width: 2)),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 10,
                            top: 8,
                            child: Text(
                              'DRAG CONTROLS TO MOVE · TAP TO SELECT',
                              style: TextStyle(
                                fontSize: 10,
                                letterSpacing: 1.1,
                                fontWeight: FontWeight.w800,
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                          ),
                          for (final id in preset.controls)
                            if (layout[id] case final g?)
                              Positioned(
                                left: g.x * w - (g.size * scale) / 2,
                                top: g.y * h - (g.size * scale) / 2,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => _selected = id),
                                  onPanStart: (_) => setState(() => _selected = id),
                                  onPanUpdate: (details) {
                                    final current = layout[id]!;
                                    final nx = (current.x + details.delta.dx / w).clamp(0.02, 0.98).toDouble();
                                    final ny = (current.y + details.delta.dy / h).clamp(0.02, 0.98).toDouble();
                                    setState(() {
                                      layout[id] = current.copyWith(x: nx, y: ny);
                                    });
                                  },
                                  onPanEnd: (_) => _save(),
                                  child: Opacity(
                                    opacity: g.opacity < 0.35 ? 0.35 : g.opacity,
                                    child: Container(
                                      width: g.size * scale,
                                      height: g.size * scale,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(
                                          colors: [
                                            _accentFor(id).withValues(alpha: selected == id ? 0.85 : 0.5),
                                            _accentFor(id).withValues(alpha: selected == id ? 0.55 : 0.25),
                                          ],
                                        ),
                                        border: Border.all(
                                          color: selected == id
                                              ? Colors.white
                                              : _accentFor(id).withValues(alpha: 0.9),
                                          width: selected == id ? 3 : 2,
                                        ),
                                        boxShadow: [
                                          if (selected == id)
                                            BoxShadow(
                                              color: _accentFor(id).withValues(alpha: 0.5),
                                              blurRadius: 16,
                                            ),
                                        ],
                                      ),
                                      child: Center(
                                        child: Icon(
                                          _iconFor(id),
                                          color: Colors.white,
                                          size: g.size * scale * 0.38,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _SectionLabel('PRESET'),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final p in ControlPreset.values)
                            ChoiceChip(
                              label: Text(p.label, style: const TextStyle(fontSize: 11)),
                              selected: p == preset,
                              selectedColor: K2Palette.accent.withValues(alpha: 0.28),
                              backgroundColor: K2Palette.panel,
                              side: BorderSide(
                                color: p == preset ? K2Palette.accent : K2Palette.border,
                              ),
                              labelStyle: TextStyle(
                                color: p == preset ? K2Palette.textMain : K2Palette.textDim,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) {
                                setState(() {
                                  _config.preset = p;
                                  _selected = p.controls.first;
                                });
                                _save();
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        preset.description,
                        style: const TextStyle(fontSize: 11, color: K2Palette.textDim),
                      ),
                      const SizedBox(height: 12),
                      Divider(height: 1, color: K2Palette.border),
                      const SizedBox(height: 10),
                      if (selected != null && geom != null) ...[
                        _SectionLabel(_labelFor(selected).toUpperCase()),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const SizedBox(
                              width: 46,
                              child: Text('Size', style: TextStyle(fontSize: 11, color: K2Palette.textDim)),
                            ),
                            Expanded(
                              child: Slider(
                                value: geom.size.clamp(ControlGeom.minSize, ControlGeom.maxSize).toDouble(),
                                min: ControlGeom.minSize,
                                max: ControlGeom.maxSize,
                                activeColor: _accentFor(selected),
                                inactiveColor: Colors.white.withValues(alpha: 0.15),
                                onChanged: (v) {
                                  setState(() {
                                    layout[selected] = geom.copyWith(size: v);
                                  });
                                },
                                onChangeEnd: (_) => _save(),
                              ),
                            ),
                            SizedBox(
                              width: 34,
                              child: Text(
                                geom.size.round().toString(),
                                textAlign: TextAlign.right,
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            const SizedBox(
                              width: 46,
                              child: Text('Opacity', style: TextStyle(fontSize: 11, color: K2Palette.textDim)),
                            ),
                            Expanded(
                              child: Slider(
                                value: geom.opacity.clamp(ControlGeom.minOpacity, 1.0).toDouble(),
                                min: ControlGeom.minOpacity,
                                max: 1.0,
                                activeColor: _accentFor(selected),
                                inactiveColor: Colors.white.withValues(alpha: 0.15),
                                onChanged: (v) {
                                  setState(() {
                                    layout[selected] = geom.copyWith(opacity: v);
                                  });
                                },
                                onChangeEnd: (_) => _save(),
                              ),
                            ),
                            SizedBox(
                              width: 34,
                              child: Text(
                                '${(geom.opacity * 100).round()}%',
                                textAlign: TextAlign.right,
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ] else
                        const Text(
                          'Tap a control to edit its size and opacity. Drag it to move it.',
                          style: TextStyle(fontSize: 11, color: K2Palette.textDim),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        'Every control in the selected preset can be moved, resized and faded. '
                        'Layouts are stored per preset.',
                        style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.4)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.5,
        color: K2Palette.textDim,
      ),
    );
  }
}
