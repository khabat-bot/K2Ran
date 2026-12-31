import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'core_layout.dart';

typedef _VersionNative = Uint64 Function();
typedef _VersionDart = int Function();

typedef _InitNative = Int64 Function(
  Pointer<Int64>,
  Size,
  Pointer<Float>,
  Size,
  Int64,
  Int64,
  Float,
  Float,
);
typedef _InitDart = int Function(
  Pointer<Int64>,
  int,
  Pointer<Float>,
  int,
  int,
  int,
  double,
  double,
);

typedef _StepNative = Int64 Function(
  Pointer<Int64>,
  Size,
  Pointer<Float>,
  Size,
  Float,
  Float,
  Float,
  Int64,
  Float,
);
typedef _StepDart = int Function(
  Pointer<Int64>,
  int,
  Pointer<Float>,
  int,
  double,
  double,
  double,
  int,
  double,
);

typedef _TrapCodeNative = Uint32 Function();
typedef _TrapCodeDart = int Function();

/// One simulation world. The Dart side owns the two native buffers; Blood
/// reads and writes them in place, and the renderer reads the same memory.
class CoreWorld {
  CoreWorld._(this._ints, this._floats, this._initFn, this._stepFn, this._trapFn)
      : ints = _ints.asTypedList(CoreLayout.intsLen),
        floats = _floats.asTypedList(CoreLayout.floatsLen);

  final Pointer<Int64> _ints;
  final Pointer<Float> _floats;
  final _InitDart _initFn;
  final _StepDart _stepFn;
  final _TrapCodeDart? _trapFn;

  final Int64List ints;
  final Float32List floats;

  bool _disposed = false;

  static DynamicLibrary? _cachedLibrary;

  static DynamicLibrary _openLibrary() {
    final cached = _cachedLibrary;
    if (cached != null) return cached;
    final DynamicLibrary lib;
    if (Platform.isAndroid) {
      lib = DynamicLibrary.open('libk2ran_core.so');
    } else if (Platform.isIOS || Platform.isMacOS) {
      // The Blood static library is linked into the app binary.
      lib = DynamicLibrary.process();
    } else if (Platform.isLinux) {
      lib = DynamicLibrary.open('libk2ran_core.so');
    } else if (Platform.isWindows) {
      lib = DynamicLibrary.open('k2ran_core.dll');
    } else {
      throw UnsupportedError('K2Ran core is not built for this platform yet.');
    }
    _cachedLibrary = lib;
    return lib;
  }

  static CoreWorld create() {
    final lib = _openLibrary();
    final version = lib
        .lookup<NativeFunction<_VersionNative>>('k2ran_version')
        .asFunction<_VersionDart>();
    final ver = version();
    if (ver != CoreLayout.abiVersion) {
      throw StateError(
        'K2Ran core ABI mismatch: app expects ${CoreLayout.abiVersion}, library reports $ver.',
      );
    }
    final initFn = lib
        .lookup<NativeFunction<_InitNative>>('k2ran_init')
        .asFunction<_InitDart>();
    final stepFn = lib
        .lookup<NativeFunction<_StepNative>>('k2ran_step')
        .asFunction<_StepDart>();
    _TrapCodeDart? trapFn;
    try {
      trapFn = lib
          .lookup<NativeFunction<_TrapCodeNative>>('blood_last_trap_code')
          .asFunction<_TrapCodeDart>();
    } catch (_) {
      trapFn = null;
    }
    final ints = calloc<Int64>(CoreLayout.intsLen);
    final floats = calloc<Float>(CoreLayout.floatsLen);
    return CoreWorld._(ints, floats, initFn, stepFn, trapFn);
  }

  void _checkTrap() {
    final code = _trapFn?.call() ?? 0;
    if (code != 0) {
      throw StateError('K2Ran core trapped (code $code).');
    }
  }

  /// Generates the level for [roomIndex] from [seed]. Deterministic.
  /// [width] and [height] are the logical viewport dimensions.
  void init({
    required int seed,
    required int roomIndex,
    required double width,
    required double height,
  }) {
    _ensureAlive();
    final status = _initFn(
      _ints,
      CoreLayout.intsLen,
      _floats,
      CoreLayout.floatsLen,
      seed,
      roomIndex,
      width,
      height,
    );
    _checkTrap();
    if (status != 0) {
      throw StateError('K2Ran core init failed ($status).');
    }
  }

  /// Advances the simulation by [dt] seconds.
  void step({
    required double moveX,
    required double aimX,
    required double aimY,
    required bool jumpHeld,
    required bool fireHeld,
    required bool dashHeld,
    required double dt,
  }) {
    _ensureAlive();
    var buttons = 0;
    if (jumpHeld) buttons |= 1;
    if (fireHeld) buttons |= 2;
    if (dashHeld) buttons |= 4;
    final status = _stepFn(
      _ints,
      CoreLayout.intsLen,
      _floats,
      CoreLayout.floatsLen,
      moveX,
      aimX,
      aimY,
      buttons,
      dt,
    );
    _checkTrap();
    if (status != 0) {
      throw StateError('K2Ran core step failed ($status).');
    }
  }

  int get roomIndex => ints[CoreLayout.piRoom];
  int get events => ints[CoreLayout.piEvents];
  int get enemyCount => ints[CoreLayout.piEnemies];
  int get bulletCount => ints[CoreLayout.piBullets];
  int get killCount => ints[CoreLayout.piKills];
  int get platformCount => ints[CoreLayout.piPlatforms];
  bool get gateOpen => ints[CoreLayout.piGateOpen] != 0;
  bool get dead => ints[CoreLayout.piDead] != 0;
  double get hp => floats[CoreLayout.pfHp];
  double get maxHp => floats[CoreLayout.pfMaxHp];
  double get playerX => floats[CoreLayout.pfX];
  double get playerY => floats[CoreLayout.pfY];
  double get roomW => floats[CoreLayout.pfRoomW];
  double get roomH => floats[CoreLayout.pfRoomH];
  double get camX => floats[CoreLayout.pfCamX];
  double get viewW => floats[CoreLayout.pfViewW];
  double get viewH => floats[CoreLayout.pfViewH];

  void _ensureAlive() {
    if (_disposed) throw StateError('CoreWorld was disposed.');
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    calloc.free(_ints);
    calloc.free(_floats);
  }
}
