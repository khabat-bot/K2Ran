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
        stars = Float32List(64 * 2);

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
/// state buffers directly and follows the core's camera.
class GamePainter extends CustomPainter {
  GamePainter({required this.world, required this.scratch, required Listenable repaint})
      : super(repaint: repaint);

  final CoreWorld world;
  final RenderScratch scratch;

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

  void _paintBackdrop(Canvas canvas, Size size, double scale, double camX, int seed, int room) {
    canvas.drawRect(Offset.zero & size, Paint()..color = K2Palette.ink);

    // Sparse square stars.
    final seedMix = (seed * 31 + room * 7919) & 0x7FFFFFFF;
    var starCount = 0;
    for (var i = 0; i < 64; i++) {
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
    if (starCount > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.stars.buffer, 0, starCount * 2),
        Paint()
          ..color = K2Palette.bone.withValues(alpha: 0.30)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.square,
      );
    }

    // Flat crescent moon: one muted disc with a background-coloured bite.
    final moon = Offset(size.width * 0.80, size.height * 0.24);
    final moonR = math.min(size.width, size.height) * 0.085;
    canvas.drawCircle(moon, moonR, Paint()..color = K2Palette.boneDim);
    canvas.drawCircle(
      moon + Offset(moonR * 0.42, -moonR * 0.18),
      moonR * 0.95,
      Paint()..color = K2Palette.ink,
    );

    // Two flat, stepped skyline layers that drift at different speeds.
    _paintSkyline(canvas, size, scale, camX, seedMix, 0.13, 74.0, 46.0, 108.0, K2Palette.ink2);
    _paintSkyline(canvas, size, scale, camX, seedMix, 0.26, 58.0, 30.0, 86.0, K2Palette.ink2b);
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
    final paint = Paint()..color = color;
    for (var i = 0; i <= count; i++) {
      final idx = startIndex + i;
      final h = ((seedMix + idx * 2654435761 + 40503) & 0x7FFFFFFF) % 1000;
      final height = (minH + (h / 1000.0) * (maxH - minH)) * scale;
      final x = idx * spacing - scroll;
      canvas.drawRect(Rect.fromLTWH(x, baseY - height, spacing - 2 * scale, height + size.height), paint);
    }
    // Ground band above the skyline feet so the scene sits on a horizon.
    canvas.drawRect(Rect.fromLTWH(0, baseY, size.width, size.height - baseY), paint);
  }

  void _paintPlatforms(Canvas canvas, Float32List f, Int64List ints, double left, double right) {
    final ink = Paint()..color = K2Palette.ink;
    final fill = Paint()..color = K2Palette.ink3;
    final cap = Paint()..color = K2Palette.bone;
    final barPaint = Paint()..color = K2Palette.bone;

    final count = ints[CoreLayout.piPlatforms];
    for (var i = 0; i < count; i++) {
      final base = CoreLayout.fPlatforms + i * CoreLayout.platformStride;
      final x = f[base];
      final y = f[base + 1];
      final w = f[base + 2];
      final h = f[base + 3];
      if (x + w < left || x > right) continue;

      if (h > CoreLayout.solidMinHeight) {
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), ink);
        canvas.drawRect(Rect.fromLTWH(x + 3, y + 3, w - 6, h - 3), fill);
        canvas.drawRect(Rect.fromLTWH(x + 3, y + 3, w - 6, 8), cap);
        canvas.drawRect(Rect.fromLTWH(x + 3, y + 11, w - 6, 3), ink);
        // A few ink ticks inside the block read as cut-paper texture.
        if (h > 70 && w > 60) {
          final tick = Paint()..color = K2Palette.ink.withValues(alpha: 0.6);
          var tx = x + 16.0;
          while (tx < x + w - 14.0) {
            canvas.drawRect(Rect.fromLTWH(tx, y + 28, 8, 4), tick);
            tx += 34.0;
          }
        }
      } else {
        canvas.drawRect(Rect.fromLTWH(x - 2, y - 2, w + 4, h + 4), ink);
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), barPaint);
        final notch = Paint()..color = K2Palette.ink.withValues(alpha: 0.85);
        var nx = x + 10.0;
        while (nx < x + w - 12.0) {
          canvas.drawRect(Rect.fromLTWH(nx, y + 5, 6, 4), notch);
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

    canvas.drawRect(Rect.fromLTWH(gx - 6, gy - 6, gw + 12, gh + 12), Paint()..color = K2Palette.ink);
    canvas.drawRect(Rect.fromLTWH(gx - 2, gy - 2, gw + 4, gh + 4), Paint()..color = K2Palette.ink2);
    final framePaint = Paint()..color = frame;
    // Frame: top lintel + two side posts.
    canvas.drawRect(Rect.fromLTWH(gx - 2, gy - 2, gw + 4, 10), framePaint);
    canvas.drawRect(Rect.fromLTWH(gx - 2, gy - 2, 9, gh + 4), framePaint);
    canvas.drawRect(Rect.fromLTWH(gx + gw - 7, gy - 2, 9, gh + 4), framePaint);
    // Threshold slab.
    canvas.drawRect(Rect.fromLTWH(gx - 10, gy + gh - 4, gw + 20, 8), framePaint);
    canvas.drawRect(Rect.fromLTWH(gx - 10, gy + gh + 4, gw + 20, 4), Paint()..color = K2Palette.ink);

    if (open) {
      // Blinking pixel chevrons marching upward.
      final step = (time * 5.0).floor() % 4;
      final chevron = Paint()..color = K2Palette.ochre;
      for (var i = 0; i < 3; i++) {
        final cy = gy + gh - 30 - i * 30 - step * 7;
        if (cy < gy + 12 || cy > gy + gh - 14) continue;
        canvas.drawRect(Rect.fromLTWH(gx + gw / 2 - 14, cy, 28, 5), chevron);
        canvas.drawRect(Rect.fromLTWH(gx + gw / 2 - 9, cy - 5, 18, 5), chevron);
        canvas.drawRect(Rect.fromLTWH(gx + gw / 2 - 4, cy - 10, 8, 5), chevron);
      }
    } else {
      // Locked: solid vermilion slab bars.
      final bar = Paint()..color = K2Palette.vermilion;
      for (var i = 0; i < 4; i++) {
        final by = gy + 22 + i * 26.0;
        canvas.drawRect(Rect.fromLTWH(gx + 8, by, gw - 16, 10), bar);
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
    canvas.drawRawPoints(
      PointMode.points,
      Float32List.view(scratch.particles.buffer, 0, count * 2),
      Paint()
        ..color = K2Palette.bone.withValues(alpha: 0.8)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.square,
    );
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

    final ink = Paint()
      ..color = K2Palette.ink
      ..strokeCap = StrokeCap.square;
    final red = Paint()
      ..color = K2Palette.vermilion
      ..strokeCap = StrokeCap.square;

    // Crawlers: solid vermilion blocks.
    if (crawlerCount > 0) {
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.crawlers.buffer, 0, crawlerCount * 2), ink..strokeWidth = 38);
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.crawlers.buffer, 0, crawlerCount * 2), red..strokeWidth = 28);
    }
    // Flyers: hollow vermilion squares with an ink core.
    if (flyerCount > 0) {
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.flyers.buffer, 0, flyerCount * 2), ink..strokeWidth = 34);
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.flyers.buffer, 0, flyerCount * 2), red..strokeWidth = 24);
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.flyerCores.buffer, 0, flyerCoreCount * 2), ink..strokeWidth = 9);
    }
    // Brutes: heavy red blocks with a bone eye.
    if (bruteCount > 0) {
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.brutes.buffer, 0, bruteCount * 2), ink..strokeWidth = 72);
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.brutes.buffer, 0, bruteCount * 2), red..strokeWidth = 60);
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.bruteEyes.buffer, 0, bruteEyeCount * 2),
        Paint()
          ..color = K2Palette.bone
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.square,
      );
    }
    // Single-frame bone flash on hit.
    final flashPaint = Paint()
      ..color = K2Palette.bone
      ..strokeCap = StrokeCap.square;
    if (flashCrawlerCount > 0) {
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.flashCrawlers.buffer, 0, flashCrawlerCount * 2), flashPaint..strokeWidth = 28);
    }
    if (flashFlyerCount > 0) {
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.flashFlyers.buffer, 0, flashFlyerCount * 2), flashPaint..strokeWidth = 24);
    }
    if (flashBruteCount > 0) {
      canvas.drawRawPoints(PointMode.points, Float32List.view(scratch.flashBrutes.buffer, 0, flashBruteCount * 2), flashPaint..strokeWidth = 60);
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
      canvas.drawRawPoints(
        PointMode.lines,
        Float32List.view(scratch.trails.buffer, 0, trailCount * 4),
        Paint()
          ..color = K2Palette.ochre.withValues(alpha: 0.8)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.square,
      );
    }
    if (count > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.bullets.buffer, 0, count * 2),
        Paint()
          ..color = K2Palette.ink
          ..strokeWidth = 18
          ..strokeCap = StrokeCap.square,
      );
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.bullets.buffer, 0, count * 2),
        Paint()
          ..color = K2Palette.ochre
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.square,
      );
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

    // Squash & stretch from vertical speed.
    var stretch = 0.0;
    if (f[CoreLayout.pfOnGround] < 0.5) {
      stretch = (vy / 4500.0).clamp(-0.10, 0.16).toDouble();
    }
    final sx = 1.0 - stretch * 0.5;
    final sy = 1.0 + stretch;

    // Dash afterimages (two flat silhouettes).
    if (dashT > 0) {
      final dir = f[CoreLayout.pfVx] >= 0 ? 1.0 : -1.0;
      for (var i = 1; i <= 2; i++) {
        canvas.drawRect(
          Rect.fromCenter(center: Offset(px - dir * i * 22, py), width: 34, height: 52),
          Paint()..color = K2Palette.bone.withValues(alpha: 0.22 - i * 0.08),
        );
      }
    }

    final flicker = invuln > 0 && ((time * 20).floor() % 2 == 0);
    if (flicker) return;

    canvas.save();
    canvas.translate(px, py);
    canvas.scale(sx, sy);

    final ink = Paint()..color = K2Palette.ink;
    final bone = Paint()..color = K2Palette.bone;

    // Pixel figure: ink frame, bone body, ink belt and visor, ochre gun.
    canvas.drawRect(const Rect.fromLTWH(-19, -29, 38, 58), ink);
    canvas.drawRect(const Rect.fromLTWH(-15, -25, 30, 50), bone);
    canvas.drawRect(const Rect.fromLTWH(-15, 5, 30, 5), ink);
    canvas.drawRect(Rect.fromLTWH(facing > 0 ? 1 : -14, -19, 13, 8), ink);

    canvas.save();
    canvas.translate(0, -8);
    canvas.rotate(math.atan2(aimY, aimX));
    canvas.drawRect(const Rect.fromLTWH(2, -6, 40, 12), ink);
    canvas.drawRect(const Rect.fromLTWH(5, -3, 34, 6), Paint()..color = K2Palette.ochre);
    if (muzzle > 0) {
      final flash = Paint()..color = K2Palette.bone;
      canvas.drawRect(const Rect.fromLTWH(42, -6, 14, 12), flash);
      canvas.drawRect(const Rect.fromLTWH(47, -12, 8, 24), flash);
    }
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => false;
}
