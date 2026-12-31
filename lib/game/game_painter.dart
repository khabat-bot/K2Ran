import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import '../core/core_layout.dart';
import '../core/core_library.dart';

/// Reusable float buffers for batching thousands of enemies into one draw call.
class RenderScratch {
  RenderScratch()
      : crawlers = Float32List(CoreLayout.maxEnemies * 2),
        flyers = Float32List(CoreLayout.maxEnemies * 2),
        brutes = Float32List(CoreLayout.maxEnemies * 2),
        bullets = Float32List(CoreLayout.maxBullets * 2),
        particles = Float32List(CoreLayout.maxParticles * 2);

  final Float32List crawlers;
  final Float32List flyers;
  final Float32List brutes;
  final Float32List bullets;
  final Float32List particles;
}

/// Placeholder-shape renderer. Reads the core's f32 buffer directly and draws
/// every entity as a cheap batched point (or rect for the level).
class GamePainter extends CustomPainter {
  GamePainter({required this.world, required this.scratch, required Listenable repaint})
      : super(repaint: repaint);

  final CoreWorld world;
  final RenderScratch scratch;

  static const _bg = Color(0xFF070B18);
  static const _room = Color(0xFF101A30);
  static const _floor = Color(0xFF283450);
  static const _platform = Color(0xFF3B4D72);
  static const _gateLocked = Color(0xFF6E2A3A);
  static const _gateOpen = Color(0xFF2FD37A);
  static const _player = Color(0xFF4DE1FF);
  static const _gun = Color(0xFFFFD166);
  static const _crawler = Color(0xFFFF8A3D);
  static const _flyer = Color(0xFFC06BFF);
  static const _brute = Color(0xFFFF4D6D);
  static const _bullet = Color(0xFFFFE066);
  static const _particle = Color(0xFFB9C7E6);

  @override
  void paint(Canvas canvas, Size size) {
    final f = world.floats;
    final ints = world.ints;
    final roomW = f[CoreLayout.pfRoomW];
    final roomH = f[CoreLayout.pfRoomH];
    if (roomW <= 0 || roomH <= 0) return;

    final scale = math.min(size.width / roomW, size.height / roomH);
    final ox = (size.width - roomW * scale) / 2;
    final oy = (size.height - roomH * scale) / 2;

    canvas.drawRect(Offset.zero & size, Paint()..color = _bg);
    final roomRect = Rect.fromLTWH(ox, oy, roomW * scale, roomH * scale);
    canvas.drawRect(roomRect, Paint()..color = _room);

    // Floor.
    final floorY = roomH - CoreLayout.floorH;
    canvas.drawRect(
      Rect.fromLTWH(ox, oy + floorY * scale, roomW * scale, CoreLayout.floorH * scale),
      Paint()..color = _floor,
    );

    // Platforms.
    final platformPaint = Paint()..color = _platform;
    final platCount = ints[CoreLayout.piPlatforms];
    for (var i = 0; i < platCount; i++) {
      final base = CoreLayout.fPlatforms + i * CoreLayout.platformStride;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          ox + f[base] * scale,
          oy + f[base + 1] * scale,
          f[base + 2] * scale,
          f[base + 3] * scale,
        ),
        Radius.circular(5 * scale),
      );
      canvas.drawRRect(rect, platformPaint);
    }

    // Gate.
    final gateOpen = ints[CoreLayout.piGateOpen] != 0;
    final gateRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        ox + f[CoreLayout.pfGateX] * scale,
        oy + f[CoreLayout.pfGateY] * scale,
        f[CoreLayout.pfGateW] * scale,
        f[CoreLayout.pfGateH] * scale,
      ),
      Radius.circular(8 * scale),
    );
    canvas.drawRRect(gateRect, Paint()..color = gateOpen ? _gateOpen : _gateLocked);
    if (gateOpen) {
      final t = f[CoreLayout.pfTime];
      final pulse = (math.sin(t * 6.0) + 1.0) * 0.5;
      canvas.drawRRect(
        gateRect.deflate(6 * scale),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.25 + 0.35 * pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * scale,
      );
    }

    // Enemies batched by kind.
    var crawlerCount = 0;
    var flyerCount = 0;
    var bruteCount = 0;
    final enemyCount = ints[CoreLayout.piEnemies];
    for (var i = 0; i < enemyCount; i++) {
      final base = CoreLayout.fEnemies + i * CoreLayout.enemyStride;
      final x = ox + f[base + CoreLayout.efX] * scale;
      final y = oy + f[base + CoreLayout.efY] * scale;
      final kind = f[base + CoreLayout.efKind];
      if (kind > 0.5 && kind < 1.5) {
        scratch.flyers[flyerCount * 2] = x;
        scratch.flyers[flyerCount * 2 + 1] = y;
        flyerCount++;
      } else if (kind > 1.5) {
        scratch.brutes[bruteCount * 2] = x;
        scratch.brutes[bruteCount * 2 + 1] = y;
        bruteCount++;
      } else {
        scratch.crawlers[crawlerCount * 2] = x;
        scratch.crawlers[crawlerCount * 2 + 1] = y;
        crawlerCount++;
      }
    }
    if (crawlerCount > 0) {
      _drawPoints(canvas, scratch.crawlers, crawlerCount, _crawler, 26 * scale);
    }
    if (flyerCount > 0) {
      _drawPoints(canvas, scratch.flyers, flyerCount, _flyer, 24 * scale);
    }
    if (bruteCount > 0) {
      _drawPoints(canvas, scratch.brutes, bruteCount, _brute, 56 * scale);
    }

    // Bullets.
    var bulletCount = 0;
    final bullets = ints[CoreLayout.piBullets];
    for (var i = 0; i < bullets; i++) {
      final base = CoreLayout.fBullets + i * CoreLayout.bulletStride;
      scratch.bullets[bulletCount * 2] = ox + f[base] * scale;
      scratch.bullets[bulletCount * 2 + 1] = oy + f[base + 1] * scale;
      bulletCount++;
    }
    if (bulletCount > 0) {
      _drawPoints(canvas, scratch.bullets, bulletCount, _bullet, 12 * scale);
    }

    // Particles.
    var particleCount = 0;
    final particles = ints[CoreLayout.piParticles];
    for (var i = 0; i < particles; i++) {
      final base = CoreLayout.fParticles + i * CoreLayout.particleStride;
      scratch.particles[particleCount * 2] = ox + f[base] * scale;
      scratch.particles[particleCount * 2 + 1] = oy + f[base + 1] * scale;
      particleCount++;
    }
    if (particleCount > 0) {
      _drawPoints(canvas, scratch.particles, particleCount, _particle.withValues(alpha: 0.7), 8 * scale);
    }

    // Player (blinks while invulnerable).
    final invuln = f[CoreLayout.pfInvuln];
    final time = f[CoreLayout.pfTime];
    final blink = invuln > 0 && (time * 18).floor() % 2 == 0;
    if (!blink) {
      final px = ox + f[CoreLayout.pfX] * scale;
      final py = oy + f[CoreLayout.pfY] * scale;
      final body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(px, py), width: 32 * scale, height: 52 * scale),
        Radius.circular(9 * scale),
      );
      canvas.drawRRect(body, Paint()..color = _player);
      final ax = f[CoreLayout.pfAimX];
      final ay = f[CoreLayout.pfAimY];
      canvas.drawLine(
        Offset(px, py - 8 * scale),
        Offset(px + ax * 38 * scale, py - 8 * scale + ay * 38 * scale),
        Paint()
          ..color = _gun
          ..strokeWidth = 7 * scale
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawPoints(Canvas canvas, Float32List buf, int count, Color color, double width) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.square;
    final view = Float32List.view(buf.buffer, 0, count * 2);
    canvas.drawRawPoints(PointMode.points, view, paint);
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => false;
}
