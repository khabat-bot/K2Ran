import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/audio_service.dart';
import '../game/controls_config.dart';
import '../ui/palette.dart';
import '../ui/pixel_ui.dart';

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

  Color _colorFor(ControlId id) {
    switch (id) {
      case ControlId.fire:
        return K2Palette.vermilion;
      case ControlId.dash:
        return K2Palette.teal;
      case ControlId.aimStick:
        return K2Palette.ochre;
      case ControlId.moveStick:
      case ControlId.jump:
      case ControlId.moveLeft:
      case ControlId.moveRight:
      case ControlId.pause:
        return K2Palette.bone;
    }
  }

  String _shortLabel(ControlId id) {
    switch (id) {
      case ControlId.moveStick:
        return 'MOVE';
      case ControlId.aimStick:
        return 'AIM';
      case ControlId.moveLeft:
        return '<';
      case ControlId.moveRight:
        return '>';
      case ControlId.jump:
        return 'JUMP';
      case ControlId.dash:
        return 'DASH';
      case ControlId.fire:
        return 'FIRE';
      case ControlId.pause:
        return 'II';
    }
  }

  String _labelFor(ControlId id) {
    switch (id) {
      case ControlId.moveStick:
        return 'MOVE STICK';
      case ControlId.aimStick:
        return 'AIM STICK';
      case ControlId.moveLeft:
        return 'MOVE LEFT';
      case ControlId.moveRight:
        return 'MOVE RIGHT';
      case ControlId.jump:
        return 'JUMP';
      case ControlId.dash:
        return 'DASH';
      case ControlId.fire:
        return 'FIRE';
      case ControlId.pause:
        return 'PAUSE';
    }
  }

  @override
  Widget build(BuildContext context) {
    final preset = _config.preset;
    final layout = _config.currentLayout;
    final selected = _selected != null && preset.controls.contains(_selected) ? _selected : null;
    final geom = selected == null ? null : layout[selected];

    return Scaffold(
      backgroundColor: K2Palette.ink,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar.
            Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: const BoxDecoration(
                color: K2Palette.ink2,
                border: Border(bottom: BorderSide(color: K2Palette.bone, width: 3)),
              ),
              child: Row(
                children: [
                  PixelButton(
                    label: '< BACK',
                    tone: PixelTone.ghost,
                    height: 34,
                    fontSize: 10,
                    onPressed: () {
                      AudioService.instance.playClick();
                      Navigator.of(context).pop();
                    },
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'CONTROLS',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: K2Palette.bone),
                      ),
                    ),
                  ),
                  PixelButton(
                    label: 'RESET',
                    tone: PixelTone.ghost,
                    height: 34,
                    fontSize: 10,
                    onPressed: () {
                      AudioService.instance.playClick();
                      setState(() {
                        _config.resetPreset(preset);
                      });
                      _save();
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Live preview built from the same geometry as the in-game pad.
                    Expanded(
                      flex: 5,
                      child: Container(
                        decoration: BoxDecoration(
                          color: K2Palette.ink,
                          border: Border.all(color: K2Palette.bone, width: 3),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final w = box.maxWidth;
                            final h = box.maxHeight;
                            final scale = (h / 400.0).clamp(0.55, 1.5).toDouble();
                            return Stack(
                              children: [
                                // Mini level backdrop: ground slab, small player sprite.
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  height: 22,
                                  child: ColoredBox(color: K2Palette.ink3),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 22,
                                  height: 4,
                                  child: ColoredBox(color: K2Palette.bone),
                                ),
                                Positioned(
                                  left: w * 0.46,
                                  bottom: 26,
                                  child: Container(
                                    width: 22,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: K2Palette.bone,
                                      border: Border.all(color: K2Palette.ink, width: 3),
                                    ),
                                    child: Align(
                                      alignment: Alignment.topRight,
                                      child: Container(
                                        width: 6,
                                        height: 5,
                                        margin: const EdgeInsets.all(3),
                                        color: K2Palette.ink,
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 10,
                                  top: 8,
                                  child: Text(
                                    'DRAG TO MOVE  ·  TAP TO SELECT',
                                    style: TextStyle(
                                      fontSize: 8,
                                      letterSpacing: 0.5,
                                      color: K2Palette.boneDim.withValues(alpha: 0.9),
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
                                          opacity: g.opacity < 0.4 ? 0.4 : g.opacity,
                                          child: _PreviewPad(
                                            id: id,
                                            diameter: g.size * scale,
                                            color: _colorFor(id),
                                            label: _shortLabel(id),
                                            selected: selected == id,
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
                    // Settings column.
                    Expanded(
                      flex: 3,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('PRESET'),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final p in ControlPreset.values)
                                  _PresetTab(
                                    text: p.label.toUpperCase(),
                                    active: p == preset,
                                    onTap: () {
                                      AudioService.instance.playClick();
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
                              style: const TextStyle(fontSize: 8, color: K2Palette.boneDim, height: 1.5),
                            ),
                            const SizedBox(height: 10),
                            Container(height: 2, color: K2Palette.ink4),
                            const SizedBox(height: 10),
                            if (selected != null && geom != null) ...[
                              _Label(_labelFor(selected)),
                              const SizedBox(height: 4),
                              _SliderRow(
                                label: 'SIZE',
                                value: geom.size.clamp(ControlGeom.minSize, ControlGeom.maxSize).toDouble(),
                                min: ControlGeom.minSize,
                                max: ControlGeom.maxSize,
                                display: geom.size.round().toString(),
                                onChanged: (v) {
                                  setState(() {
                                    layout[selected] = geom.copyWith(size: v);
                                  });
                                },
                                onChangeEnd: (_) => _save(),
                              ),
                              _SliderRow(
                                label: 'OPACITY',
                                value: geom.opacity.clamp(ControlGeom.minOpacity, 1.0).toDouble(),
                                min: ControlGeom.minOpacity,
                                max: 1.0,
                                display: '${(geom.opacity * 100).round()}%',
                                onChanged: (v) {
                                  setState(() {
                                    layout[selected] = geom.copyWith(opacity: v);
                                  });
                                },
                                onChangeEnd: (_) => _save(),
                              ),
                            ] else
                              const Text(
                                'TAP A CONTROL TO EDIT IT.',
                                style: TextStyle(fontSize: 8, color: K2Palette.boneDim),
                              ),
                            const SizedBox(height: 8),
                            const Text(
                              'EVERY CONTROL IN A PRESET CAN BE MOVED, RESIZED AND FADED. LAYOUTS ARE SAVED PER PRESET.',
                              style: TextStyle(fontSize: 7, color: K2Palette.boneDim, height: 1.6),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: K2Palette.boneDim,
      ),
    );
  }
}

class _PresetTab extends StatelessWidget {
  const _PresetTab({required this.text, required this.active, required this.onTap});

  final String text;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: active ? K2Palette.vermilion : K2Palette.ink2,
          border: Border.all(color: active ? K2Palette.ink : K2Palette.bone, width: 2),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 8,
            fontWeight: FontWeight.w700,
            color: active ? K2Palette.bone : K2Palette.boneDim,
          ),
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 62,
          child: Text(
            label,
            style: const TextStyle(fontSize: 8, color: K2Palette.boneDim),
          ),
        ),
        Expanded(
          child: PixelSliderTheme(
            child: Slider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(
            display,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 8, color: K2Palette.bone),
          ),
        ),
      ],
    );
  }
}

class _PreviewPad extends StatelessWidget {
  const _PreviewPad({
    required this.id,
    required this.diameter,
    required this.color,
    required this.label,
    required this.selected,
  });

  final ControlId id;
  final double diameter;
  final Color color;
  final String label;
  final bool selected;

  bool get _isStick => id == ControlId.moveStick || id == ControlId.aimStick;

  @override
  Widget build(BuildContext context) {
    final border = selected ? K2Palette.ochre : K2Palette.bone;
    final child = Center(
      child: Text(
        label,
        style: TextStyle(
          fontSize: (diameter * 0.18).clamp(7.0, 12.0).toDouble(),
          fontWeight: FontWeight.w700,
          color: color == K2Palette.bone ? K2Palette.ink : K2Palette.bone,
        ),
      ),
    );
    if (_isStick) {
      return Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: K2Palette.ink.withValues(alpha: 0.65),
          border: Border.all(color: border, width: selected ? 4 : 3),
        ),
        child: Center(
          child: Container(
            width: diameter * 0.38,
            height: diameter * 0.38,
            decoration: BoxDecoration(
              color: color,
              border: Border.all(color: K2Palette.ink, width: 2),
            ),
          ),
        ),
      );
    }
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: selected ? K2Palette.ochre : K2Palette.ink, width: selected ? 4 : 3),
      ),
      child: child,
    );
  }
}
