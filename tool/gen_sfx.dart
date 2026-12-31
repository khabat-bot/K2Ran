// Synthesizes every sound effect and the looping music track into assets/sfx/.
// Run before a build: `dart tool/gen_sfx.dart` (CI runs it too).
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const int sfxRate = 22050;
const int musicRate = 22050;

void main() {
  final dir = Directory('assets/sfx');
  dir.createSync(recursive: true);

  _write('jump.wav', _oneShot(0.13, (b) {
    _tone(b, sfxRate, 0.0, 0.13, 300, 640, Wave.square, 0.22, 0.55);
    _tone(b, sfxRate, 0.0, 0.13, 300, 640, Wave.triangle, 0.14, 0.55);
  }, sfxRate));
  _write('double_jump.wav', _oneShot(0.14, (b) {
    _tone(b, sfxRate, 0.0, 0.14, 520, 980, Wave.triangle, 0.26, 0.55);
    _tone(b, sfxRate, 0.0, 0.14, 520, 980, Wave.square, 0.08, 0.55);
  }, sfxRate));
  _write('dash.wav', _oneShot(0.18, (b) {
    _tone(b, sfxRate, 0.0, 0.18, 900, 160, Wave.noise, 0.20, 0.35);
    _tone(b, sfxRate, 0.0, 0.18, 210, 70, Wave.saw, 0.14, 0.5);
  }, sfxRate));
  _write('shoot.wav', _oneShot(0.06, (b) {
    _tone(b, sfxRate, 0.0, 0.06, 940, 320, Wave.square, 0.14, 0.35);
    _tone(b, sfxRate, 0.0, 0.03, 3000, 800, Wave.noise, 0.06, 0.5);
  }, sfxRate));
  _write('hit.wav', _oneShot(0.05, (b) {
    _tone(b, sfxRate, 0.0, 0.05, 1400, 900, Wave.noise, 0.10, 0.3);
    _tone(b, sfxRate, 0.0, 0.05, 600, 400, Wave.square, 0.08, 0.4);
  }, sfxRate));
  _write('kill.wav', _oneShot(0.17, (b) {
    _tone(b, sfxRate, 0.0, 0.17, 560, 170, Wave.triangle, 0.22, 0.45);
    _tone(b, sfxRate, 0.0, 0.06, 1800, 300, Wave.noise, 0.10, 0.4);
  }, sfxRate));
  _write('hurt.wav', _oneShot(0.22, (b) {
    _tone(b, sfxRate, 0.0, 0.22, 240, 85, Wave.square, 0.20, 0.35);
    _tone(b, sfxRate, 0.0, 0.22, 120, 55, Wave.saw, 0.12, 0.4);
  }, sfxRate));
  _write('land.wav', _oneShot(0.07, (b) {
    _tone(b, sfxRate, 0.0, 0.07, 300, 90, Wave.noise, 0.09, 0.3);
    _tone(b, sfxRate, 0.0, 0.07, 140, 70, Wave.triangle, 0.10, 0.4);
  }, sfxRate));
  _write('gate.wav', _oneShot(0.36, (b) {
    _tone(b, sfxRate, 0.0, 0.12, 523.25, 523.25, Wave.triangle, 0.20, 0.7);
    _tone(b, sfxRate, 0.09, 0.12, 659.25, 659.25, Wave.triangle, 0.20, 0.7);
    _tone(b, sfxRate, 0.18, 0.18, 783.99, 783.99, Wave.triangle, 0.22, 0.7);
  }, sfxRate));
  _write('room.wav', _oneShot(0.52, (b) {
    _tone(b, sfxRate, 0.0, 0.12, 392.0, 392.0, Wave.square, 0.14, 0.6);
    _tone(b, sfxRate, 0.11, 0.12, 523.25, 523.25, Wave.square, 0.14, 0.6);
    _tone(b, sfxRate, 0.22, 0.12, 659.25, 659.25, Wave.square, 0.14, 0.6);
    _tone(b, sfxRate, 0.33, 0.19, 783.99, 783.99, Wave.triangle, 0.20, 0.7);
  }, sfxRate));
  _write('death.wav', _oneShot(0.72, (b) {
    _tone(b, sfxRate, 0.0, 0.72, 330, 70, Wave.saw, 0.20, 0.35);
    _tone(b, sfxRate, 0.0, 0.72, 165, 40, Wave.square, 0.12, 0.4);
    _tone(b, sfxRate, 0.0, 0.12, 2000, 300, Wave.noise, 0.10, 0.35);
  }, sfxRate));
  _write('click.wav', _oneShot(0.04, (b) {
    _tone(b, sfxRate, 0.0, 0.04, 760, 620, Wave.square, 0.12, 0.4);
  }, sfxRate));

  _writeMusic(dir);
  stdout.writeln('Generated SFX in ${dir.path}');
}

void _write(String name, Float64List samples) {
  final path = 'assets/sfx/$name';
  final bytes = _wavBytes(samples, name == 'music.wav' ? musicRate : sfxRate);
  File(path).writeAsBytesSync(bytes);
}

Float64List _oneShot(double seconds, void Function(Float64List) fill, int rate) {
  final n = (seconds * rate).round();
  final buf = Float64List(n);
  fill(buf);
  _normalize(buf, 0.85);
  return buf;
}

enum Wave { sine, square, triangle, saw, noise }

void _tone(
  Float64List buffer,
  int rate,
  double start,
  double duration,
  double f0,
  double f1,
  Wave wave,
  double amp,
  double decay,
) {
  final startI = (start * rate).round();
  final n = (duration * rate).round();
  var phase = 0.0;
  var noiseState = (f0.toInt() * 7919 + 12345) & 0x7FFFFFFF;
  for (var i = 0; i < n; i++) {
    final idx = startI + i;
    if (idx >= buffer.length) break;
    final t = i / n;
    final env =
        (i < 24 ? i / 24.0 : 1.0) * math.pow(1.0 - t, decay * 2.0 + 0.5).toDouble();
    final freq = f0 * math.pow(f1 / f0, t).toDouble();
    phase += 2 * math.pi * freq / rate;
    double s = 0.0;
    switch (wave) {
      case Wave.sine:
        s = math.sin(phase);
      case Wave.square:
        s = math.sin(phase) >= 0 ? 1.0 : -1.0;
      case Wave.triangle:
        final p = (phase / (2 * math.pi)) % 1.0;
        s = 4 * (p < 0.5 ? p : 1 - p).abs() - 1;
      case Wave.saw:
        final p = (phase / (2 * math.pi)) % 1.0;
        s = 2 * p - 1;
      case Wave.noise:
        noiseState = (noiseState * 1103515245 + 12345) & 0x7FFFFFFF;
        s = (noiseState / 0x3FFFFFFF) - 1.0;
    }
    buffer[idx] += s * amp * env;
  }
}

void _normalize(Float64List buf, double peak) {
  var max = 0.0;
  for (final v in buf) {
    if (v.abs() > max) max = v.abs();
  }
  if (max <= 0.0001) return;
  final g = peak / max;
  for (var i = 0; i < buf.length; i++) {
    buf[i] *= g;
  }
}

Uint8List _wavBytes(Float64List samples, int rate) {
  final dataLen = samples.length * 2;
  final bytes = ByteData(44 + dataLen);
  void str(int off, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(off + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  bytes.setUint32(4, 36 + dataLen, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, rate, Endian.little);
  bytes.setUint32(28, rate * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  str(36, 'data');
  bytes.setUint32(40, dataLen, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    var v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    if (v > 32767) v = 32767;
    if (v < -32768) v = -32768;
    bytes.setInt16(44 + i * 2, v, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

/// A quiet looping chiptune track: Am - F - C - G repeated. Soft triangle pad,
/// triangle bass, gentle triangle arpeggio and quiet noise ticks (no harsh square waves).
void _writeMusic(Directory dir) {
  const bpm = 104.0;
  const beat = 60.0 / bpm;
  const bars = 8;
  final seconds = bars * 4 * beat;
  final n = (seconds * musicRate).round();
  final buf = Float64List(n);

  double hz(int midi) => 440.0 * math.pow(2, (midi - 69) / 12.0).toDouble();
  const progressions = [
    [45, 48, 52, 55], // Am: A2, A3, C4, E4
    [41, 45, 48, 52], // F
    [36, 40, 43, 47], // C
    [43, 47, 50, 52], // G
  ];

  for (var bar = 0; bar < bars; bar++) {
    final chord = progressions[bar % progressions.length];
    final barStart = bar * 4 * beat;
    // Soft sustained pad.
    for (var i = 1; i < chord.length; i++) {
      _tone(buf, musicRate, barStart, 4 * beat * 0.96, hz(chord[i]), hz(chord[i]), Wave.triangle, 0.030, 0.15);
    }
    // Bass pulse on each beat, at a pitch phone speakers can reproduce.
    for (var b = 0; b < 4; b++) {
      final freq = hz(chord[0]);
      _tone(buf, musicRate, barStart + b * beat, beat * 0.85, freq, freq, Wave.triangle, 0.15, 0.5);
      if (b == 2) {
        _tone(buf, musicRate, barStart + b * beat + beat * 0.5, beat * 0.35, hz(chord[0] + 7), hz(chord[0] + 7), Wave.triangle, 0.10, 0.6);
      }
    }
    // Gentle triangle arpeggio over the chord tones.
    final arp = [chord[1] + 12, chord[2] + 12, chord[3] + 12, chord[2] + 12];
    for (var i = 0; i < 8; i++) {
      final note = arp[i % arp.length];
      _tone(buf, musicRate, barStart + i * beat * 0.5, beat * 0.40, hz(note), hz(note), Wave.triangle, 0.070, 0.75);
      if (i % 4 == 2) {
        _tone(buf, musicRate, barStart + i * beat * 0.5 + beat * 0.25, beat * 0.32, hz(chord[1] + 24), hz(chord[1] + 24), Wave.triangle, 0.035, 0.8);
      }
    }
    // Quiet hat ticks on the off-beats.
    for (var i = 0; i < 8; i += 2) {
      _tone(buf, musicRate, barStart + (i + 1) * beat * 0.5, 0.028, 900, 5000, Wave.noise, 0.018, 0.95);
    }
  }
  _normalize(buf, 0.5);
  final bytes = _wavBytes(buf, musicRate);
  File('${dir.path}/music.wav').writeAsBytesSync(bytes);
}
