import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/ranch.dart';
import '../../theme/app_theme.dart';

/// Maps ranch meters (origin at the ranch center) to map-world pixels.
class MapGeometry {
  MapGeometry(this.radiusM) : viewHalf = math.max(radiusM + 280, 620.0);

  static const worldSize = 1000.0;

  final double radiusM;

  /// Half the side of the mapped square, in meters.
  final double viewHalf;

  double get k => worldSize / (2 * viewHalf);
  Offset get center => const Offset(worldSize / 2, worldSize / 2);
  double get radiusPx => radiusM * k;

  Offset toWorld(Offset meters) => (meters + Offset(viewHalf, viewHalf)) * k;

  @override
  bool operator ==(Object other) => other is MapGeometry && other.radiusM == radiusM;

  @override
  int get hashCode => radiusM.hashCode;
}

// Map palette
const _grassIn = Color(0xFFBEE1A1);
const _pasture = Color(0xFF9DCF7C);
const _pastureStripe = Color(0xFFA9D88A);
const _road = Color(0xFFE8D2A4);
const _roadEdge = Color(0xFFD9BF8C);
const _fenceWood = Color(0xFFA2754A);
const _dirt = Color(0xFFDDBF8F);
const _water = Color(0xFF5DB8E3);
const _waterRim = Color(0xFF92D3EE);
const _treeDark = Color(0xFF4F9746);
const _treeLight = Color(0xFF6EBA5B);

/// Static top-down drawing of the ranch. Painted once, cached by a
/// RepaintBoundary; the animated bits live in [GeofenceOverlayPainter].
class RanchMapPainter extends CustomPainter {
  RanchMapPainter(this.geo);

  final MapGeometry geo;

  @override
  void paint(Canvas canvas, Size size) {
    final k = geo.k;
    final half = geo.viewHalf;
    final radius = geo.radiusM;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    final world = Rect.fromLTRB(-half, -half, half, half);
    final rnd = math.Random(5);

    // Dry land outside the fence.
    canvas.drawRect(world, Paint()..color = AppColors.dryGrass);
    final speckA = Paint()..color = const Color(0xFFD8C591);
    final speckB = Paint()..color = const Color(0xFFF0E4C2);
    for (var i = 0; i < 520; i++) {
      final p = Offset((rnd.nextDouble() * 2 - 1) * half, (rnd.nextDouble() * 2 - 1) * half);
      canvas.drawOval(
        Rect.fromCenter(center: p, width: 4 + rnd.nextDouble() * 7, height: 2 + rnd.nextDouble() * 4),
        i.isEven ? speckA : speckB,
      );
    }

    // Mesquite bushes and rocks scattered in the wild.
    for (var i = 0; i < 90; i++) {
      final p = Offset((rnd.nextDouble() * 2 - 1) * half, (rnd.nextDouble() * 2 - 1) * half);
      if (p.distance < radius + 18) continue;
      if (i % 5 == 0) {
        _rock(canvas, p, 5 + rnd.nextDouble() * 6);
      } else {
        _bush(canvas, p, 9 + rnd.nextDouble() * 9, rnd);
      }
    }

    // Irrigated land inside the geofence.
    canvas.drawCircle(Offset.zero, radius + 6, Paint()..color = const Color(0xFFD3E7B5));
    canvas.drawCircle(Offset.zero, radius, Paint()..color = _grassIn);

    // Access road from the north, crossing the fence.
    _roadRect(canvas, Rect.fromLTRB(-305, -half - 10, -275, -420));
    // Internal roads
    _roadRect(canvas, const Rect.fromLTRB(-440, -190, 440, -160));
    _roadRect(canvas, const Rect.fromLTRB(-440, 110, 440, 140));
    _roadRect(canvas, const Rect.fromLTRB(-160, -420, -130, -160));
    _roadRect(canvas, const Rect.fromLTRB(-15, -160, 15, 110));
    _roadRect(canvas, const Rect.fromLTRB(120, 140, 150, 420));

    for (final z in kRanchZones) {
      switch (z.kind) {
        case ZoneKind.pasture:
          _paddock(canvas, z.rect, rnd);
        case ZoneKind.house:
          _house(canvas, z.rect);
        case ZoneKind.corral:
          _corral(canvas, z.rect);
        case ZoneKind.pond:
          _pondZone(canvas, z.rect, rnd);
      }
    }

    // Shade trees along the main road.
    for (final x in const [-400.0, -330.0, -60.0, 60.0, 200.0, 330.0, 400.0]) {
      _tree(canvas, Offset(x, -150), 14);
    }
    for (final x in const [-360.0, -200.0, 40.0, 260.0]) {
      _tree(canvas, Offset(x, 150), 12);
    }

    // Zone labels
    final fontPx = 23 / k;
    for (final z in kRanchZones) {
      _label(canvas, z.name, Offset(z.rect.center.dx, z.rect.top + 26), fontPx);
    }
  }

  void _roadRect(Canvas canvas, Rect r) {
    canvas.drawRect(r.inflate(2), Paint()..color = _roadEdge);
    canvas.drawRect(r, Paint()..color = _road);
  }

  void _fence(Canvas canvas, RRect r) {
    canvas.drawRRect(
      r,
      Paint()
        ..color = _fenceWood
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final post = Paint()..color = const Color(0xFF7E5634);
    final metric = (Path()..addRRect(r)).computeMetrics().first;
    for (var d = 0.0; d < metric.length; d += 28) {
      final pos = metric.getTangentForOffset(d)!.position;
      canvas.drawRect(Rect.fromCenter(center: pos, width: 5, height: 5), post);
    }
  }

  void _paddock(Canvas canvas, Rect rect, math.Random rnd) {
    final r = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    canvas.drawRRect(r, Paint()..color = _pasture);
    canvas.save();
    canvas.clipRRect(r);
    final stripe = Paint()..color = _pastureStripe;
    for (var y = rect.top; y < rect.bottom; y += 38) {
      canvas.drawRect(Rect.fromLTWH(rect.left, y, rect.width, 19), stripe);
    }
    final tuft = Paint()..color = const Color(0xFF86C267);
    for (var i = 0; i < 40; i++) {
      final p = Offset(rect.left + rnd.nextDouble() * rect.width, rect.top + rnd.nextDouble() * rect.height);
      canvas.drawCircle(p, 2.5 + rnd.nextDouble() * 2.5, tuft);
    }
    canvas.restore();
    // Water trough in one corner
    final trough = Rect.fromLTWH(rect.right - 52, rect.bottom - 26, 34, 11);
    canvas.drawRRect(
      RRect.fromRectAndRadius(trough.inflate(2), const Radius.circular(4)),
      Paint()..color = const Color(0xFF8A9499),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(trough, const Radius.circular(3)), Paint()..color = _water);
    _fence(canvas, r);
  }

  void _house(Canvas canvas, Rect rect) {
    final r = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    canvas.drawRRect(r, Paint()..color = const Color(0xFFA9D88B));
    // Driveway to the access road
    canvas.drawRect(Rect.fromLTRB(-305, rect.top, -275, rect.top + 90), Paint()..color = const Color(0xFFD9D2C3));
    // House roof, two pitches + shadow
    final house = Rect.fromCenter(center: rect.center.translate(-6, 12), width: 104, height: 70);
    canvas.drawRRect(
      RRect.fromRectAndRadius(house.shift(const Offset(6, 7)), const Radius.circular(4)),
      Paint()..color = Colors.black.withValues(alpha: 0.12),
    );
    canvas.drawRect(
      Rect.fromLTRB(house.left, house.top, house.right, house.center.dy),
      Paint()..color = const Color(0xFFD25142),
    );
    canvas.drawRect(
      Rect.fromLTRB(house.left, house.center.dy, house.right, house.bottom),
      Paint()..color = const Color(0xFFAE3B30),
    );
    canvas.drawLine(
      Offset(house.left, house.center.dy),
      Offset(house.right, house.center.dy),
      Paint()
        ..color = const Color(0xFF8C2F28)
        ..strokeWidth = 3,
    );
    // Chimney
    canvas.drawRect(Rect.fromLTWH(house.right - 26, house.top + 8, 10, 10), Paint()..color = const Color(0xFF7D6E60));
    // Pickup truck
    final truck = Rect.fromLTWH(-298, rect.top + 40, 16, 30);
    canvas.drawRRect(
      RRect.fromRectAndRadius(truck, const Radius.circular(4)),
      Paint()..color = const Color(0xFF3F7FC1),
    );
    canvas.drawRect(Rect.fromLTWH(truck.left + 2.5, truck.top + 5, 11, 6), Paint()..color = const Color(0xFFBFE2F5));
    // Vegetable garden
    final garden = Rect.fromLTWH(rect.left + 18, rect.bottom - 62, 70, 46);
    canvas.drawRRect(
      RRect.fromRectAndRadius(garden, const Radius.circular(6)),
      Paint()..color = const Color(0xFF9C6B45),
    );
    final sprout = Paint()..color = const Color(0xFF6CC25A);
    for (var y = garden.top + 8; y < garden.bottom - 4; y += 10) {
      for (var x = garden.left + 7; x < garden.right - 4; x += 9) {
        canvas.drawCircle(Offset(x, y), 3, sprout);
      }
    }
    for (final p in [
      rect.topLeft.translate(26, 28),
      rect.topRight.translate(-24, 30),
      rect.bottomRight.translate(-30, -28),
      rect.topLeft.translate(70, 22),
    ]) {
      _tree(canvas, p, 16);
    }
    _fence(canvas, r);
  }

  void _corral(Canvas canvas, Rect rect) {
    final r = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    canvas.drawRRect(r, Paint()..color = _dirt);
    // Barn with a metal roof
    final barn = Rect.fromLTWH(rect.left + 26, rect.top + 50, 170, 96);
    canvas.drawRect(barn.shift(const Offset(7, 8)), Paint()..color = Colors.black.withValues(alpha: 0.12));
    canvas.drawRect(barn, Paint()..color = const Color(0xFFAEB7BB));
    final rib = Paint()
      ..color = const Color(0xFF959FA4)
      ..strokeWidth = 2;
    for (var x = barn.left + 10; x < barn.right; x += 12) {
      canvas.drawLine(Offset(x, barn.top), Offset(x, barn.bottom), rib);
    }
    canvas.drawLine(
      Offset(barn.left, barn.center.dy),
      Offset(barn.right, barn.center.dy),
      Paint()
        ..color = const Color(0xFF7F898E)
        ..strokeWidth = 4,
    );
    // Pens
    final pens = Rect.fromLTRB(rect.left + 230, rect.top + 40, rect.right - 30, rect.bottom - 30);
    final rail = Paint()
      ..color = _fenceWood
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    canvas.drawRect(pens, rail);
    for (var i = 1; i < 3; i++) {
      final x = pens.left + pens.width * i / 3;
      canvas.drawLine(Offset(x, pens.top), Offset(x, pens.bottom), rail);
    }
    // Feed trough along the pens
    final feed = Rect.fromLTWH(pens.left + 10, pens.bottom - 18, pens.width - 20, 9);
    canvas.drawRRect(RRect.fromRectAndRadius(feed, const Radius.circular(3)), Paint()..color = const Color(0xFF8B5E3C));
    canvas.drawRRect(
      RRect.fromRectAndRadius(feed.deflate(2), const Radius.circular(2)),
      Paint()..color = const Color(0xFF9CCB5E),
    );
    // Hay bales
    final hay = Paint()..color = const Color(0xFFEBC965);
    final swirl = Paint()
      ..color = const Color(0xFFC9A443)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final p in [
      const Offset(0, 0),
      const Offset(18, 0),
      const Offset(36, 0),
      const Offset(9, 16),
      const Offset(27, 16),
    ]) {
      final c = Offset(rect.left + 46, rect.bottom - 50) + p;
      canvas.drawCircle(c, 8.5, hay);
      canvas.drawCircle(c, 4.5, swirl);
    }
    _fence(canvas, r);
  }

  void _pondZone(Canvas canvas, Rect rect, math.Random rnd) {
    final r = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    canvas.drawRRect(r, Paint()..color = const Color(0xFFA6D58A));
    final c = rect.center.translate(18, 8);
    final pond = Path();
    const n = 10;
    final pts = [
      for (var i = 0; i < n; i++)
        c +
            Offset.fromDirection(
              i / n * math.pi * 2,
              1,
            ).scale(92 + math.sin(i * 1.7) * 14, 78 + math.cos(i * 2.3) * 12),
    ];
    pond.moveTo((pts.last.dx + pts.first.dx) / 2, (pts.last.dy + pts.first.dy) / 2);
    for (var i = 0; i < n; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % n];
      pond.quadraticBezierTo(a.dx, a.dy, (a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    }
    pond.close();
    canvas.drawPath(
      pond,
      Paint()
        ..color = _waterRim
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14,
    );
    canvas.drawPath(pond, Paint()..color = _water);
    canvas.drawOval(Rect.fromCenter(center: c, width: 90, height: 70), Paint()..color = const Color(0xFF4AA6D6));
    final pad = Paint()..color = const Color(0xFF5FAE5A);
    canvas.drawCircle(c.translate(-40, 22), 7, pad);
    canvas.drawCircle(c.translate(-28, 34), 5, pad);
    canvas.drawCircle(c.translate(46, -26), 6, pad);
    // Windmill water tank
    final tank = rect.topLeft.translate(40, 64);
    canvas.drawCircle(tank, 16, Paint()..color = const Color(0xFF9AA6AB));
    canvas.drawCircle(tank, 12.5, Paint()..color = const Color(0xFF7FC6E8));
    _fence(canvas, r);
  }

  void _tree(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(c.translate(r * 0.25, r * 0.3), r, Paint()..color = Colors.black.withValues(alpha: 0.12));
    canvas.drawCircle(c, r, Paint()..color = _treeDark);
    canvas.drawCircle(c.translate(-r * 0.3, -r * 0.3), r * 0.5, Paint()..color = _treeLight);
  }

  void _bush(Canvas canvas, Offset c, double r, math.Random rnd) {
    canvas.drawCircle(c.translate(r * 0.3, r * 0.35), r, Paint()..color = const Color(0x22000000));
    final dark = Paint()..color = const Color(0xFF8C9A56);
    final light = Paint()..color = const Color(0xFFA3B068);
    canvas.drawCircle(c, r, dark);
    canvas.drawCircle(c.translate(r * 0.6, -r * 0.2), r * 0.7, dark);
    canvas.drawCircle(c.translate(-r * 0.15, -r * 0.3), r * 0.45, light);
  }

  void _rock(Canvas canvas, Offset c, double r) {
    canvas.drawOval(
      Rect.fromCenter(center: c.translate(1.5, 2), width: r * 2.2, height: r * 1.6),
      Paint()..color = const Color(0x22000000),
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: r * 2.2, height: r * 1.6),
      Paint()..color = const Color(0xFFB9B0A0),
    );
    canvas.drawOval(
      Rect.fromCenter(center: c.translate(-r * 0.3, -r * 0.25), width: r, height: r * 0.6),
      Paint()..color = const Color(0xFFD3CBBE),
    );
  }

  void _label(Canvas canvas, String text, Offset center, double fontSize) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: AppText.family,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: AppColors.inkSoft,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pad = Offset(fontSize * 0.7, fontSize * 0.38);
    final box = Rect.fromCenter(center: center, width: tp.width + pad.dx * 2, height: tp.height + pad.dy * 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box.shift(Offset(0, fontSize * 0.12)), Radius.circular(box.height)),
      Paint()..color = Colors.black.withValues(alpha: 0.08),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(box.height)),
      Paint()..color = Colors.white.withValues(alpha: 0.94),
    );
    tp.paint(canvas, box.topLeft + pad);
  }

  @override
  bool shouldRepaint(RanchMapPainter old) => old.geo != geo;
}

/// Animated layer on top of the map: radar sweep, geofence and base station.
class GeofenceOverlayPainter extends CustomPainter {
  GeofenceOverlayPainter({required this.time, required this.geo}) : super(repaint: time);

  final ValueListenable<double> time;
  final MapGeometry geo;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final c = geo.center;
    final r = geo.radiusPx;

    // Radar sweep
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * 0.55);
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = SweepGradient(
          colors: [
            AppColors.green.withValues(alpha: 0),
            AppColors.green.withValues(alpha: 0),
            AppColors.green.withValues(alpha: 0.2),
          ],
          stops: const [0, 0.86, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
    );
    canvas.restore();

    // Breathing outer glow
    final pulse = (t % 2.6) / 2.6;
    canvas.drawCircle(
      c,
      r + pulse * 26,
      Paint()
        ..color = AppColors.green.withValues(alpha: 0.35 * (1 - pulse))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Marching-ants geofence line
    final outline = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final dash = Paint()
      ..color = AppColors.greenDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;
    final circumference = 2 * math.pi * r;
    final count = (circumference / 22).floor();
    final step = 2 * math.pi / count;
    final offset = (t * 0.06) % step;
    final rect = Rect.fromCircle(center: c, radius: r);
    for (var i = 0; i < count; i++) {
      final a = i * step + offset;
      canvas.drawArc(rect, a, step * 0.55, false, outline);
    }
    for (var i = 0; i < count; i++) {
      final a = i * step + offset;
      canvas.drawArc(rect, a, step * 0.55, false, dash);
    }

    // Perimeter tag at the top of the circle
    final tp = TextPainter(
      text: TextSpan(
        text: 'Perímetro · ${geo.radiusM.round()} m',
        style: TextStyle(fontFamily: AppText.family, fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final tagCenter = c.translate(0, -r);
    final box = Rect.fromCenter(center: tagCenter, width: tp.width + 26, height: tp.height + 12);
    canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(box.height)), Paint()..color = AppColors.greenDark);
    tp.paint(canvas, box.topLeft + const Offset(13, 6));

    // GPS base station at the center
    for (var i = 0; i < 3; i++) {
      final ph = ((t / 2.4) + i / 3) % 1;
      canvas.drawCircle(
        c,
        10 + ph * 46,
        Paint()
          ..color = AppColors.sky.withValues(alpha: 0.5 * (1 - ph))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }
    canvas.drawCircle(c, 15, Paint()..color = Colors.white);
    canvas.drawCircle(c, 11, Paint()..color = AppColors.sky);
    final icon = Icons.cell_tower_rounded;
    final ip = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: 15, color: Colors.white),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    ip.paint(canvas, c - Offset(ip.width / 2, ip.height / 2));
  }

  @override
  bool shouldRepaint(GeofenceOverlayPainter old) => old.geo != geo;
}

/// Small static map used in cards: geofence, paddocks and cow dots.
class MiniRanchMapPainter extends CustomPainter {
  MiniRanchMapPainter({required this.radiusM, required this.points, this.highlight, this.pulse})
    : super(repaint: pulse);

  final double radiusM;

  /// Cow positions in meters with their in-range flag.
  final List<(Offset, bool)> points;

  /// Optional position to emphasize (the cow being viewed).
  final (Offset, bool)? highlight;
  final ValueListenable<double>? pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final viewHalf = math.max(radiusM * 1.25, 700.0);
    final k = size.shortestSide / (2 * viewHalf);
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)));
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.dryGrass);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    canvas.drawCircle(Offset.zero, radiusM, Paint()..color = _grassIn);
    for (final z in kRanchZones) {
      final color = switch (z.kind) {
        ZoneKind.pasture => _pasture,
        ZoneKind.house => const Color(0xFFA9D88B),
        ZoneKind.corral => _dirt,
        ZoneKind.pond => const Color(0xFFA6D58A),
      };
      canvas.drawRRect(RRect.fromRectAndRadius(z.rect.deflate(6), const Radius.circular(22)), Paint()..color = color);
      if (z.kind == ZoneKind.pond) {
        canvas.drawOval(
          Rect.fromCenter(center: z.rect.center.translate(18, 8), width: 180, height: 150),
          Paint()..color = _water,
        );
      }
    }
    canvas.drawCircle(
      Offset.zero,
      radiusM,
      Paint()
        ..color = AppColors.greenDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 / k,
    );
    for (final (p, inside) in points) {
      canvas.drawCircle(p, 4.2 / k, Paint()..color = Colors.white);
      canvas.drawCircle(p, 3 / k, Paint()..color = inside ? AppColors.green : AppColors.red);
    }
    final h = highlight;
    if (h != null) {
      final color = h.$2 ? AppColors.green : AppColors.red;
      final ph = pulse == null ? 0.0 : (pulse!.value % 1.8) / 1.8;
      canvas.drawCircle(h.$1, (8 + ph * 16) / k, Paint()..color = color.withValues(alpha: 0.35 * (1 - ph)));
      canvas.drawCircle(h.$1, 7.5 / k, Paint()..color = Colors.white);
      canvas.drawCircle(h.$1, 5.5 / k, Paint()..color = color);
    }
    canvas.drawCircle(Offset.zero, 3.5 / k, Paint()..color = AppColors.sky);
  }

  @override
  bool shouldRepaint(MiniRanchMapPainter old) => true;
}
