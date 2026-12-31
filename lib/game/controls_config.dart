import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every interactive control the player can customize.
enum ControlId { moveStick, aimStick, moveLeft, moveRight, jump, fire, pause }

/// Input styles. Each preset maps one of the four aim/shoot styles the game supports.
enum ControlPreset {
  twinStick(
    'Twin Sticks',
    'Left stick moves, right stick aims and fires, jump button.',
    {ControlId.moveStick, ControlId.aimStick, ControlId.jump, ControlId.pause},
  ),
  stickFire(
    'Stick + Fire',
    'Left stick moves, fire button shoots with auto-aim, jump button.',
    {ControlId.moveStick, ControlId.jump, ControlId.fire, ControlId.pause},
  ),
  buttonsAuto(
    'Buttons + Auto-aim',
    'Left/right buttons move, fire button shoots with auto-aim.',
    {ControlId.moveLeft, ControlId.moveRight, ControlId.jump, ControlId.fire, ControlId.pause},
  ),
  tapShoot(
    'Stick + Tap',
    'Left stick moves, tap or drag the play field to aim and shoot.',
    {ControlId.moveStick, ControlId.jump, ControlId.pause},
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
      preset: ControlPreset.stickFire,
      layouts: {
        ControlPreset.twinStick: {
          ControlId.moveStick: const ControlGeom(x: 0.15, y: 0.70, size: 156, opacity: 0.45),
          ControlId.aimStick: const ControlGeom(x: 0.85, y: 0.70, size: 156, opacity: 0.45),
          ControlId.jump: const ControlGeom(x: 0.76, y: 0.30, size: 78, opacity: 0.65),
          ControlId.pause: const ControlGeom(x: 0.955, y: 0.11, size: 44, opacity: 0.75),
        },
        ControlPreset.stickFire: {
          ControlId.moveStick: const ControlGeom(x: 0.15, y: 0.70, size: 156, opacity: 0.45),
          ControlId.jump: const ControlGeom(x: 0.88, y: 0.28, size: 80, opacity: 0.65),
          ControlId.fire: const ControlGeom(x: 0.86, y: 0.66, size: 104, opacity: 0.7),
          ControlId.pause: const ControlGeom(x: 0.955, y: 0.11, size: 44, opacity: 0.75),
        },
        ControlPreset.buttonsAuto: {
          ControlId.moveLeft: const ControlGeom(x: 0.08, y: 0.76, size: 86, opacity: 0.55),
          ControlId.moveRight: const ControlGeom(x: 0.24, y: 0.76, size: 86, opacity: 0.55),
          ControlId.jump: const ControlGeom(x: 0.88, y: 0.28, size: 80, opacity: 0.65),
          ControlId.fire: const ControlGeom(x: 0.86, y: 0.66, size: 104, opacity: 0.7),
          ControlId.pause: const ControlGeom(x: 0.955, y: 0.11, size: 44, opacity: 0.75),
        },
        ControlPreset.tapShoot: {
          ControlId.moveStick: const ControlGeom(x: 0.15, y: 0.70, size: 156, opacity: 0.45),
          ControlId.jump: const ControlGeom(x: 0.88, y: 0.64, size: 86, opacity: 0.65),
          ControlId.pause: const ControlGeom(x: 0.955, y: 0.11, size: 44, opacity: 0.75),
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
