import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'cow_art.dart';
import 'scene_clock.dart';

/// Sky and ground colors that follow the real time of day.
class ScenePalette {
  const ScenePalette({
    required this.skyTop,
    required this.skyBottom,
    required this.sun,
    required this.mountain,
    required this.hillBack,
    required this.meadowTop,
    required this.meadowBottom,
    required this.tuft,
    required this.night,
  });

  final Color skyTop;
  final Color skyBottom;
  final Color sun;
  final Color mountain;
  final Color hillBack;
  final Color meadowTop;
  final Color meadowBottom;
  final Color tuft;

  /// 0 during the day, 1 at night.
  final double night;

  bool get isDark => night > 0.5;

  static const day = ScenePalette(
    skyTop: Color(0xFF63BDEB),
    skyBottom: Color(0xFFD9F1FA),
    sun: Color(0xFFFFD45A),
    mountain: Color(0xFFB4D7CF),
    hillBack: Color(0xFF9ACF7C),
    meadowTop: Color(0xFF8DCD6C),
    meadowBottom: Color(0xFF6CB453),
    tuft: Color(0xFF5A9F45),
    night: 0,
  );

  static const dusk = ScenePalette(
    skyTop: Color(0xFFEE8A62),
    skyBottom: Color(0xFFFBD69E),
    sun: Color(0xFFFFB24A),
    mountain: Color(0xFFC9A9A3),
    hillBack: Color(0xFF8FBF6E),
    meadowTop: Color(0xFF86BE62),
    meadowBottom: Color(0xFF659F4A),
    tuft: Color(0xFF527F3A),
    night: 0.15,
  );

  static const nightTime = ScenePalette(
    skyTop: Color(0xFF15213F),
    skyBottom: Color(0xFF3D4C78),
    sun: Color(0xFFF4F1DC),
    mountain: Color(0xFF4E5D80),
    hillBack: Color(0xFF3F6B4E),
    meadowTop: Color(0xFF3E7148),
    meadowBottom: Color(0xFF2F5A38),
    tuft: Color(0xFF2A4E31),
    night: 1,
  );

  static ScenePalette forTime(DateTime t) {
    final h = t.hour + t.minute / 60;
    if (h >= 6 && h < 17.5) return day;
    if (h >= 17.5 && h < 19.75) return dusk;
    return nightTime;
  }

  Color tone(Color c, [double strength = 0.5]) =>
      night == 0 ? c : Color.lerp(c, const Color(0xFF1B2747), night * strength)!;
}

// ---------------------------------------------------------------------------
// Shared drawing pieces
// ---------------------------------------------------------------------------

void _drawSky(Canvas canvas, Size size, ScenePalette p) {
  canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [p.skyTop, p.skyBottom],
      ).createShader(Offset.zero & size),
  );
}

void _drawStars(Canvas canvas, Size size, double t) {
  final rnd = math.Random(7);
  for (var i = 0; i < 46; i++) {
    final pos = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.5);
    final a = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * (1.2 + rnd.nextDouble() * 2) + i));
    canvas.drawCircle(pos, 0.8 + rnd.nextDouble() * 1.2, Paint()..color = Colors.white.withValues(alpha: a));
  }
}

void _drawSun(Canvas canvas, Offset c, double r, ScenePalette p, double t) {
  if (p.isDark) {
    canvas.drawCircle(
      c,
      r * 2.6,
      Paint()
        ..shader = RadialGradient(colors: [p.sun.withValues(alpha: 0.25), p.sun.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c, radius: r * 2.6)),
    );
    final moon = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        moon,
        Path()..addOval(Rect.fromCircle(center: c.translate(r * 0.55, -r * 0.3), radius: r * 0.9)),
      ),
      Paint()..color = p.sun,
    );
    return;
  }
  canvas.drawCircle(
    c,
    r * 3,
    Paint()
      ..shader = RadialGradient(colors: [p.sun.withValues(alpha: 0.45), p.sun.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: c, radius: r * 3)),
  );
  final ray = Paint()
    ..color = p.sun.withValues(alpha: 0.75)
    ..strokeWidth = r * 0.14
    ..strokeCap = StrokeCap.round;
  final spin = t * 0.25;
  for (var i = 0; i < 12; i++) {
    final a = spin + i * math.pi / 6;
    final pulse = 1 + 0.08 * math.sin(t * 2 + i);
    canvas.drawLine(
      c + Offset.fromDirection(a, r * 1.35),
      c + Offset.fromDirection(a, r * (1.62 + (i.isEven ? 0.12 : 0)) * pulse),
      ray,
    );
  }
  canvas.drawCircle(c, r, Paint()..color = p.sun);
  canvas.drawCircle(c.translate(-r * 0.25, -r * 0.25), r * 0.55, Paint()..color = Colors.white.withValues(alpha: 0.25));
}

void _drawCloud(Canvas canvas, Offset o, double r, Paint paint) {
  final path = Path()
    ..addOval(Rect.fromCircle(center: o, radius: r))
    ..addOval(Rect.fromCircle(center: o.translate(r * 0.95, -r * 0.45), radius: r * 0.95))
    ..addOval(Rect.fromCircle(center: o.translate(r * 1.9, -r * 0.05), radius: r * 0.8))
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(o.dx - r * 0.2, o.dy - r * 0.1, o.dx + r * 2.4, o.dy + r * 0.85),
        Radius.circular(r * 0.6),
      ),
    );
  canvas.drawPath(path, paint);
}

void _drawClouds(Canvas canvas, Size size, double t, ScenePalette p, {int count = 4}) {
  const specs = [
    // y fraction, radius fraction, speed px/s, x offset fraction
    (0.12, 0.05, 9.0, 0.05),
    (0.26, 0.038, 14.0, 0.55),
    (0.07, 0.03, 6.0, 0.8),
    (0.34, 0.045, 11.0, 0.3),
  ];
  final paint = Paint()..color = Colors.white.withValues(alpha: p.isDark ? 0.14 : 0.92);
  for (final (yf, rf, speed, xf) in specs.take(count)) {
    final r = size.width * rf * 1.3;
    final span = size.width + r * 4;
    final x = (xf * span + t * speed) % span - r * 2.6;
    _drawCloud(canvas, Offset(x, size.height * yf + r), r, paint);
  }
}

void _drawBirds(Canvas canvas, Size size, double t, ScenePalette p) {
  final paint = Paint()
    ..color = p.isDark ? Colors.white.withValues(alpha: 0.4) : const Color(0xFF3B4A5A).withValues(alpha: 0.75)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 3; i++) {
    final span = size.width + 80;
    final x = (i * 37 + t * (22 + i * 4)) % span - 40;
    final y = size.height * (0.16 + i * 0.05) + math.sin(t * 0.8 + i) * 6;
    final flap = math.sin(t * 9 + i * 1.7) * 4;
    final wing = 6.0 - i * 0.8;
    canvas.drawPath(
      Path()
        ..moveTo(x - wing, y - flap)
        ..quadraticBezierTo(x - wing / 2, y - 2, x, y)
        ..quadraticBezierTo(x + wing / 2, y - 2, x + wing, y - flap),
      paint,
    );
  }
}

Path _wavyBand(Size size, double Function(double x) topY) {
  final path = Path()..moveTo(0, size.height);
  for (var i = 0; i <= 32; i++) {
    final x = size.width * i / 32;
    path.lineTo(x, topY(x));
  }
  return path
    ..lineTo(size.width, size.height)
    ..close();
}

void _drawMountains(Canvas canvas, Size size, ScenePalette p, double baseY) {
  final w = size.width;
  const peaks = [0.0, 0.1, 0.2, 0.31, 0.43, 0.55, 0.66, 0.78, 0.9, 1.0];
  const heights = [0.6, 1.0, 0.7, 1.25, 0.8, 1.1, 0.75, 1.2, 0.85, 0.6];
  final path = Path()..moveTo(0, size.height);
  path.lineTo(0, baseY - heights[0] * size.height * 0.08);
  for (var i = 1; i < peaks.length; i++) {
    final px = peaks[i] * w;
    final py = baseY - heights[i] * size.height * 0.08;
    final prevX = peaks[i - 1] * w;
    path.quadraticBezierTo((prevX + px) / 2, py + size.height * 0.03, px, py);
  }
  path
    ..lineTo(w, size.height)
    ..close();
  canvas.drawPath(path, Paint()..color = p.mountain);
}

void _drawTree(Canvas canvas, Offset base, double s, double t, int seed, ScenePalette p) {
  final sway = math.sin(t * 0.9 + seed) * s * 0.06;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(base.dx - s * 0.09, base.dy - s * 0.55, s * 0.18, s * 0.55),
      Radius.circular(s * 0.05),
    ),
    Paint()..color = p.tone(const Color(0xFF8A5A3B)),
  );
  final dark = Paint()..color = p.tone(const Color(0xFF4C9443));
  final light = Paint()..color = p.tone(const Color(0xFF6DB65A));
  final top = base.translate(sway, -s * 0.85);
  canvas.drawCircle(top.translate(-s * 0.28, s * 0.12), s * 0.32, dark);
  canvas.drawCircle(top.translate(s * 0.28, s * 0.12), s * 0.32, dark);
  canvas.drawCircle(top.translate(0, -s * 0.12), s * 0.4, dark);
  canvas.drawCircle(top.translate(-s * 0.08, -s * 0.18), s * 0.24, light);
  canvas.drawCircle(top.translate(s * 0.2, 0), s * 0.16, light);
}

void _drawFence(Canvas canvas, Size size, double Function(double x) groundY, ScenePalette p, {double postH = 26}) {
  final post = Paint()..color = p.tone(const Color(0xFFA7794C));
  final rail = Paint()
    ..color = p.tone(const Color(0xFFC1925F))
    ..strokeWidth = postH * 0.14
    ..strokeCap = StrokeCap.round;
  final step = size.width / 11;
  Offset top(double x) => Offset(x, groundY(x) - postH);
  for (final f in const [0.25, 0.62]) {
    final path = Path()..moveTo(-4, groundY(0) - postH * (1 - f));
    for (var x = 0.0; x <= size.width + step; x += step / 2) {
      path.lineTo(x, groundY(x) - postH * (1 - f));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = rail.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = rail.strokeWidth,
    );
  }
  for (var x = step * 0.4; x < size.width + step; x += step) {
    final tp = top(x);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(tp.dx - postH * 0.1, tp.dy - 2, postH * 0.2, postH + 4),
        Radius.circular(postH * 0.06),
      ),
      post,
    );
  }
}

void _drawTufts(Canvas canvas, Rect area, double t, ScenePalette p, {int count = 40, int seed = 3}) {
  final rnd = math.Random(seed);
  final blade = Paint()
    ..color = p.tuft
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < count; i++) {
    final b = Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height);
    final hgt = 5 + rnd.nextDouble() * 6;
    final sway = math.sin(t * 1.6 + b.dx * 0.04) * 2;
    for (final dx in const [-3.0, 0.0, 3.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(b.dx + dx * 0.4, b.dy)
          ..quadraticBezierTo(b.dx + dx * 0.6, b.dy - hgt * 0.6, b.dx + dx + sway, b.dy - hgt * (dx == 0 ? 1.15 : 0.9)),
        blade,
      );
    }
  }
  const petals = [Color(0xFFFFFFFF), Color(0xFFFFE066), Color(0xFFFFA9C6), Color(0xFFC9B6FF)];
  for (var i = 0; i < count ~/ 2; i++) {
    final c = Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height);
    canvas.drawCircle(c, 2.2, Paint()..color = p.tone(petals[i % petals.length], 0.6));
    canvas.drawCircle(c, 0.9, Paint()..color = p.tone(const Color(0xFFF2A33A), 0.6));
  }
}

void _drawFireflies(Canvas canvas, Rect area, double t) {
  final rnd = math.Random(11);
  for (var i = 0; i < 14; i++) {
    final b = Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height);
    final pos = b + Offset(math.sin(t * 0.7 + i) * 10, math.cos(t * 0.9 + i * 2) * 6);
    final a = (math.sin(t * 2.2 + i * 1.3) * 0.5 + 0.5);
    canvas.drawCircle(pos, 5, Paint()..color = const Color(0xFFFFF27A).withValues(alpha: a * 0.25));
    canvas.drawCircle(pos, 1.6, Paint()..color = const Color(0xFFFFF7B0).withValues(alpha: a));
  }
}

void _drawWindmill(Canvas canvas, Offset base, double height, double t, ScenePalette p) {
  final top = base.translate(0, -height);
  final leg = Paint()
    ..color = p.tone(const Color(0xFF7D6E60))
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round;
  final spread = height * 0.16;
  canvas.drawLine(base.translate(-spread, 0), top, leg);
  canvas.drawLine(base.translate(spread, 0), top, leg);
  final brace = Paint()
    ..color = leg.color
    ..strokeWidth = 1.1;
  for (var i = 1; i <= 4; i++) {
    final f = i / 5;
    final y = base.dy - height * f;
    final half = spread * (1 - f);
    canvas.drawLine(Offset(base.dx - half, y), Offset(base.dx + half, y), brace);
    if (i < 4) {
      final y2 = base.dy - height * (i + 1) / 5;
      final half2 = spread * (1 - (i + 1) / 5);
      canvas.drawLine(Offset(base.dx - half, y), Offset(base.dx + half2, y2), brace);
    }
  }
  // Tail vane
  canvas.drawPath(
    Path()
      ..moveTo(top.dx, top.dy - 1)
      ..lineTo(top.dx + height * 0.32, top.dy - height * 0.06)
      ..lineTo(top.dx + height * 0.32, top.dy + height * 0.05)
      ..close(),
    Paint()..color = p.tone(const Color(0xFFD9D2C3)),
  );
  // Wheel
  final r = height * 0.22;
  final blade = Paint()..color = p.tone(const Color(0xFFF2EEE5));
  final edge = Paint()
    ..color = p.tone(const Color(0xFF9A8F80))
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;
  canvas.save();
  canvas.translate(top.dx - 2, top.dy);
  canvas.rotate(t * 1.4);
  for (var i = 0; i < 14; i++) {
    canvas.rotate(math.pi * 2 / 14);
    final path = Path()
      ..moveTo(0, -r * 0.25)
      ..lineTo(r, -r * 0.12)
      ..lineTo(r, r * 0.12)
      ..close();
    canvas.drawPath(path, blade);
    canvas.drawPath(path, edge);
  }
  canvas.drawCircle(Offset.zero, r * 0.16, Paint()..color = p.tone(const Color(0xFF7D6E60)));
  canvas.restore();
}

void _drawBarn(Canvas canvas, Rect r, ScenePalette p) {
  final red = p.tone(const Color(0xFFCB4A3C));
  final roof = p.tone(const Color(0xFF8C2F28));
  final white = p.tone(const Color(0xFFF7F1E6), 0.35);
  final roofH = r.height * 0.42;
  final bodyTop = r.top + roofH;
  // Body
  canvas.drawRect(Rect.fromLTRB(r.left, bodyTop, r.right, r.bottom), Paint()..color = red);
  // Gambrel roof
  final roofPath = Path()
    ..moveTo(r.left - r.width * 0.06, bodyTop + 2)
    ..lineTo(r.left + r.width * 0.08, r.top + roofH * 0.38)
    ..lineTo(r.center.dx, r.top)
    ..lineTo(r.right - r.width * 0.08, r.top + roofH * 0.38)
    ..lineTo(r.right + r.width * 0.06, bodyTop + 2)
    ..close();
  canvas.drawPath(roofPath, Paint()..color = roof);
  canvas.drawPath(
    roofPath,
    Paint()
      ..color = white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round,
  );
  // Hayloft window
  final loft = Rect.fromCenter(
    center: Offset(r.center.dx, r.top + roofH * 0.62),
    width: r.width * 0.2,
    height: roofH * 0.38,
  );
  canvas.drawRect(loft, Paint()..color = p.isDark ? const Color(0xFFFFD66B) : white);
  canvas.drawRect(
    loft.deflate(2.2),
    Paint()..color = p.isDark ? const Color(0xFFFFC23D) : p.tone(const Color(0xFF6B2520)),
  );
  // Door with the classic X
  final door = Rect.fromLTRB(
    r.center.dx - r.width * 0.2,
    bodyTop + (r.bottom - bodyTop) * 0.25,
    r.center.dx + r.width * 0.2,
    r.bottom,
  );
  canvas.drawRect(door, Paint()..color = p.tone(const Color(0xFFB13E33)));
  final frame = Paint()
    ..color = white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2;
  canvas.drawRect(door, frame);
  canvas.drawLine(door.topLeft, door.bottomRight, frame);
  canvas.drawLine(door.topRight, door.bottomLeft, frame);
}

void _drawSilo(Canvas canvas, Rect r, ScenePalette p) {
  final body = p.tone(const Color(0xFFDCD6CB));
  final dome = p.tone(const Color(0xFFB7AFA2));
  canvas.drawRect(Rect.fromLTRB(r.left, r.top + r.width / 2, r.right, r.bottom), Paint()..color = body);
  canvas.drawArc(Rect.fromLTWH(r.left, r.top, r.width, r.width), math.pi, math.pi, true, Paint()..color = dome);
  final band = Paint()
    ..color = p.tone(const Color(0xFFBDB5A8))
    ..strokeWidth = 1.4;
  for (var y = r.top + r.width; y < r.bottom; y += r.height * 0.14) {
    canvas.drawLine(Offset(r.left, y), Offset(r.right, y), band);
  }
}

void _drawPond(Canvas canvas, Rect r, double t, ScenePalette p) {
  canvas.drawOval(r.inflate(4), Paint()..color = p.tone(const Color(0xFF8C7A55), 0.4));
  canvas.drawOval(r, Paint()..color = p.tone(const Color(0xFF5DB8E3), 0.45));
  final shine = Paint()
    ..color = Colors.white.withValues(alpha: p.isDark ? 0.25 : 0.6)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 3; i++) {
    final cx = r.left + r.width * (0.25 + i * 0.22) + math.sin(t * 0.9 + i * 2) * r.width * 0.05;
    final cy = r.top + r.height * (0.35 + (i % 2) * 0.28);
    final len = r.width * 0.12;
    canvas.drawLine(Offset(cx - len / 2, cy), Offset(cx + len / 2, cy), shine);
  }
  // Lily pads
  final pad = Paint()..color = p.tone(const Color(0xFF5FAE5A));
  canvas.drawCircle(Offset(r.left + r.width * 0.72, r.top + r.height * 0.55), r.height * 0.13, pad);
  canvas.drawCircle(Offset(r.left + r.width * 0.8, r.top + r.height * 0.38), r.height * 0.09, pad);
}

double _grazeCurve(double t, double seed) {
  // Long stretches eating, short pauses looking around.
  final v = math.sin(t * 0.45 + seed);
  final eased = (v * 1.6).clamp(-1.0, 1.0) * 0.5 + 0.5;
  final nibble = eased > 0.9 ? math.sin(t * 9 + seed) * 0.05 : 0.0;
  return eased + nibble;
}

// ---------------------------------------------------------------------------
// Farm panorama (home, welcome, ranch profile)
// ---------------------------------------------------------------------------

class FarmScenePainter extends CustomPainter {
  FarmScenePainter({required this.time, required this.palette, this.walker = false, this.groundShift = 0})
    : super(repaint: time);

  final ValueListenable<double> time;
  final ScenePalette palette;

  /// Pushes the land down (as a fraction of the height) to leave more sky.
  final double groundShift;

  /// Adds a cow that slowly walks across the meadow.
  final bool walker;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width;
    final h = size.height;
    final p = palette;

    double backHill(double x) => h * 0.535 + h * 0.035 * math.sin(x / w * math.pi * 1.6 + 1.2);
    double meadow(double x) => h * 0.64 + h * 0.018 * math.sin(x / w * math.pi * 1.2 + 0.4);

    _drawSky(canvas, size, p);
    if (p.isDark) _drawStars(canvas, size, t);
    _drawSun(canvas, Offset(w * 0.66, h * 0.19), math.max(18, w * 0.055), p, t);
    _drawClouds(canvas, size, t, p);
    _drawBirds(canvas, size, t, p);

    canvas.save();
    canvas.translate(0, h * groundShift);
    _drawMountains(canvas, size, p, h * 0.5);

    canvas.drawPath(_wavyBand(size, backHill), Paint()..color = p.hillBack);
    _drawWindmill(canvas, Offset(w * 0.93, backHill(w * 0.93) + 4), h * 0.19, t, p);
    if (groundShift == 0) {
      _drawTree(canvas, Offset(w * 0.05, backHill(w * 0.05) + 6), h * 0.075, t, 1, p);
      _drawTree(canvas, Offset(w * 0.36, backHill(w * 0.36) + 6), h * 0.06, t, 2, p);
    }

    // Barn + silo sit right on the meadow line.
    final barnBase = meadow(w * 0.7) + 2;
    final barnW = w * 0.2;
    _drawSilo(canvas, Rect.fromLTRB(w * 0.815, barnBase - h * 0.19, w * 0.88, barnBase), p);
    _drawBarn(canvas, Rect.fromLTWH(w * 0.6, barnBase - h * 0.14, barnW, h * 0.14), p);
    _drawTree(canvas, Offset(w * 0.54, meadow(w * 0.54) + 4), h * 0.1, t, 3, p);

    // Meadow
    canvas.drawPath(
      _wavyBand(size, meadow),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.meadowTop, p.meadowBottom],
        ).createShader(Rect.fromLTWH(0, h * 0.6, w, h * 0.4)),
    );

    // Dirt road from the barn door
    final roadTop = Offset(w * 0.7, barnBase);
    canvas.drawPath(
      Path()
        ..moveTo(roadTop.dx - w * 0.03, roadTop.dy)
        ..quadraticBezierTo(w * 0.6, h * 0.82, w * 0.52, h * 1.02)
        ..lineTo(w * 0.7, h * 1.02)
        ..quadraticBezierTo(w * 0.7, h * 0.8, roadTop.dx + w * 0.03, roadTop.dy)
        ..close(),
      Paint()..color = p.tone(const Color(0xFFE2C48F)),
    );

    _drawFence(canvas, size, (x) => meadow(x) + h * 0.045, p, postH: h * 0.055);
    _drawPond(canvas, Rect.fromLTWH(-w * 0.04, h * 0.78, w * 0.3, h * 0.075), t, p);
    _drawTufts(canvas, Rect.fromLTWH(0, h * 0.7, w, h * 0.3), t, p, count: 34);

    final k = math.min(w, h * 1.1) / 400;
    void cow(String breed, double cx, double feetY, double s, double seed, {bool left = false, bool udder = true}) {
      final scale = s * k;
      paintCowSide(
        canvas,
        origin: Offset(cx - 60 * scale, feetY - 74 * scale),
        scale: scale,
        coat: CoatStyle.forBreed(breed),
        seed: seed.toInt(),
        graze: _grazeCurve(t, seed),
        tailSwing: math.sin(t * 2.3 + seed) * 6,
        facingLeft: left,
        udder: udder,
        night: p.night,
      );
    }

    cow('Jersey', w * 0.53, h * 0.775, 0.42, 4, left: true, udder: false);
    cow('Holstein', w * 0.27, h * 0.83, 0.64, 1);
    cow('Hereford', w * 0.8, h * 0.865, 0.7, 2.5, left: true);

    if (walker) {
      final scale = 0.72 * k;
      final span = w + 140 * scale;
      final x = (t * 16) % span - 120 * scale;
      paintCowSide(
        canvas,
        origin: Offset(x, h * 0.93 - 74 * scale),
        scale: scale,
        coat: CoatStyle.forBreed('Angus'),
        seed: 9,
        walkPhase: t * 4.2,
        tailSwing: math.sin(t * 2) * 5,
        udder: true,
        night: p.night,
      );
    }

    if (p.isDark) _drawFireflies(canvas, Rect.fromLTWH(0, h * 0.62, w, h * 0.35), t);
    canvas.restore();
  }

  @override
  bool shouldRepaint(FarmScenePainter old) =>
      old.palette != palette || old.walker != walker || old.groundShift != groundShift;
}

/// Self-animating farm panorama.
class FarmScene extends StatelessWidget {
  const FarmScene({super.key, required this.palette, this.walker = false, this.groundShift = 0});

  final ScenePalette palette;
  final bool walker;
  final double groundShift;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SceneClock(
        builder: (context, time) => CustomPaint(
          painter: FarmScenePainter(time: time, palette: palette, walker: walker, groundShift: groundShift),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Single-cow portrait (cow detail header)
// ---------------------------------------------------------------------------

class CowPortraitPainter extends CustomPainter {
  CowPortraitPainter({
    required this.time,
    required this.palette,
    required this.coat,
    required this.seed,
    required this.udder,
    required this.calf,
  }) : super(repaint: time);

  final ValueListenable<double> time;
  final ScenePalette palette;
  final CoatStyle coat;
  final int seed;
  final bool udder;
  final bool calf;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width;
    final h = size.height;
    final p = palette;

    double backHill(double x) => h * 0.56 + h * 0.04 * math.sin(x / w * math.pi * 1.4 + 2);
    double meadow(double x) => h * 0.66 + h * 0.02 * math.sin(x / w * math.pi + 0.8);

    _drawSky(canvas, size, p);
    if (p.isDark) _drawStars(canvas, size, t);
    _drawSun(canvas, Offset(w * 0.82, h * 0.3), math.max(16, w * 0.045), p, t);
    _drawClouds(canvas, size, t, p, count: 3);
    _drawBirds(canvas, size, t, p);
    _drawMountains(canvas, size, p, h * 0.54);
    canvas.drawPath(_wavyBand(size, backHill), Paint()..color = p.hillBack);
    _drawTree(canvas, Offset(w * 0.1, backHill(w * 0.1) + 8), h * 0.11, t, 4, p);
    _drawTree(canvas, Offset(w * 0.2, backHill(w * 0.2) + 10), h * 0.075, t, 5, p);
    _drawWindmill(canvas, Offset(w * 0.93, backHill(w * 0.93) + 4), h * 0.17, t, p);

    canvas.drawPath(
      _wavyBand(size, meadow),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.meadowTop, p.meadowBottom],
        ).createShader(Rect.fromLTWH(0, h * 0.62, w, h * 0.38)),
    );
    _drawFence(canvas, size, (x) => meadow(x) + h * 0.04, p, postH: h * 0.07);
    _drawTufts(canvas, Rect.fromLTWH(0, h * 0.72, w, h * 0.24), t, p, count: 26, seed: seed);

    var scale = math.min(w * 0.6 / 120, h * 0.48 / 80);
    if (calf) scale *= 0.72;
    final feetY = h * 0.9;
    paintCowSide(
      canvas,
      origin: Offset(w * 0.47 - 60 * scale, feetY - 74 * scale),
      scale: scale,
      coat: coat,
      seed: seed,
      graze: _grazeCurve(t, 0.7),
      tailSwing: math.sin(t * 2.1) * 7,
      udder: udder,
      night: p.night,
    );

    // A butterfly keeps the cow company.
    if (!p.isDark) {
      final b = Offset(w * 0.5 + math.sin(t * 0.55) * w * 0.32, h * 0.5 + math.cos(t * 0.9) * h * 0.1);
      final flap = math.sin(t * 14).abs();
      final wing = Paint()..color = const Color(0xFFFFA43A);
      canvas.save();
      canvas.translate(b.dx, b.dy);
      canvas.scale(0.35 + 0.65 * flap, 1);
      canvas.drawOval(const Rect.fromLTWH(-7, -5, 7, 6), wing);
      canvas.drawOval(const Rect.fromLTWH(0, -5, 7, 6), wing);
      canvas.drawOval(const Rect.fromLTWH(-5, 0, 5, 4), wing);
      canvas.drawOval(const Rect.fromLTWH(0, 0, 5, 4), wing);
      canvas.restore();
    } else {
      _drawFireflies(canvas, Rect.fromLTWH(0, h * 0.5, w, h * 0.4), t);
    }
  }

  @override
  bool shouldRepaint(CowPortraitPainter old) =>
      old.palette != palette || old.coat != coat || old.seed != seed || old.udder != udder || old.calf != calf;
}
