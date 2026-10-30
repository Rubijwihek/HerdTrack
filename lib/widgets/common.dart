import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Shrinks slightly while pressed — the tactile feel used across the app.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.96});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    required this.tint,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color color;
  final Color tint;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: dense ? 12 : 14, color: color), SizedBox(width: dense ? 3 : 4)],
          Text(
            label,
            style: AppText.label(dense ? 11 : 12, color: color, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class RangePill extends StatelessWidget {
  const RangePill({super.key, required this.inside, this.dense = false});

  final bool inside;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return StatusPill(
      label: inside ? 'En rango' : 'Fuera de rango',
      color: inside ? AppColors.green : AppColors.red,
      tint: inside ? AppColors.greenLight : AppColors.redLight,
      icon: inside ? Icons.verified_rounded : Icons.wrong_location_rounded,
      dense: dense,
    );
  }
}

class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 44,
    this.background = Colors.white,
    this.foreground = AppColors.ink,
    this.badge,
    this.shadow = true,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color background;
  final Color foreground;
  final int? badge;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.9,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: background,
              shape: BoxShape.circle,
              boxShadow: shadow ? AppShadows.soft : null,
            ),
            child: Icon(icon, color: foreground, size: size * 0.48),
          ),
          if (badge != null && badge! > 0)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: AppColors.red,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$badge',
                  style: AppText.label(10, color: Colors.white, weight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// White rounded card with an optional header row.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.title,
    this.icon,
    this.iconColor = AppColors.green,
    this.iconTint = AppColors.greenLight,
    this.trailing,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final String? title;
  final IconData? icon;
  final Color iconColor;
  final Color iconTint;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(26),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: iconTint, borderRadius: BorderRadius.circular(11)),
                    child: Icon(icon, size: 19, color: iconColor),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(child: Text(title!, style: AppText.title(17))),
                ?trailing,
              ],
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

/// Fades and slides its child in once, after [delay].
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = const Offset(0, 24),
    this.duration = const Duration(milliseconds: 520),
  });

  final Widget child;
  final Duration delay;
  final Offset offset;
  final Duration duration;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);
  late final _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(offset: widget.offset * (1 - _curve.value), child: child),
      ),
      child: widget.child,
    );
  }
}

/// Counts up to [value] whenever it changes.
class AnimatedNumber extends StatelessWidget {
  const AnimatedNumber({super.key, required this.value, required this.style, this.decimals = 0, this.suffix = ''});

  final double value;
  final TextStyle style;
  final int decimals;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.toStringAsFixed(decimals)}$suffix', style: style),
    );
  }
}

class PulseDot extends StatefulWidget {
  const PulseDot({super.key, this.color = AppColors.leaf, this.size = 8});

  final Color color;
  final double size;

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s * 2.4,
      height: s * 2.4,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: s + s * 1.4 * _c.value,
              height: s + s * 1.4 * _c.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: 0.45 * (1 - _c.value)),
              ),
            ),
            Container(
              width: s,
              height: s,
              decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
            ),
          ],
        ),
      ),
    );
  }
}

class RingPainter extends CustomPainter {
  RingPainter({required this.progress, required this.color, required this.track, this.stroke = 8});

  final double progress;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0, 1),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(RingPainter old) => old.progress != progress || old.color != color;
}

/// Line chart with a soft gradient fill; [reveal] animates it in from the left.
class SparklinePainter extends CustomPainter {
  SparklinePainter({required this.values, required this.color, this.reveal = 1, this.dots = false, this.labels});

  final List<double> values;
  final Color color;
  final double reveal;
  final bool dots;
  final List<String>? labels;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final labelH = labels == null ? 0.0 : 18.0;
    final inset = dots ? 6.0 : 4.0;
    final chart = Rect.fromLTWH(inset, 6, size.width - inset * 2, size.height - 12 - labelH);
    final lo = values.reduce(math.min);
    final hi = values.reduce(math.max);
    final span = (hi - lo).abs() < 1e-6 ? 1.0 : hi - lo;
    final pts = [
      for (var i = 0; i < values.length; i++)
        Offset(
          chart.left + chart.width * i / (values.length - 1),
          chart.bottom - (values[i] - lo) / span * chart.height,
        ),
    ];

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1];
      final b = pts[i];
      final mx = (a.dx + b.dx) / 2;
      line.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * reveal, size.height));
    final fill = Path.from(line)
      ..lineTo(pts.last.dx, chart.bottom + 6)
      ..lineTo(pts.first.dx, chart.bottom + 6)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
        ).createShader(chart),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    if (dots) {
      for (final p in pts) {
        canvas.drawCircle(p, 4.2, Paint()..color = Colors.white);
        canvas.drawCircle(p, 2.8, Paint()..color = color);
      }
    } else {
      canvas.drawCircle(pts.last, 4, Paint()..color = color);
    }
    canvas.restore();

    final ls = labels;
    if (ls != null) {
      for (var i = 0; i < ls.length && i < pts.length; i++) {
        final tp = TextPainter(
          text: TextSpan(text: ls[i], style: AppText.label(10.5)),
          textDirection: TextDirection.ltr,
        )..layout();
        final x = (pts[i].dx - tp.width / 2).clamp(0.0, size.width - tp.width);
        tp.paint(canvas, Offset(x, size.height - tp.height));
      }
    }
  }

  @override
  bool shouldRepaint(SparklinePainter old) => old.values != values || old.reveal != reveal || old.color != color;
}

/// Horizontal scroller of choice chips.
class ChipChoice<T> extends StatelessWidget {
  const ChipChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.padding = EdgeInsets.zero,
    this.wrap = false,
  });

  final List<T> options;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;
  final EdgeInsets padding;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final o in options) _Chip(label: label(o), selected: o == selected, onTap: () => onSelected(o)),
    ];
    if (wrap) {
      return Padding(
        padding: padding,
        child: Wrap(spacing: 8, runSpacing: 8, children: chips),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [for (final c in chips) Padding(padding: const EdgeInsets.only(right: 8), child: c)],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.greenDark : AppColors.card,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? AppColors.greenDark : AppColors.line),
        ),
        child: Text(
          label,
          style: AppText.label(13.5, color: selected ? Colors.white : AppColors.inkSoft, weight: FontWeight.w700),
        ),
      ),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = 'Eliminar',
  bool destructive = true,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Cancelar', style: AppText.label(15, color: AppColors.inkSoft)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: destructive ? AppColors.red : AppColors.green,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            confirm,
            style: AppText.label(15, color: Colors.white, weight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Big pill-shaped primary action.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = AppColors.greenDark,
    this.foreground = Colors.white,
    this.expand = true,
    this.height = 56,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color color;
  final Color foreground;
  final bool expand;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: height,
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: onTap == null ? AppColors.muted : color,
          borderRadius: BorderRadius.circular(height / 2),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, color: foreground, size: 20), const SizedBox(width: 8)],
            Text(label, style: AppText.title(16, color: foreground)),
          ],
        ),
      ),
    );
  }
}

IconData batteryIcon(int level) {
  if (level <= 20) return Icons.battery_alert_rounded;
  if (level <= 45) return Icons.battery_3_bar_rounded;
  if (level <= 80) return Icons.battery_5_bar_rounded;
  return Icons.battery_full_rounded;
}

/// Fades in a cream band behind the status bar once [child] (a scroll view)
/// scrolls past [threshold], so content never collides with the clock.
class ScrollScrim extends StatefulWidget {
  const ScrollScrim({super.key, required this.child, this.threshold = 4, this.color = AppColors.cream});

  final Widget child;
  final double threshold;
  final Color color;

  @override
  State<ScrollScrim> createState() => _ScrollScrimState();
}

class _ScrollScrimState extends State<ScrollScrim> {
  var _visible = false;

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      final v = n.metrics.pixels > widget.threshold;
      if (v != _visible) setState(() => _visible = v);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.child),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + 14,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _visible ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.72, 1],
                    colors: [widget.color, widget.color, widget.color.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
