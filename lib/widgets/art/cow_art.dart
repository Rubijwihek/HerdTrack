import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/cow.dart';

/// Visual coat for each breed, used by every cow drawing in the app.
class CoatStyle {
  const CoatStyle({
    required this.base,
    this.spots,
    this.face,
    this.muzzle = const Color(0xFFF2B5A4),
    this.muzzleRing,
    this.horns = false,
    this.droopyEars = false,
    this.hump = false,
    this.speckled = false,
  });

  final Color base;
  final Color? spots;
  final Color? face;
  final Color muzzle;
  final Color? muzzleRing;
  final bool horns;
  final bool droopyEars;
  final bool hump;
  final bool speckled;

  static const _white = Color(0xFFF8F5EE);
  static const _black = Color(0xFF2A2626);

  static CoatStyle forBreed(String breed) => switch (breed) {
    'Holstein' => const CoatStyle(base: _white, spots: _black),
    'Jersey' => const CoatStyle(
      base: Color(0xFFC98B55),
      muzzle: Color(0xFF3A2C25),
      muzzleRing: Color(0xFFF1E3CF),
      horns: true,
    ),
    'Suizo Pardo' => const CoatStyle(
      base: Color(0xFF9E8C7B),
      muzzle: Color(0xFF3B3430),
      muzzleRing: Color(0xFFEDE6DD),
      horns: true,
    ),
    'Angus' => const CoatStyle(base: _black, muzzle: Color(0xFF433C3B)),
    'Hereford' => const CoatStyle(base: Color(0xFFA44A2C), face: _white, horns: true),
    'Charolais' => const CoatStyle(base: Color(0xFFEFE2C6), muzzle: Color(0xFFEFB9A6)),
    'Brahman' => const CoatStyle(
      base: Color(0xFFCFCAC2),
      muzzle: Color(0xFF4A4542),
      droopyEars: true,
      hump: true,
      horns: true,
    ),
    'Simmental' => const CoatStyle(base: Color(0xFFC27434), spots: _white, face: _white, horns: true),
    'Beefmaster' => const CoatStyle(base: Color(0xFF9A4F2C), muzzle: Color(0xFF5B3A2C), hump: true),
    'Brangus' => const CoatStyle(base: _black, muzzle: Color(0xFF433C3B), droopyEars: true, hump: true),
    'Gyr' => const CoatStyle(
      base: Color(0xFFA0502E),
      spots: Color(0xFFEDD9C8),
      muzzle: Color(0xFF4A3A33),
      droopyEars: true,
      hump: true,
      horns: true,
      speckled: true,
    ),
    _ => const CoatStyle(base: Color(0xFF7A5233), spots: Color(0xFFEEE1CF), muzzle: Color(0xFF4A3A33), horns: true),
  };
}

Color _shade(Color c, double amount) => Color.lerp(c, Colors.black, amount)!;

/// Smooth irregular blob, used for coat patches.
Path _blob(Offset center, double radius, math.Random rnd, {int points = 7, double squash = 0.8}) {
  final pts = <Offset>[
    for (var i = 0; i < points; i++)
      () {
        final a = i / points * math.pi * 2 + rnd.nextDouble() * 0.3;
        final r = radius * (0.75 + rnd.nextDouble() * 0.45);
        return center + Offset(math.cos(a) * r, math.sin(a) * r * squash);
      }(),
  ];
  final path = Path();
  final start = (pts.last + pts.first) / 2;
  path.moveTo(start.dx, start.dy);
  for (var i = 0; i < pts.length; i++) {
    final p = pts[i];
    final m = (p + pts[(i + 1) % pts.length]) / 2;
    path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
  }
  return path..close();
}

void _paintPatches(Canvas canvas, Path clip, Rect area, CoatStyle coat, int seed, {int count = 3}) {
  final spots = coat.spots;
  if (spots == null) return;
  final rnd = math.Random(seed);
  canvas.save();
  canvas.clipPath(clip);
  final paint = Paint()..color = spots;
  if (coat.speckled) {
    for (var i = 0; i < 26; i++) {
      final c = Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height);
      canvas.drawCircle(c, area.shortestSide * (0.025 + rnd.nextDouble() * 0.03), paint);
    }
  } else {
    for (var i = 0; i < count; i++) {
      final c = Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height);
      canvas.drawPath(_blob(c, area.shortestSide * (0.22 + rnd.nextDouble() * 0.16), rnd), paint);
    }
  }
  canvas.restore();
}

// ---------------------------------------------------------------------------
// Front-facing head, used for avatars and map markers.
// ---------------------------------------------------------------------------

class CowFacePainter extends CustomPainter {
  CowFacePainter({required this.coat, required this.seed, this.noseRing = false, this.blink = 0});

  final CoatStyle coat;
  final int seed;
  final bool noseRing;

  /// 0 = eyes open, 1 = closed.
  final double blink;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100;
    canvas.save();
    canvas.translate((size.width - 100 * s) / 2, (size.height - 100 * s) / 2 + 4 * s);
    canvas.scale(s);

    final base = Paint()..color = coat.base;
    final dark = Paint()..color = _shade(coat.base, 0.18);
    final pink = Paint()..color = const Color(0xFFF2A9A0);

    // Horns
    if (coat.horns) {
      final horn = Paint()
        ..color = const Color(0xFFEDE3CC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        Path()
          ..moveTo(36, 24)
          ..quadraticBezierTo(26, 22, 24, 9),
        horn,
      );
      canvas.drawPath(
        Path()
          ..moveTo(64, 24)
          ..quadraticBezierTo(74, 22, 76, 9),
        horn,
      );
    }

    // Ears
    void ear(bool left) {
      canvas.save();
      if (!left) {
        canvas.translate(100, 0);
        canvas.scale(-1, 1);
      }
      if (coat.droopyEars) {
        canvas.translate(25, 36);
        canvas.rotate(0.95);
        canvas.drawOval(const Rect.fromLTWH(-2, -8, 36, 16), dark);
        canvas.drawOval(const Rect.fromLTWH(4, -4, 24, 8), pink);
      } else {
        canvas.translate(26, 38);
        canvas.rotate(-0.3);
        canvas.drawOval(const Rect.fromLTWH(-26, -8, 30, 16), base);
        canvas.drawOval(const Rect.fromLTWH(-21, -4, 20, 8), pink);
      }
      canvas.restore();
    }

    ear(true);
    ear(false);

    // Yellow ear tag on the animal's left ear (viewer's right).
    final tagCenter = coat.droopyEars ? const Offset(80, 64) : const Offset(88, 46);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: tagCenter, width: 10, height: 12), const Radius.circular(3)),
      Paint()..color = const Color(0xFFF5C431),
    );
    canvas.drawCircle(tagCenter.translate(0, -3), 1.3, Paint()..color = const Color(0xFFB58A10));

    // Head
    final head = Path()
      ..moveTo(50, 15)
      ..cubicTo(70, 15, 78, 26, 77, 44)
      ..cubicTo(76, 58, 72, 68, 66, 76)
      ..lineTo(34, 76)
      ..cubicTo(28, 68, 24, 58, 23, 44)
      ..cubicTo(22, 26, 30, 15, 50, 15)
      ..close();
    canvas.drawPath(head, base);
    _paintPatches(canvas, head, const Rect.fromLTWH(20, 12, 60, 50), coat, seed, count: 2);

    final face = coat.face;
    if (face != null) {
      canvas.save();
      canvas.clipPath(head);
      canvas.drawPath(
        Path()
          ..moveTo(42, 12)
          ..cubicTo(32, 30, 36, 50, 31, 70)
          ..lineTo(69, 70)
          ..cubicTo(64, 50, 68, 30, 58, 12)
          ..close(),
        Paint()..color = face,
      );
      canvas.restore();
    }

    // Tuft
    final tuft = Paint()..color = face ?? _shade(coat.base, 0.08);
    canvas.drawCircle(const Offset(44, 18), 5, tuft);
    canvas.drawCircle(const Offset(50, 15), 5.5, tuft);
    canvas.drawCircle(const Offset(56, 18), 5, tuft);

    // Cheeks
    final blush = Paint()..color = const Color(0xFFFF8F8F).withValues(alpha: 0.28);
    canvas.drawCircle(const Offset(31, 58), 5, blush);
    canvas.drawCircle(const Offset(69, 58), 5, blush);

    // Eyes
    for (final x in const [38.0, 62.0]) {
      final c = Offset(x, 45);
      if (blink > 0.5) {
        canvas.drawLine(
          c.translate(-4.5, 0.5),
          c.translate(4.5, 0.5),
          Paint()
            ..color = const Color(0xFF1E1A18)
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round,
        );
      } else {
        canvas.drawCircle(c, 6.6, Paint()..color = Colors.white);
        canvas.drawCircle(c.translate(0, 0.6), 4.8, Paint()..color = const Color(0xFF1E1A18));
        canvas.drawCircle(c.translate(-1.6, -1.2), 1.6, Paint()..color = Colors.white);
      }
    }

    // Muzzle
    final ring = coat.muzzleRing;
    if (ring != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTRB(24, 54, 76, 86), const Radius.circular(16)),
        Paint()..color = ring,
      );
    }
    final muzzleRect = RRect.fromRectAndRadius(const Rect.fromLTRB(27, 57, 73, 83), const Radius.circular(13));
    canvas.drawRRect(muzzleRect, Paint()..color = coat.muzzle);
    final nostril = Paint()..color = _shade(coat.muzzle, 0.35);
    canvas.drawOval(Rect.fromCenter(center: const Offset(41, 68), width: 6, height: 8), nostril);
    canvas.drawOval(Rect.fromCenter(center: const Offset(59, 68), width: 6, height: 8), nostril);
    canvas.drawPath(
      Path()
        ..moveTo(45, 76.5)
        ..quadraticBezierTo(50, 79.5, 55, 76.5),
      Paint()
        ..color = _shade(coat.muzzle, 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    if (noseRing) {
      canvas.drawCircle(
        const Offset(50, 76),
        5.5,
        Paint()
          ..color = const Color(0xFFE2B33C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CowFacePainter old) =>
      old.coat != coat || old.seed != seed || old.blink != blink || old.noseRing != noseRing;
}

const _avatarTints = [
  Color(0xFFE3F1DC),
  Color(0xFFFCEFD6),
  Color(0xFFE0EEF9),
  Color(0xFFF1E6F6),
  Color(0xFFFBE4DC),
  Color(0xFFE8EFD5),
];

Color avatarTintFor(String id) => _avatarTints[id.hashCode.abs() % _avatarTints.length];

/// Circular cow portrait for lists, cards and markers.
class CowAvatar extends StatelessWidget {
  const CowAvatar({
    super.key,
    required this.cow,
    this.size = 52,
    this.ringColor,
    this.ringWidth = 2.5,
    this.square = false,
  });

  final Cow cow;
  final double size;
  final Color? ringColor;
  final double ringWidth;
  final bool square;

  @override
  Widget build(BuildContext context) {
    return CowFaceBadge(
      breed: cow.breed,
      seed: cow.id.hashCode,
      noseRing: cow.category == CowCategory.toro,
      background: avatarTintFor(cow.id),
      size: size,
      ringColor: ringColor,
      ringWidth: ringWidth,
      square: square,
    );
  }
}

class CowFaceBadge extends StatelessWidget {
  const CowFaceBadge({
    super.key,
    required this.breed,
    required this.seed,
    required this.background,
    this.size = 52,
    this.noseRing = false,
    this.ringColor,
    this.ringWidth = 2.5,
    this.square = false,
  });

  final String breed;
  final int seed;
  final Color background;
  final double size;
  final bool noseRing;
  final Color? ringColor;
  final double ringWidth;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final ring = ringColor;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        shape: square ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: square ? BorderRadius.circular(size * 0.3) : null,
        border: ring == null ? null : Border.all(color: ring, width: ringWidth),
      ),
      padding: EdgeInsets.all(size * 0.08),
      child: CustomPaint(
        painter: CowFacePainter(coat: CoatStyle.forBreed(breed), seed: seed, noseRing: noseRing),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Side view, used inside the animated scenes.
// ---------------------------------------------------------------------------

/// Paints a cow standing on the ground in a 120x80 unit box whose top-left is
/// [origin]. [graze] goes from 0 (head up) to 1 (eating grass).
void paintCowSide(
  Canvas canvas, {
  required Offset origin,
  required double scale,
  required CoatStyle coat,
  int seed = 0,
  double graze = 0,
  double tailSwing = 0,
  double? walkPhase,
  bool udder = false,
  bool facingLeft = false,
  bool collar = true,
  double night = 0,
}) {
  canvas.save();
  canvas.translate(origin.dx, origin.dy);
  if (facingLeft) {
    canvas.translate(120 * scale, 0);
    canvas.scale(-1, 1);
  }
  canvas.scale(scale);

  Color tone(Color c) => night == 0 ? c : Color.lerp(c, const Color(0xFF1B2747), night * 0.45)!;

  final base = Paint()..color = tone(coat.base);
  final far = Paint()..color = tone(_shade(coat.base, 0.22));
  final hoof = Paint()..color = tone(const Color(0xFF3A2E28));

  // Ground shadow
  canvas.drawOval(const Rect.fromLTWH(10, 72, 100, 8), Paint()..color = Colors.black.withValues(alpha: 0.13));

  final bob = walkPhase == null ? 0.0 : math.sin(walkPhase * 2).abs() * 0.8;
  final swing = walkPhase == null ? 0.0 : math.sin(walkPhase) * 0.32;

  void leg(double x, double angle, Paint paint) {
    canvas.save();
    canvas.translate(x + 4, 46);
    canvas.rotate(angle);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -2, 8, 28), const Radius.circular(3.5)), paint);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4.4, 22, 8.8, 5.5), const Radius.circular(2)), hoof);
    canvas.restore();
  }

  // Far legs
  leg(30, -swing, far);
  leg(84, swing, far);

  // Tail
  final tailEnd = Offset(9 + tailSwing, 58);
  canvas.drawPath(
    Path()
      ..moveTo(16, 28 - bob)
      ..quadraticBezierTo(6 + tailSwing * 0.3, 40, tailEnd.dx, tailEnd.dy),
    Paint()
      ..color = tone(_shade(coat.base, 0.1))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawOval(
    Rect.fromCenter(center: tailEnd.translate(0, 3), width: 6, height: 9),
    Paint()..color = tone(_shade(coat.base, 0.45)),
  );

  canvas.save();
  canvas.translate(0, -bob);

  // Body
  final body = Path()
    ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(14, 21, 96, 54), const Radius.circular(17)));
  canvas.drawPath(body, base);
  if (coat.spots != null) {
    final paint = Paint()..color = tone(coat.spots!);
    canvas.save();
    canvas.clipPath(body);
    final rnd = math.Random(seed);
    if (coat.speckled) {
      for (var i = 0; i < 40; i++) {
        canvas.drawCircle(
          Offset(14 + rnd.nextDouble() * 82, 21 + rnd.nextDouble() * 33),
          1 + rnd.nextDouble() * 1.4,
          paint,
        );
      }
    } else {
      for (var i = 0; i < 4; i++) {
        canvas.drawPath(
          _blob(Offset(20 + rnd.nextDouble() * 70, 22 + rnd.nextDouble() * 28), 9 + rnd.nextDouble() * 6, rnd),
          paint,
        );
      }
    }
    canvas.restore();
  }
  if (coat.hump) {
    canvas.drawOval(const Rect.fromLTWH(70, 13, 18, 14), base);
  }
  if (udder) {
    canvas.drawOval(const Rect.fromLTWH(30, 49, 17, 10), Paint()..color = tone(const Color(0xFFF2B0A6)));
    final teat = Paint()..color = tone(const Color(0xFFE79A90));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(34, 57, 2.6, 4), const Radius.circular(1.3)), teat);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(41, 57, 2.6, 4), const Radius.circular(1.3)), teat);
  }
  canvas.restore();

  // Near legs
  leg(22, swing, base);
  leg(76, -swing, base);

  // Head + neck pivot around the shoulders.
  canvas.save();
  canvas.translate(88, 32 - bob);
  canvas.rotate(graze * 1.15);

  // Neck
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-10, -10, 16, 13), const Radius.circular(9)), base);

  if (collar) {
    canvas.drawLine(
      const Offset(7, -9),
      const Offset(4, 13),
      Paint()
        ..color = tone(const Color(0xFF2F6FB0))
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 11, 8, 7), const Radius.circular(2)),
      Paint()..color = tone(const Color(0xFF39424A)),
    );
    canvas.drawCircle(const Offset(4, 14.5), 1.2, Paint()..color = const Color(0xFF7CFC8A));
  }

  // Ear
  if (coat.droopyEars) {
    canvas.drawOval(const Rect.fromLTWH(10, -9, 7, 16), Paint()..color = tone(_shade(coat.base, 0.1)));
  } else {
    canvas.save();
    canvas.translate(12, -11);
    canvas.rotate(-0.45);
    canvas.drawOval(const Rect.fromLTWH(-12, -3.5, 14, 7), base);
    canvas.drawOval(const Rect.fromLTWH(-9, -1.8, 8, 3.6), Paint()..color = tone(const Color(0xFFF2A9A0)));
    canvas.restore();
  }
  // Ear tag
  canvas.drawRRect(
    RRect.fromRectAndRadius(const Rect.fromLTWH(1, -13, 4.5, 5.5), const Radius.circular(1.2)),
    Paint()..color = tone(const Color(0xFFF5C431)),
  );

  if (coat.horns) {
    canvas.drawPath(
      Path()
        ..moveTo(16, -14)
        ..quadraticBezierTo(18, -22, 13, -25),
      Paint()
        ..color = tone(const Color(0xFFEDE3CC))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  // Head
  final head = Path()
    ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(10, -16, 36, 6), const Radius.circular(10)));
  canvas.drawPath(head, base);
  if (coat.face != null) {
    canvas.save();
    canvas.clipPath(head);
    canvas.drawOval(const Rect.fromLTRB(18, -19, 40, 9), Paint()..color = tone(coat.face!));
    canvas.restore();
  }
  // Muzzle
  canvas.drawRRect(
    RRect.fromRectAndRadius(const Rect.fromLTRB(28, -8, 40, 8), const Radius.circular(6)),
    Paint()..color = tone(coat.muzzle),
  );
  canvas.drawOval(const Rect.fromLTWH(35, -4, 2.6, 3.4), Paint()..color = tone(_shade(coat.muzzle, 0.4)));
  // Eye
  canvas.drawCircle(const Offset(22, -7), 2.6, Paint()..color = Colors.white);
  canvas.drawCircle(const Offset(22.6, -6.8), 1.9, Paint()..color = const Color(0xFF1E1A18));
  canvas.restore();

  canvas.restore();
}
