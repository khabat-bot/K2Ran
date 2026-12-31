import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every interactive control the player can customize.
enum ControlId { moveStick, aimStick, moveLeft, moveRight, jump, dash, fire, pause }

/// Input styles. Each preset maps one of the four aim/shoot styles the game supports.
enum ControlPreset {
  buttonsAuto(
    'Buttons + Auto-aim',
    'Left/right buttons move, fire shoots with auto-aim; jump, dash and fire sit in a right-thumb cluster.',
    {
      ControlId.moveLeft,
      ControlId.moveRight,
      ControlId.jump,
      ControlId.dash,
      ControlId.fire,
      ControlId.pause,
    },
  ),
  stickFire(
    'Stick + Fire',
    'Left stick moves, fire button shoots with auto-aim; jump and dash on the right.',
    {ControlId.moveStick, ControlId.jump, ControlId.dash, ControlId.fire, ControlId.pause},
  ),
  twinStick(
    'Twin Sticks',
    'Move stick plus aim stick (aim and fire while held), with jump and dash buttons.',
    {ControlId.moveStick, ControlId.aimStick, ControlId.jump, ControlId.dash, ControlId.pause},
  ),
  tapShoot(
    'Stick + Tap',
    'Move stick and tap or drag the level to aim and shoot; jump and dash buttons.',
    {ControlId.moveStick, ControlId.jump, ControlId.dash, ControlId.pause},
  );

  const ControlPreset(this.label, this.description, this.controls);
  final String label;
  final String description;
  final Set<ControlId> controls;

  bool get usesMoveStick => controls.contains(ControlId.moveStick);
  bool get usesMoveButtons =>
      controls.contains(ControlId.moveLeft) || controls.contains(ControlId.moveRight);
  bool get usesAimStick => controls.contains(ControlId.aimStick);
  bool get usesFireButton => controls.contains(ControlId.fire);
  bool get usesTapShoot => this == ControlPreset.tapShoot;
}

class ControlGeom {
  const ControlGeom({
    required this.x,
    required this.y,
    required this.size,
    required this.opacity,
  });

  /// Normalized screen position of the control center (0..1).
  final double x;
  final double y;

  /// Diameter in logical pixels.
  final double size;
  final double opacity;

  ControlGeom copyWith({double? x, double? y, double? size, double? opacity}) {
    return ControlGeom(
      x: x ?? this.x,
      y: y ?? this.y,
      size: size ?? this.size,
      opacity: opacity ?? this.opacity,
    );
  }

  Map<String, dynamic> toJson() => {'x': x, 'y': y, 'size': size, 'opacity': opacity};

  static ControlGeom? fromJson(dynamic value) {
    if (value is! Map) return null;
    final x = (value['x'] as num?)?.toDouble();
    final y = (value['y'] as num?)?.toDouble();
    final size = (value['size'] as num?)?.toDouble();
    final opacity = (value['opacity'] as num?)?.toDouble();
    if (x == null || y == null || size == null || opacity == null) return null;
    return ControlGeom(
      x: x.clamp(0.0, 1.0).toDouble(),
      y: y.clamp(0.0, 1.0).toDouble(),
      size: size.clamp(minSize, maxSize).toDouble(),
      opacity: opacity.clamp(minOpacity, 1.0).toDouble(),
    );
  }

  static const double minSize = 44.0;
  static const double maxSize = 220.0;
  static const double minOpacity = 0.15;
}

class ControlsConfig {
  ControlsConfig({required this.preset, required this.layouts});

  ControlPreset preset;
  final Map<ControlPreset, Map<ControlId, ControlGeom>> layouts;

  static const _key = 'k2ran.controls.v1';

  Map<ControlId, ControlGeom> get currentLayout => layouts[preset]!;

  static ControlsConfig defaults() {
    return ControlsConfig(
      preset: ControlPreset.buttonsAuto,
      layouts: {
        ControlPreset.buttonsAuto: {
          ControlId.moveLeft: const ControlGeom(x: 0.075, y: 0.76, size: 94, opacity: 0.55),
          ControlId.moveRight: const ControlGeom(x: 0.225, y: 0.76, size: 94, opacity: 0.55),
          ControlId.jump: const ControlGeom(x: 0.71, y: 0.42, size: 84, opacity: 0.70),
          ControlId.dash: const ControlGeom(x: 0.855, y: 0.30, size: 68, opacity: 0.65),
          ControlId.fire: const ControlGeom(x: 0.865, y: 0.66, size: 98, opacity: 0.72),
          ControlId.pause: const ControlGeom(x: 0.955, y: 0.12, size: 42, opacity: 0.75),
        },
        ControlPreset.stickFire: {
          ControlId.moveStick: const ControlGeom(x: 0.155, y: 0.68, size: 136, opacity: 0.50),
          ControlId.jump: const ControlGeom(x: 0.70, y: 0.42, size: 84, opacity: 0.70),
          ControlId.dash: const ControlGeom(x: 0.855, y: 0.30, size: 68, opacity: 0.65),
          ControlId.fire: const ControlGeom(x: 0.865, y: 0.66, size: 98, opacity: 0.72),
          ControlId.pause: const ControlGeom(x: 0.955, y: 0.12, size: 42, opacity: 0.75),
        },
        ControlPreset.twinStick: {
          ControlId.moveStick: const ControlGeom(x: 0.155, y: 0.68, size: 132, opacity: 0.50),
          ControlId.aimStick: const ControlGeom(x: 0.855, y: 0.70, size: 122, opacity: 0.50),
          ControlId.jump: const ControlGeom(x: 0.70, y: 0.42, size: 82, opacity: 0.70),
          ControlId.dash: const ControlGeom(x: 0.855, y: 0.31, size: 66, opacity: 0.65),
          ControlId.pause: const ControlGeom(x: 0.955, y: 0.12, size: 42, opacity: 0.75),
        },
        ControlPreset.tapShoot: {
          ControlId.moveStick: const ControlGeom(x: 0.155, y: 0.68, size: 136, opacity: 0.50),
          ControlId.jump: const ControlGeom(x: 0.865, y: 0.68, size: 86, opacity: 0.70),
          ControlId.dash: const ControlGeom(x: 0.71, y: 0.78, size: 68, opacity: 0.65),
          ControlId.pause: const ControlGeom(x: 0.955, y: 0.12, size: 42, opacity: 0.75),
        },
      },
    );
  }

  static ControlsConfig loadFrom(SharedPreferences prefs) {
    final config = defaults();
    final raw = prefs.getString(_key);
    if (raw == null) return config;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return config;
      final presetName = data['preset'];
      if (presetName is String) {
        final found = ControlPreset.values.where((p) => p.name == presetName);
        if (found.isNotEmpty) config.preset = found.first;
      }
      final layouts = data['layouts'];
      if (layouts is Map) {
        for (final preset in ControlPreset.values) {
          final saved = layouts[preset.name];
          if (saved is! Map) continue;
          for (final id in preset.controls) {
            final geom = ControlGeom.fromJson(saved[id.name]);
            if (geom != null) config.layouts[preset]![id] = geom;
          }
        }
      }
    } catch (_) {
      // Corrupt settings fall back to defaults.
    }
    return config;
  }

  Future<void> saveTo(SharedPreferences prefs) async {
    final data = {
      'preset': preset.name,
      'layouts': {
        for (final entry in layouts.entries)
          entry.key.name: {
            for (final control in entry.value.entries) control.key.name: control.value.toJson(),
          },
      },
    };
    await prefs.setString(_key, jsonEncode(data));
  }

  void resetPreset(ControlPreset which) {
    final defaultsFor = defaults().layouts[which]!;
    layouts[which] = Map<ControlId, ControlGeom>.from(defaultsFor);
  }
}

/// Shared snapshot of the current control layout, rebuilt only when settings change.
class ControlsScope extends InheritedWidget {
  const ControlsScope({super.key, required this.config, required super.child});

  final ControlsConfig config;

  static ControlsConfig of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ControlsScope>();
    assert(scope != null, 'ControlsScope missing');
    return scope!.config;
  }

  @override
  bool updateShouldNotify(ControlsScope oldWidget) => oldWidget.config != config;
}
