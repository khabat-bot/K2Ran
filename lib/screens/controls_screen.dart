import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/controls_config.dart';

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
        return const Color(0xFF4DE1FF);
      case ControlId.aimStick:
      case ControlId.fire:
        return const Color(0xFFFF8A3D);
      case ControlId.moveLeft:
      case ControlId.moveRight:
        return const Color(0xFF7DA2FF);
      case ControlId.pause:
        return const Color(0xFFB9C7E6);
    }
  }

  IconData _iconFor(ControlId id) {
    switch (id) {
      case ControlId.moveStick:
      case ControlId.aimStick:
        return Icons.control_camera;
      case ControlId.jump:
        return Icons.keyboard_double_arrow_up;
      case ControlId.fire:
        return Icons.bolt;
      case ControlId.moveLeft:
        return Icons.chevron_left;
      case ControlId.moveRight:
        return Icons.chevron_right;
      case ControlId.pause:
        return Icons.pause;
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
      backgroundColor: const Color(0xFF070B18),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1B36),
        title: const Text('CONTROLS'),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _config.resetPreset(preset);
              });
              _save();
            },
            child: const Text('RESET LAYOUT'),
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
                    color: const Color(0xFF101A30),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final w = box.maxWidth;
                      final h = box.maxHeight;
                      final scale = (h / 400.0).clamp(0.55, 1.5).toDouble();
                      return Stack(
                        children: [
                          Positioned(
                            left: 10,
                            top: 8,
                            child: Text(
                              'DRAG CONTROLS TO MOVE · TAP TO SELECT',
                              style: TextStyle(
                                fontSize: 10,
                                letterSpacing: 1.1,
                                fontWeight: FontWeight.w700,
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
                                        color: _accentFor(id).withValues(
                                          alpha: selected == id ? 0.75 : 0.4,
                                        ),
                                        border: Border.all(
                                          color: selected == id
                                              ? Colors.white
                                              : _accentFor(id).withValues(alpha: 0.9),
                                          width: selected == id ? 3 : 2,
                                        ),
                                      ),
                                      child: Center(
                                        child: Icon(
                                          _iconFor(id),
                                          color: Colors.white,
                                          size: g.size * scale * 0.36,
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
                      const Text(
                        'PRESET',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                          color: Color(0xFFB9C7E6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final p in ControlPreset.values)
                            ChoiceChip(
                              label: Text(p.label, style: const TextStyle(fontSize: 11)),
                              selected: p == preset,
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
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      if (selected != null && geom != null) ...[
                        Text(
                          _labelFor(selected).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                            color: Color(0xFFB9C7E6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const SizedBox(
                              width: 46,
                              child: Text('Size', style: TextStyle(fontSize: 11)),
                            ),
                            Expanded(
                              child: Slider(
                                value: geom.size.clamp(ControlGeom.minSize, ControlGeom.maxSize).toDouble(),
                                min: ControlGeom.minSize,
                                max: ControlGeom.maxSize,
                                activeColor: _accentFor(selected),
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
                              child: Text('Opacity', style: TextStyle(fontSize: 11)),
                            ),
                            Expanded(
                              child: Slider(
                                value: geom.opacity.clamp(ControlGeom.minOpacity, 1.0).toDouble(),
                                min: ControlGeom.minOpacity,
                                max: 1.0,
                                activeColor: _accentFor(selected),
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
                          style: TextStyle(fontSize: 11),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        'Every control in the selected preset can be moved, resized and faded. '
                        'Layouts are stored per preset.',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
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
