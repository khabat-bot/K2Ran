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
        brutes = Float32List(CoreLayout.maxEnemies * 2),
        flashCrawlers = Float32List(CoreLayout.maxEnemies * 2),
        flashFlyers = Float32List(CoreLayout.maxEnemies * 2),
        flashBrutes = Float32List(CoreLayout.maxEnemies * 2),
        bullets = Float32List(CoreLayout.maxBullets * 2),
        trails = Float32List(CoreLayout.maxBullets * 4),
        particles = Float32List(CoreLayout.maxParticles * 2),
        stars = Float32List(96 * 2);

  final Float32List crawlers;
  final Float32List flyers;
  final Float32List brutes;
  final Float32List flashCrawlers;
  final Float32List flashFlyers;
  final Float32List flashBrutes;
  final Float32List bullets;
  final Float32List trails;
  final Float32List particles;
  final Float32List stars;
}

/// Placeholder-shape renderer. Reads the core's f32 buffer directly, follows the
/// core's camera, and draws every entity as cheap batched points or rects.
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
    final levelW = f[CoreLayout.pfRoomW];

    final scale = math.min(size.width / viewW, size.height / viewH);
    final ox = (size.width - viewW * scale) / 2;
    final oy = (size.height - viewH * scale) / 2;
    final time = f[CoreLayout.pfTime];
    final shake = f[CoreLayout.pfShake];
    final shakePx = shake > 0 ? math.sin(time * 83.0) * 7.0 * shake * scale : 0.0;
    final shakePy = shake > 0 ? math.cos(time * 71.0) * 5.0 * shake * scale : 0.0;

    _paintSky(canvas, size, scale, camX, ox, oy, viewW, ints[CoreLayout.piSeed], ints[CoreLayout.piRoom]);

    canvas.save();
    canvas.translate(ox + shakePx, oy + shakePy);
    canvas.scale(scale);
    canvas.translate(-camX, -camY);

    final left = camX - 80;
    final right = camX + viewW + 80;

    _paintPlatforms(canvas, f, ints, left, right);
    _paintGate(canvas, f, ints, time);
    _paintParticles(canvas, f, ints, left, right);
    _paintEnemies(canvas, f, ints, left, right);
    _paintBullets(canvas, f, ints, left, right);
    _paintPlayer(canvas, f, time);

    canvas.restore();

    // Screen-space readability bands behind the HUD.
    final topShade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [K2Palette.ink.withValues(alpha: 0.55), K2Palette.ink.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 86));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 86), topShade);

    assert(levelW > 0);
  }

  void _paintSky(
    Canvas canvas,
    Size size,
    double scale,
    double camX,
    double ox,
    double oy,
    double viewW,
    int seed,
    int room,
  ) {
    final full = Offset.zero & size;
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF070B1C), Color(0xFF0E1C3A), Color(0xFF173356)],
        stops: [0.0, 0.55, 1.0],
      ).createShader(full);
    canvas.drawRect(full, sky);

    // Moon with a soft glow.
    final moonCenter = Offset(size.width * 0.80, size.height * 0.20);
    final moonR = math.min(size.width, size.height) * 0.075;
    canvas.drawCircle(
      moonCenter,
      moonR * 2.6,
      Paint()..color = const Color(0xFF9FD8FF).withValues(alpha: 0.10),
    );
    canvas.drawCircle(
      moonCenter,
      moonR * 1.6,
      Paint()..color = const Color(0xFF9FD8FF).withValues(alpha: 0.12),
    );
    canvas.drawCircle(moonCenter, moonR, Paint()..color = const Color(0xFFD5ECFF).withValues(alpha: 0.9));

    // Deterministic star field with slight parallax.
    final int seedMix = (seed * 31 + room * 7919) & 0x7FFFFFFF;
    var starCount = 0;
    for (var i = 0; i < 96; i++) {
      final h = (seedMix + i * 2654435761) & 0x7FFFFFFF;
      final hx = (h % 1000) / 1000.0;
      final hy = ((h ~/ 1000) % 1000) / 1000.0;
      var x = hx * size.width - (camX * 0.035 * scale);
      x = x % size.width;
      final y = hy * size.height * 0.62;
      if (x < 0) x += size.width;
      scratch.stars[starCount * 2] = x;
      scratch.stars[starCount * 2 + 1] = y;
      starCount++;
    }
    if (starCount > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.stars.buffer, 0, starCount * 2),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }

    _paintRidge(canvas, size, scale, camX, seedMix, 0.14, 150.0, 155.0, 0.55, const Color(0xFF13284A), 23);
    _paintRidge(canvas, size, scale, camX, seedMix, 0.32, 120.0, 110.0, 0.85, const Color(0xFF0E1F3A), 71);
  }

  void _paintRidge(
    Canvas canvas,
    Size size,
    double scale,
    double camX,
    int seedMix,
    double parallax,
    double stepWorld,
    double maxHeight,
    double alpha,
    Color color,
    int salt,
  ) {
    final scroll = camX * parallax * scale;
    final spacing = stepWorld * scale;
    final startIndex = ((scroll - spacing) / spacing).floor();
    final count = (size.width / spacing).ceil() + 3;
    final baseY = size.height * 0.86;
    final path = Path()..moveTo(-spacing, size.height);
    for (var i = 0; i <= count; i++) {
      final idx = startIndex + i;
      final h = ((seedMix + idx * 2654435761 + salt * 40503) & 0x7FFFFFFF) % 1000;
      final peak = (h / 1000.0) * maxHeight * scale + 26.0 * scale;
      final x = idx * spacing - scroll;
      path.lineTo(x - spacing * 0.5, baseY);
      path.lineTo(x, baseY - peak);
      path.lineTo(x + spacing * 0.5, baseY);
    }
    path.lineTo(size.width + spacing, size.height);
    path.close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
  }

  void _paintPlatforms(Canvas canvas, Float32List f, Int64List ints, double left, double right) {
    final bodyPaint = Paint()..color = K2Palette.terrain;
    final bodyDark = Paint()..color = K2Palette.terrainDark;
    final topPaint = Paint()..color = K2Palette.terrainTop;
    final outline = Paint()
      ..color = K2Palette.ink.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final platPaint = Paint()..color = K2Palette.platform;
    final platTop = Paint()..color = K2Palette.platformTop;

    final count = ints[CoreLayout.piPlatforms];
    for (var i = 0; i < count; i++) {
      final base = CoreLayout.fPlatforms + i * CoreLayout.platformStride;
      final x = f[base];
      final y = f[base + 1];
      final w = f[base + 2];
      final h = f[base + 3];
      if (x + w < left || x > right) continue;

      if (h > CoreLayout.solidMinHeight) {
        final rect = Rect.fromLTWH(x, y, w, h);
        canvas.drawRect(rect, bodyPaint);
        // Lower band gives terrain depth without per-pixel work.
        if (h > 36) {
          canvas.drawRect(Rect.fromLTWH(x, y + h * 0.62, w, h * 0.38), bodyDark);
        }
        canvas.drawRect(Rect.fromLTWH(x, y, w, 8), topPaint);
        canvas.drawRect(Rect.fromLTWH(x, y + 8, w, 3), Paint()..color = const Color(0xFF1F8F86));
        canvas.drawRect(rect, outline);
      } else {
        final rr = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(7));
        canvas.drawRRect(rr, platPaint);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, 4), const Radius.circular(2)),
          platTop,
        );
        canvas.drawRRect(
          rr,
          Paint()
            ..color = K2Palette.ink.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  void _paintGate(Canvas canvas, Float32List f, Int64List ints, double time) {
    final gx = f[CoreLayout.pfGateX];
    final gy = f[CoreLayout.pfGateY];
    final gw = f[CoreLayout.pfGateW];
    final gh = f[CoreLayout.pfGateH];
    final open = ints[CoreLayout.piGateOpen] != 0;
    final accent = open ? K2Palette.accentGreen : K2Palette.accentHot;
    final pulse = (math.sin(time * 5.0) + 1.0) * 0.5;

    final rect = Rect.fromLTWH(gx, gy, gw, gh);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(12));

    // Glow halo.
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.inflate(10 + pulse * 4), const Radius.circular(20)),
      Paint()..color = accent.withValues(alpha: open ? 0.16 + 0.10 * pulse : 0.08),
    );

    final inner = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: open
            ? [const Color(0xFF12513F), const Color(0xFF0A2A26)]
            : [const Color(0xFF3A1626), const Color(0xFF170A12)],
      ).createShader(rect);
    canvas.drawRRect(rr, inner);
    canvas.drawRRect(
      rr,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = open ? 5.0 + pulse * 1.5 : 4.0,
    );

    if (open) {
      // Upward chevrons: "go through me".
      final chevron = Paint()
        ..color = K2Palette.accentGreen.withValues(alpha: 0.55 + 0.35 * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (var i = 0; i < 3; i++) {
        final cy = gy + gh - 34 - i * 26 - ((time * 26) % 26);
        final path = Path()
          ..moveTo(gx + 20, cy + 10)
          ..lineTo(gx + gw / 2, cy)
          ..lineTo(gx + gw - 20, cy + 10);
        canvas.drawPath(path, chevron);
      }
    } else {
      // Locked bars.
      final bar = Paint()..color = K2Palette.accentHot.withValues(alpha: 0.8);
      for (var i = 0; i < 3; i++) {
        final bx = gx + gw * (0.22 + i * 0.22);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(bx, gy + 16, 7, gh - 32), const Radius.circular(3)),
          bar,
        );
      }
    }
    // Threshold plate.
    canvas.drawRect(Rect.fromLTWH(gx - 10, gy + gh - 6, gw + 20, 8), Paint()..color = accent.withValues(alpha: 0.55));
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
        ..color = K2Palette.particle.withValues(alpha: 0.75)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintEnemies(Canvas canvas, Float32List f, Int64List ints, double left, double right) {
    var crawlerCount = 0;
    var flyerCount = 0;
    var bruteCount = 0;
    var flashCrawlerCount = 0;
    var flashFlyerCount = 0;
    var flashBruteCount = 0;
    final n = ints[CoreLayout.piEnemies];
    for (var i = 0; i < n; i++) {
      final base = CoreLayout.fEnemies + i * CoreLayout.enemyStride;
      final x = f[base + CoreLayout.efX];
      if (x < left - 40 || x > right + 40) continue;
      final y = f[base + CoreLayout.efY];
      final kind = f[base + CoreLayout.efKind];
      final flash = f[base + CoreLayout.efFlash] > 0;
      if (kind > 0.5 && kind < 1.5) {
        scratch.flyers[flyerCount * 2] = x;
        scratch.flyers[flyerCount * 2 + 1] = y;
        flyerCount++;
        if (flash) {
          scratch.flashFlyers[flashFlyerCount * 2] = x;
          scratch.flashFlyers[flashFlyerCount * 2 + 1] = y;
          flashFlyerCount++;
        }
      } else if (kind > 1.5) {
        scratch.brutes[bruteCount * 2] = x;
        scratch.brutes[bruteCount * 2 + 1] = y;
        bruteCount++;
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

    final outline = Paint()
      ..color = K2Palette.ink.withValues(alpha: 0.9)
      ..strokeCap = StrokeCap.square;

    // Crawlers: chunky orange squares with a dark outline.
    if (crawlerCount > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.crawlers.buffer, 0, crawlerCount * 2),
        outline..strokeWidth = 36,
      );
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.crawlers.buffer, 0, crawlerCount * 2),
        Paint()
          ..color = K2Palette.enemyCrawler
          ..strokeWidth = 27
          ..strokeCap = StrokeCap.square,
      );
    }
    // Flyers: glowing purple orbs.
    if (flyerCount > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.flyers.buffer, 0, flyerCount * 2),
        Paint()
          ..color = K2Palette.ink.withValues(alpha: 0.9)
          ..strokeWidth = 31
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.flyers.buffer, 0, flyerCount * 2),
        Paint()
          ..color = K2Palette.enemyFlyer
          ..strokeWidth = 22
          ..strokeCap = StrokeCap.round,
      );
    }
    // Brutes: big red blocks.
    if (bruteCount > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.brutes.buffer, 0, bruteCount * 2),
        Paint()
          ..color = K2Palette.ink.withValues(alpha: 0.9)
          ..strokeWidth = 68
          ..strokeCap = StrokeCap.square,
      );
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.brutes.buffer, 0, bruteCount * 2),
        Paint()
          ..color = K2Palette.enemyBrute
          ..strokeWidth = 56
          ..strokeCap = StrokeCap.square,
      );
    }
    // Hit flash on top.
    final flashPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..strokeCap = StrokeCap.square;
    if (flashCrawlerCount > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.flashCrawlers.buffer, 0, flashCrawlerCount * 2),
        flashPaint..strokeWidth = 27,
      );
    }
    if (flashFlyerCount > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.flashFlyers.buffer, 0, flashFlyerCount * 2),
        flashPaint
          ..strokeWidth = 22
          ..strokeCap = StrokeCap.round,
      );
    }
    if (flashBruteCount > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.flashBrutes.buffer, 0, flashBruteCount * 2),
        flashPaint
          ..strokeWidth = 56
          ..strokeCap = StrokeCap.square,
      );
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
      scratch.trails[trailCount * 4 + 2] = x - vx * 0.022;
      scratch.trails[trailCount * 4 + 3] = y - vy * 0.022;
      trailCount++;
    }
    if (trailCount > 0) {
      canvas.drawRawPoints(
        PointMode.lines,
        Float32List.view(scratch.trails.buffer, 0, trailCount * 4),
        Paint()
          ..color = K2Palette.bullet.withValues(alpha: 0.5)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    if (count > 0) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.bullets.buffer, 0, count * 2),
        Paint()
          ..color = K2Palette.ink.withValues(alpha: 0.75)
          ..strokeWidth = 16
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.view(scratch.bullets.buffer, 0, count * 2),
        Paint()
          ..color = K2Palette.bullet
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _paintPlayer(Canvas canvas, Float32List f, double time) {
    final px = f[CoreLayout.pfX];
    final py = f[CoreLayout.pfY];
    final aimX = f[CoreLayout.pfAimX];
    final aimY = f[CoreLayout.pfAimY];
    final invuln = f[CoreLayout.pfInvuln];
    final dashT = f[CoreLayout.pfDashT];
    final dashDir = (f[CoreLayout.pfVx] >= 0) ? 1.0 : -1.0;
    final muzzle = f[CoreLayout.pfMuzzle];

    // Dash afterimages.
    if (dashT > 0) {
      for (var i = 1; i <= 3; i++) {
        final ghost = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(px - dashDir * i * 16, py), width: 32, height: 52),
          const Radius.circular(10),
        );
        canvas.drawRRect(ghost, Paint()..color = K2Palette.accent.withValues(alpha: 0.22 - i * 0.05));
      }
    }

    // Body: dark outline, bright fill, visor, and a gun that points at the aim vector.
    final flicker = invuln > 0 && (math.sin(time * 42.0) > 0.2);
    final bodyOuter = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(px, py), width: 38, height: 58),
      const Radius.circular(12),
    );
    canvas.drawRRect(bodyOuter, Paint()..color = K2Palette.ink.withValues(alpha: flicker ? 0.55 : 0.95));
    final bodyInner = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(px, py), width: 32, height: 52),
      const Radius.circular(9),
    );
    canvas.drawRRect(
      bodyInner,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFFB9F6FF), const Color(0xFF4DD9F5)],
        ).createShader(Rect.fromCenter(center: Offset(px, py), width: 32, height: 52)),
    );
    // Visor.
    final facing = f[CoreLayout.pfFacing] >= 0 ? 1.0 : -1.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(px + facing * 5, py - 9), width: 15, height: 8),
        const Radius.circular(4),
      ),
      Paint()..color = K2Palette.ink.withValues(alpha: 0.85),
    );

    // Gun.
    canvas.save();
    canvas.translate(px, py - 8);
    canvas.rotate(math.atan2(aimY, aimX));
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(2, -7, 40, 14), const Radius.circular(5)),
      Paint()..color = K2Palette.ink,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(5, -4.5, 34, 9), const Radius.circular(3)),
      Paint()..color = K2Palette.accentWarm,
    );
    if (muzzle > 0) {
      final strength = (muzzle / 0.07).clamp(0.0, 1.0).toDouble();
      canvas.drawCircle(
        const Offset(44, 0),
        10 + 8 * strength,
        Paint()..color = const Color(0xFFFFF1C2).withValues(alpha: 0.55 * strength),
      );
      canvas.drawCircle(
        const Offset(44, 0),
        5 + 3 * strength,
        Paint()..color = Colors.white.withValues(alpha: 0.9 * strength),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => false;
}
