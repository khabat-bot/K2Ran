import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/core_layout.dart';

/// Tiny pooled sound player for the synthesized SFX and the looping track.
/// Every call is guarded: missing audio hardware or a failed plugin call never
/// stops the game.
class AudioService {
  AudioService._();

  static final AudioService instance = AudioService._();

  static const _prefKey = 'k2ran.sound.v1';

  SharedPreferences? _prefs;
  bool _enabled = true;
  bool _ready = false;
  final List<AudioPlayer> _pool = [];
  int _next = 0;
  AudioPlayer? _shootPlayer;
  AudioPlayer? _music;
  DateTime _lastShot = DateTime.fromMillisecondsSinceEpoch(0);

  bool get enabled => _enabled;

  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    _enabled = prefs.getBool(_prefKey) ?? true;
    if (_ready) return;
    try {
      for (var i = 0; i < 6; i++) {
        final p = AudioPlayer();
        await p.setReleaseMode(ReleaseMode.stop);
        _pool.add(p);
      }
      _shootPlayer = AudioPlayer();
      await _shootPlayer!.setReleaseMode(ReleaseMode.stop);
      _music = AudioPlayer();
      await _music!.setReleaseMode(ReleaseMode.loop);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  Future<void> startMusic() async {
    if (!_ready || !_enabled || _music == null) return;
    try {
      await _music!.play(AssetSource('sfx/music.wav'), volume: 0.20);
    } catch (_) {
      // Music is optional polish; ignore failures.
    }
  }

  Future<void> toggle() async {
    await setEnabled(!_enabled);
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    await _prefs?.setBool(_prefKey, value);
    if (_music != null) {
      try {
        if (value) {
          await _music!.play(AssetSource('sfx/music.wav'), volume: 0.20);
        } else {
          await _music!.stop();
        }
      } catch (_) {
        // ignore
      }
    }
  }

  void _play(String file, double volume) {
    if (!_ready || !_enabled || _pool.isEmpty) return;
    final player = _pool[_next % _pool.length];
    _next++;
    try {
      player.stop();
      player.play(AssetSource('sfx/$file'), volume: volume);
    } catch (_) {
      // ignore
    }
  }

  void playClick() => _play('click.wav', 0.45);

  void onEvents(int events) {
    if (events == 0) return;
    if ((events & CoreLayout.evJump) != 0) _play('jump.wav', 0.45);
    if ((events & CoreLayout.evDoubleJump) != 0) _play('double_jump.wav', 0.45);
    if ((events & CoreLayout.evDash) != 0) _play('dash.wav', 0.5);
    if ((events & CoreLayout.evShoot) != 0) _playShoot();
    if ((events & CoreLayout.evHit) != 0) _play('hit.wav', 0.32);
    if ((events & CoreLayout.evKill) != 0) _play('kill.wav', 0.45);
    if ((events & CoreLayout.evHurt) != 0) _play('hurt.wav', 0.55);
    if ((events & CoreLayout.evLand) != 0) _play('land.wav', 0.4);
    if ((events & CoreLayout.evGate) != 0) _play('gate.wav', 0.55);
    if ((events & CoreLayout.evRoom) != 0) _play('room.wav', 0.55);
    if ((events & CoreLayout.evDeath) != 0) _play('death.wav', 0.6);
  }

  void _playShoot() {
    if (!_ready || !_enabled || _shootPlayer == null) return;
    final now = DateTime.now();
    if (now.difference(_lastShot).inMilliseconds < 62) return;
    _lastShot = now;
    try {
      _shootPlayer!.stop();
      _shootPlayer!.play(AssetSource('sfx/shoot.wav'), volume: 0.42);
    } catch (_) {
      // ignore
    }
  }
}
