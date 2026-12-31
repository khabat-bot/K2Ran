import 'package:flutter_test/flutter_test.dart';
import 'package:k2ran/game/controls_config.dart';
import 'package:k2ran/services/save_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('shared save round trip, room checkpoint and permadeath wipe', () async {
    final prefs = await SharedPreferences.getInstance();
    final repo = SaveRepository(prefs);
    expect(repo.loadRun(), isNull);

    final run = await repo.startNewRun();
    expect(run.roomIndex, 0);
    expect(run.seed, greaterThan(0));

    await repo.advanceRoom(run.seed, 3);
    final loaded = repo.loadRun();
    expect(loaded, isNotNull);
    expect(loaded!.seed, run.seed);
    expect(loaded.roomIndex, 3);

    await repo.wipeRun();
    expect(repo.loadRun(), isNull);
  });

  test('controls presets and per-control geometry round trip', () async {
    final prefs = await SharedPreferences.getInstance();
    final config = ControlsConfig.defaults();
    config.preset = ControlPreset.twinStick;
    config.layouts[ControlPreset.twinStick]![ControlId.jump] = const ControlGeom(
      x: 0.31,
      y: 0.42,
      size: 99,
      opacity: 0.5,
    );
    await config.saveTo(prefs);

    final loaded = ControlsConfig.loadFrom(prefs);
    expect(loaded.preset, ControlPreset.twinStick);
    final jump = loaded.layouts[ControlPreset.twinStick]![ControlId.jump]!;
    expect(jump.x, closeTo(0.31, 1e-9));
    expect(jump.y, closeTo(0.42, 1e-9));
    expect(jump.size, 99.0);
    expect(jump.opacity, 0.5);
    expect(loaded.layouts[ControlPreset.twinStick]!.containsKey(ControlId.aimStick), isTrue);
  });

  test('every preset includes pause, dash and exposes its aim style', () {
    for (final preset in ControlPreset.values) {
      expect(preset.controls.contains(ControlId.pause), isTrue);
      expect(preset.controls.contains(ControlId.dash), isTrue);
      final config = ControlsConfig.defaults();
      expect(config.layouts[preset]!.keys, unorderedEquals(preset.controls));
    }
    expect(ControlPreset.twinStick.usesAimStick, isTrue);
    expect(ControlPreset.stickFire.usesFireButton, isTrue);
    expect(ControlPreset.buttonsAuto.usesMoveButtons, isTrue);
    expect(ControlPreset.tapShoot.usesTapShoot, isTrue);
  });
}
