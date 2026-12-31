import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// The single shared run save. Single player and co-op both read and write this
/// one record: the run seed and the current unlocked room. Losing a run wipes it.
class RunSave {
  const RunSave({required this.seed, required this.roomIndex});

  final int seed;
  final int roomIndex;

  Map<String, dynamic> toJson() => {'seed': seed, 'roomIndex': roomIndex};

  static RunSave? fromJson(dynamic value) {
    if (value is! Map) return null;
    final seed = value['seed'];
    final room = value['roomIndex'];
    if (seed is! int || room is! int) return null;
    return RunSave(seed: seed, roomIndex: room < 0 ? 0 : room);
  }
}

class SaveRepository {
  SaveRepository(this._prefs);

  static const _keyRun = 'k2ran.run.v1';

  final SharedPreferences _prefs;

  RunSave? loadRun() {
    final raw = _prefs.getString(_keyRun);
    if (raw == null) return null;
    try {
      return RunSave.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveRun(RunSave run) async {
    await _prefs.setString(_keyRun, jsonEncode(run.toJson()));
  }

  /// Saves a checkpoint in the new unlocked room.
  Future<void> advanceRoom(int seed, int roomIndex) async {
    await saveRun(RunSave(seed: seed, roomIndex: roomIndex));
  }

  /// Full reset: wipes the previous run and starts a fresh one at room 0.
  Future<RunSave> startNewRun() async {
    final rng = Random();
    final seed = rng.nextInt(2147483646) + 1;
    final run = RunSave(seed: seed, roomIndex: 0);
    await saveRun(run);
    return run;
  }

  /// Permadeath: the run is gone.
  Future<void> wipeRun() async {
    await _prefs.remove(_keyRun);
  }
}
