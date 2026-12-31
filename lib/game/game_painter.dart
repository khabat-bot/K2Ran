import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import '../core/core_layout.dart';
import '../core/core_library.dart';
import '../ui/palette.dart';

/// Reusable float buffers for batching thousands of entities into a few draw calls.
class RenderScratch {
  RenderScratch()
      : crawlers = Float32List(CoreLayout.maxEnemies * 2),
        flyers = Float32List(CoreLayout.maxEnemies * 2),
        flyerCores = Float32List(CoreLayout.maxEnemies * 2),
        brutes = Float32List(CoreLayout.maxEnemies * 2),
        bruteEyes = Float32List(CoreLayout.maxEnemies * 2),
        flashCrawlers = Float32List(CoreLayout.maxEnemies * 2),
        flashFlyers = Float32List(CoreLayout.maxEnemies * 2),
        flashBrutes = Float32List(CoreLayout.maxEnemies * 2),
        bullets = Float32List(CoreLayout.maxBullets * 2),
        trails = Float32List(CoreLayout.maxBullets * 4),
        particles = Float32List(CoreLayout.maxParticles * 2),
        stars = Float32List(48 * 2);

  final Float32List crawlers;
  final Float32List flyers;
  final Float32List flyerCores;
  final Float32List brutes;
  final Float32List bruteEyes;
  final Float32List flashCrawlers;
  final Float32List flashFlyers;
  final Float32List flashBrutes;
  final Float32List bullets;
  final Float32List trails;
  final Float32List particles;
  final Float32List stars;
}

/// Flat three-colour pixel-print renderer. Everything is squares, rects and
/// hard outlines: no gradients, no glows, no soft shadows. Reads the core's
/// state buffers directly and follows the core's camera. A single Paint object
/// is reused for every draw so a frame allocates almost nothing.
class GamePainter extends CustomPainter {
  GamePainter({required this.world, required this.scratch, required Listenable repaint})
      : super(repaint: repaint);

  final CoreWorld world;
  final RenderScratch scratch;
  final Paint _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final f = world.floats;
    final ints = world.ints;
    final viewW = f[CoreLayout.pfViewW];
    final viewH = f[CoreLayout.pfViewH];
    if (viewW <= 0 || viewH <= 0) return;

    final camX = f[CoreLayout.pfCamX];
    final camY = f[CoreLayout.pfCamY];
    final scale = math.min(size.width / viewW, size.height / viewH);
    final ox = (size.width - viewW * scale) / 2;
    final oy = (size.height - viewH * scale) / 2;
    final time = f[CoreLayout.pfTime];
    final shake = f[CoreLayout.pfShake];
    final shakePx = shake > 0 ? (math.sin(time * 83.0) * 6.0 * shake * scale) : 0.0;
    final shakePy = shake > 0 ? (math.cos(time * 71.0) * 4.0 * shake * scale) : 0.0;

    _paintBackdrop(canvas, size, scale, camX, ints[CoreLayout.piSeed], ints[CoreLayout.piRoom]);

    canvas.save();
    canvas.translate(ox + shakePx, oy + shakePy);
    canvas.scale(scale);
    canvas.translate(-camX, -camY);

    final left = camX - 90;
    final right = camX + viewW + 90;

    _paintPlatforms(canvas, f, ints, left, right);
    _paintGate(canvas, f, ints, time);
    _paintParticles(canvas, f, ints, left, right);
    _paintEnemies(canvas, f, ints, left, right);
    _paintBullets(canvas, f, ints, left, right);
    _paintPlayer(canvas, f, time);

    canvas.restore();
  }

  void _fill(Canvas canvas, double x, double y, double w, double h, Color color) {
    _p
      ..style = PaintingStyle.fill
      ..color = color;
    canvas.drawRect(Rect.fromLTWH(x, y, w, h), _p);
  }

  void _points(Canvas canvas, Float32List buf, int count, Color color, double width, StrokeCap cap) {
    _p
      ..style = PaintingStyle.fill
      ..color = color
      ..strokeWidth = width
      ..strokeCap = cap;
    canvas.drawRawPoints(PointMode.points, Float32List.view(buf.buffer, 0, count * 2), _p);
  }

  void _paintBackdrop(Canvas canvas, Size size, double scale, double camX, int seed, int room) {
    _p
      ..style = PaintingStyle.fill
      ..color = K2Palette.ink;
    canvas.drawRect(Offset.zero & size, _p);

    // Sparse square stars.
    final seedMix = (seed * 31 + room * 7919) & 0x7FFFFFFF;
    var starCount = 0;
    for (var i = 0; i < 48; i++) {
      final h = (seedMix + i * 2654435761) & 0x7FFFFFFF;
      final hx = (h % 1000) / 1000.0;
      final hy = ((h ~/ 1000) % 1000) / 1000.0;
      var x = hx * size.width - camX * 0.03 * scale;
      x = x % size.width;
      if (x < 0) x += size.width;
      scratch.stars[starCount * 2] = x;
      scratch.stars[starCount * 2 + 1] = hy * size.height * 0.55;
      starCount++;
    }
    _points(canvas, scratch.stars, starCount, K2Palette.bone.withValues(alpha: 0.30), 2.0, StrokeCap.square);

    // Flat crescent moon.
    final moon = Offset(size.width * 0.80, size.height * 0.24);
    final moonR = math.min(size.width, size.height) * 0.085;
    _p
      ..style = PaintingStyle.fill
      ..color = K2Palette.boneDim;
    canvas.drawCircle(moon, moonR, _p);
    _p.color = K2Palette.ink;
    canvas.drawCircle(moon + Offset(moonR * 0.42, -moonR * 0.18), moonR * 0.95, _p);

    // Two flat, stepped skyline layers drifting at different speeds.
    _paintSkyline(canvas, size, scale, camX, seedMix, 0.13, 112.0, 46.0, 108.0, K2Palette.ink2);
    _paintSkyline(canvas, size, scale, camX, seedMix, 0.26, 88.0, 30.0, 86.0, K2Palette.ink2b);
  }

  void _paintSkyline(
    Canvas canvas,
    Size size,
    double scale,
    double camX,
    int seedMix,
    double parallax,
    double stepWorld,
    double minH,
    double maxH,
    Color color,
  ) {
    final scroll = camX * parallax * scale;
    final spacing = stepWorld * scale;
    final startIndex = ((scroll - spacing) / spacing).floor();
    final count = (size.width / spacing).ceil() + 3;
    final baseY = size.height * 0.90;
    _p
      ..style = PaintingStyle.fill
      ..color = color;
    for (var i = 0; i <= count; i++) {
      final idx = startIndex + i;
      final h = ((seedMix + idx * 2654435761 + 40503) & 0x7FFFFFFF) % 1000;
      final height = (minH + (h / 1000.0) * (maxH - minH)) * scale;
      final x = idx * spacing - scroll;
      canvas.drawRect(Rect.fromLTWH(x, baseY - height, spacing - 2 * scale, height + size.height), _p);
    }
    canvas.drawRect(Rect.fromLTWH(0, baseY, size.width, size.height - baseY), _p);
  }

  void _paintPlatforms(Canvas canvas, Float32List f, Int64List ints, double left, double right) {
    final count = ints[CoreLayout.piPlatforms];
    for (var i = 0; i < count; i++) {
      final base = CoreLayout.fPlatforms + i * CoreLayout.platformStride;
      final x = f[base];
      final y = f[base + 1];
      final w = f[base + 2];
      final h = f[base + 3];
      if (x + w < left || x > right) continue;

      if (h > CoreLayout.solidMinHeight) {
        _fill(canvas, x, y, w, h, K2Palette.ink);
        _fill(canvas, x + 3, y + 3, w - 6, h - 3, K2Palette.ink3);
        _fill(canvas, x + 3, y + 3, w - 6, 8, K2Palette.bone);
        _fill(canvas, x + 3, y + 11, w - 6, 3, K2Palette.ink);
        if (h > 70 && w > 60) {
          final tick = K2Palette.ink.withValues(alpha: 0.6);
          var tx = x + 16.0;
          while (tx < x + w - 14.0) {
            _fill(canvas, tx, y + 28, 8, 4, tick);
            tx += 34.0;
          }
        }
      } else {
        _fill(canvas, x - 2, y - 2, w + 4, h + 4, K2Palette.ink);
        _fill(canvas, x, y, w, h, K2Palette.bone);
        final notch = K2Palette.ink.withValues(alpha: 0.85);
        var nx = x + 10.0;
        while (nx < x + w - 12.0) {
          _fill(canvas, nx, y + 5, 6, 4, notch);
          nx += 26.0;
        }
      }
    }
  }

  void _paintGate(Canvas canvas, Float32List f, Int64List ints, double time) {
    final gx = f[CoreLayout.pfGateX];
    final gy = f[CoreLayout.pfGateY];
    final gw = f[CoreLayout.pfGateW];
    final gh = f[CoreLayout.pfGateH];
    final open = ints[CoreLayout.piGateOpen] != 0;
    final frame = open ? K2Palette.bone : K2Palette.vermilion;

    _fill(canvas, gx - 6, gy - 6, gw + 12, gh + 12, K2Palette.ink);
    _fill(canvas, gx - 2, gy - 2, gw + 4, gh + 4, K2Palette.ink2);
    _fill(canvas, gx - 2, gy - 2, gw + 4, 10, frame);
    _fill(canvas, gx - 2, gy - 2, 9, gh + 4, frame);
    _fill(canvas, gx + gw - 7, gy - 2, 9, gh + 4, frame);
    _fill(canvas, gx - 10, gy + gh - 4, gw + 20, 8, frame);
    _fill(canvas, gx - 10, gy + gh + 4, gw + 20, 4, K2Palette.ink);

    if (open) {
      final step = (time * 5.0).floor() % 4;
      for (var i = 0; i < 3; i++) {
        final cy = gy + gh - 30 - i * 30 - step * 7;
        if (cy < gy + 12 || cy > gy + gh - 14) continue;
        _fill(canvas, gx + gw / 2 - 14, cy, 28, 5, K2Palette.ochre);
        _fill(canvas, gx + gw / 2 - 9, cy - 5, 18, 5, K2Palette.ochre);
        _fill(canvas, gx + gw / 2 - 4, cy - 10, 8, 5, K2Palette.ochre);
      }
    } else {
      for (var i = 0; i < 4; i++) {
        _fill(canvas, gx + 8, gy + 22 + i * 26.0, gw - 16, 10, K2Palette.vermilion);
      }
    }
  }

  void _paintParticles(Canvas canvas, Float32List f, Int64List ints, double left, double right) {
    var count = 0;
    final n = ints[CoreLayout.piParticles];
    for (var i = 0; i < n; i++) {
      final base = CoreLayout.fParticles + i * CoreLayout.particleStride;
      final x = f[base];
      if (x < left || x > right) continue;
      scratch.particles[count * 2] = x;
      scratch.particles[count * 2 + 1] = f[base + 1];
      count++;
    }
    if (count == 0) return;
    _points(canvas, scratch.particles, count, K2Palette.bone.withValues(alpha: 0.8), 6, StrokeCap.square);
  }

  void _paintEnemies(Canvas canvas, Float32List f, Int64List ints, double left, double right) {
    var crawlerCount = 0;
    var flyerCount = 0;
    var flyerCoreCount = 0;
    var bruteCount = 0;
    var bruteEyeCount = 0;
    var flashCrawlerCount = 0;
    var flashFlyerCount = 0;
    var flashBruteCount = 0;
    final n = ints[CoreLayout.piEnemies];
    for (var i = 0; i < n; i++) {
      final base = CoreLayout.fEnemies + i * CoreLayout.enemyStride;
      final x = f[base + CoreLayout.efX];
      if (x < left - 50 || x > right + 50) continue;
      final y = f[base + CoreLayout.efY];
      final kind = f[base + CoreLayout.efKind];
      final flash = f[base + CoreLayout.efFlash] > 0;
      if (kind > 0.5 && kind < 1.5) {
        scratch.flyers[flyerCount * 2] = x;
        scratch.flyers[flyerCount * 2 + 1] = y;
        flyerCount++;
        scratch.flyerCores[flyerCoreCount * 2] = x;
        scratch.flyerCores[flyerCoreCount * 2 + 1] = y;
        flyerCoreCount++;
        if (flash) {
          scratch.flashFlyers[flashFlyerCount * 2] = x;
          scratch.flashFlyers[flashFlyerCount * 2 + 1] = y;
          flashFlyerCount++;
        }
      } else if (kind > 1.5) {
        scratch.brutes[bruteCount * 2] = x;
        scratch.brutes[bruteCount * 2 + 1] = y;
        bruteCount++;
        scratch.bruteEyes[bruteEyeCount * 2] = x;
        scratch.bruteEyes[bruteEyeCount * 2 + 1] = y;
        bruteEyeCount++;
        if (flash) {
          scratch.flashBrutes[flashBruteCount * 2] = x;
          scratch.flashBrutes[flashBruteCount * 2 + 1] = y;
          flashBruteCount++;
        }
      } else {
        scratch.crawlers[crawlerCount * 2] = x;
        scratch.crawlers[crawlerCount * 2 + 1] = y;
        crawlerCount++;
        if (flash) {
          scratch.flashCrawlers[flashCrawlerCount * 2] = x;
          scratch.flashCrawlers[flashCrawlerCount * 2 + 1] = y;
          flashCrawlerCount++;
        }
      }
    }

    const square = StrokeCap.square;
    const round = StrokeCap.round;
    if (crawlerCount > 0) {
      _points(canvas, scratch.crawlers, crawlerCount, K2Palette.ink, 38, square);
      _points(canvas, scratch.crawlers, crawlerCount, K2Palette.vermilion, 28, square);
    }
    if (flyerCount > 0) {
      _points(canvas, scratch.flyers, flyerCount, K2Palette.ink, 34, square);
      _points(canvas, scratch.flyers, flyerCount, K2Palette.vermilion, 24, square);
      _points(canvas, scratch.flyerCores, flyerCoreCount, K2Palette.ink, 9, square);
    }
    if (bruteCount > 0) {
      _points(canvas, scratch.brutes, bruteCount, K2Palette.ink, 72, square);
      _points(canvas, scratch.brutes, bruteCount, K2Palette.vermilion, 60, square);
      _points(canvas, scratch.bruteEyes, bruteEyeCount, K2Palette.bone, 14, square);
    }
    if (flashCrawlerCount > 0) {
      _points(canvas, scratch.flashCrawlers, flashCrawlerCount, K2Palette.bone, 28, square);
    }
    if (flashFlyerCount > 0) {
      _points(canvas, scratch.flashFlyers, flashFlyerCount, K2Palette.bone, 24, round);
    }
    if (flashBruteCount > 0) {
      _points(canvas, scratch.flashBrutes, flashBruteCount, K2Palette.bone, 60, square);
    }
  }

  void _paintBullets(Canvas canvas, Float32List f, Int64List ints, double left, double right) {
    var count = 0;
    var trailCount = 0;
    final n = ints[CoreLayout.piBullets];
    for (var i = 0; i < n; i++) {
      final base = CoreLayout.fBullets + i * CoreLayout.bulletStride;
      final x = f[base];
      if (x < left || x > right) continue;
      final y = f[base + 1];
      final vx = f[base + 2];
      final vy = f[base + 3];
      scratch.bullets[count * 2] = x;
      scratch.bullets[count * 2 + 1] = y;
      count++;
      scratch.trails[trailCount * 4] = x;
      scratch.trails[trailCount * 4 + 1] = y;
      scratch.trails[trailCount * 4 + 2] = x - vx * 0.03;
      scratch.trails[trailCount * 4 + 3] = y - vy * 0.03;
      trailCount++;
    }
    if (trailCount > 0) {
      _p
        ..style = PaintingStyle.fill
        ..color = K2Palette.ochre.withValues(alpha: 0.8)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.square;
      canvas.drawRawPoints(
        PointMode.lines,
        Float32List.view(scratch.trails.buffer, 0, trailCount * 4),
        _p,
      );
    }
    if (count > 0) {
      _points(canvas, scratch.bullets, count, K2Palette.ink, 18, StrokeCap.square);
      _points(canvas, scratch.bullets, count, K2Palette.ochre, 10, StrokeCap.square);
    }
  }

  void _paintPlayer(Canvas canvas, Float32List f, double time) {
    final px = f[CoreLayout.pfX];
    final py = f[CoreLayout.pfY];
    final vy = f[CoreLayout.pfVy];
    final aimX = f[CoreLayout.pfAimX];
    final aimY = f[CoreLayout.pfAimY];
    final facing = f[CoreLayout.pfFacing] >= 0 ? 1.0 : -1.0;
    final invuln = f[CoreLayout.pfInvuln];
    final dashT = f[CoreLayout.pfDashT];
    final muzzle = f[CoreLayout.pfMuzzle];

    var stretch = 0.0;
    if (f[CoreLayout.pfOnGround] < 0.5) {
      stretch = (vy / 4500.0).clamp(-0.10, 0.16).toDouble();
    }
    final sx = 1.0 - stretch * 0.5;
    final sy = 1.0 + stretch;

    // Dash afterimages.
    if (dashT > 0) {
      final dir = f[CoreLayout.pfVx] >= 0 ? 1.0 : -1.0;
      for (var i = 1; i <= 2; i++) {
        _p
          ..style = PaintingStyle.fill
          ..color = K2Palette.bone.withValues(alpha: 0.22 - i * 0.08);
        canvas.drawRect(Rect.fromCenter(center: Offset(px - dir * i * 22, py), width: 34, height: 52), _p);
      }
    }

    if (invuln > 0 && ((time * 20).floor() % 2 == 0)) return;

    canvas.save();
    canvas.translate(px, py);
    canvas.scale(sx, sy);

    _fill(canvas, -19, -29, 38, 58, K2Palette.ink);
    _fill(canvas, -15, -25, 30, 50, K2Palette.bone);
    _fill(canvas, -15, 5, 30, 5, K2Palette.ink);
    _fill(canvas, facing > 0 ? 1 : -14, -19, 13, 8, K2Palette.ink);

    canvas.save();
    canvas.translate(0, -8);
    canvas.rotate(math.atan2(aimY, aimX));
    _fill(canvas, 2, -6, 40, 12, K2Palette.ink);
    _fill(canvas, 5, -3, 34, 6, K2Palette.ochre);
    if (muzzle > 0) {
      _fill(canvas, 42, -6, 14, 12, K2Palette.bone);
      _fill(canvas, 47, -12, 8, 24, K2Palette.bone);
    }
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => false;
}
