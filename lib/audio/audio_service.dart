import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/core_layout.dart';

/// Thin bridge to the native sound engine (preloaded AVAudioPlayer pools on
/// iOS, injected by tool/prepare_ios.sh). Calls are fire-and-forget and every
/// failure is swallowed so a missing channel (e.g. older manual builds) just
/// means silence, never a crash. Rapid repeated sounds are throttled so the
/// mix stays clean and the channel is not spammed during heavy fights.
class AudioService {
  AudioService._();

  static final AudioService instance = AudioService._();

  static const _prefKey = 'k2ran.sound.v1';
  static const MethodChannel _channel = MethodChannel('k2ran/audio');

  SharedPreferences? _prefs;
  bool _enabled = true;
  final Map<String, DateTime> _lastPlayed = {};

  bool get enabled => _enabled;

  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    _enabled = prefs.getBool(_prefKey) ?? true;
    try {
      await _channel.invokeMethod<void>('warmup');
    } catch (_) {
      // No native channel on this platform/build; game stays silent.
    }
  }

  Future<void> startMusic() async {
    if (_enabled) _musicCall(true);
  }

  Future<void> toggle() async {
    await setEnabled(!_enabled);
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    await _prefs?.setBool(_prefKey, value);
    _musicCall(value);
  }

  void _musicCall(bool on) {
    _invoke('music', {'on': on});
  }

  void _invoke(String method, Map<String, Object?> args) {
    try {
      _channel.invokeMethod<void>(method, args).catchError((Object _) {});
    } catch (_) {
      // Missing plugin/channel: ignore.
    }
  }

  void _play(String name, double volume) {
    if (!_enabled) return;
    _invoke('play', {'name': name, 'volume': volume});
  }

  void _playThrottled(String key, int minMs, String name, double volume) {
    if (!_enabled) return;
    final now = DateTime.now();
    final last = _lastPlayed[key];
    if (last != null && now.difference(last).inMilliseconds < minMs) return;
    _lastPlayed[key] = now;
    _play(name, volume);
  }

  void playClick() => _play('click', 0.4);

  void onEvents(int events) {
    if (events == 0) return;
    if ((events & CoreLayout.evJump) != 0) _play('jump', 0.42);
    if ((events & CoreLayout.evDoubleJump) != 0) _play('double_jump', 0.42);
    if ((events & CoreLayout.evDash) != 0) _play('dash', 0.45);
    if ((events & CoreLayout.evShoot) != 0) _playThrottled('shoot', 78, 'shoot', 0.32);
    if ((events & CoreLayout.evHit) != 0) _playThrottled('hit', 48, 'hit', 0.24);
    if ((events & CoreLayout.evKill) != 0) _playThrottled('kill', 48, 'kill', 0.34);
    if ((events & CoreLayout.evHurt) != 0) _play('hurt', 0.5);
    if ((events & CoreLayout.evLand) != 0) _playThrottled('land', 140, 'land', 0.3);
    if ((events & CoreLayout.evGate) != 0) _play('gate', 0.45);
    if ((events & CoreLayout.evRoom) != 0) _play('room', 0.45);
    if ((events & CoreLayout.evDeath) != 0) _play('death', 0.5);
  }
}
