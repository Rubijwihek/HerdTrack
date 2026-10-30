import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_nav.dart';
import '../data/herd_store.dart';
import '../models/cow.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/art/cow_art.dart';
import '../widgets/art/farm_scene.dart';
import '../widgets/common.dart';
import '../widgets/map/ranch_map.dart';
import 'cow_detail_screen.dart';
import 'cow_form_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = HerdScope.of(context);
    final now = DateTime.now();
    final palette = ScenePalette.forTime(now);
    final top = MediaQuery.paddingOf(context).top;
    final alerts = store.alerts;

    // One scroll child (not slivers) so the sheet paints on top of the scene.
    return ScrollScrim(
      threshold: 430,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            SizedBox(
              height: 500,
              child: Stack(
                children: [
                  Positioned.fill(child: FarmScene(palette: palette, groundShift: 0.06)),
                  Positioned(
                    top: top + 6,
                    left: 20,
                    right: 20,
                    child: _HeroHeader(
                      store: store,
                      palette: palette,
                      alertCount: alerts.where((a) => a.severity <= 1).length,
                    ),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -34),
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
                ),
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 5,
                        decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(3)),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: Text('Resumen del hato', style: AppText.title(22))),
                        Text(fmtLongToday(now), style: AppText.label(13)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _StatsGrid(store: store),
                    const SizedBox(height: 28),
                    _AlertsSection(alerts: alerts),
                    const SizedBox(height: 28),
                    Text('Accesos rápidos', style: AppText.title(20)),
                    const SizedBox(height: 14),
                    _QuickActions(store: store),
                    _CalvingSection(store: store),
                    _MilkSection(store: store),
                    const SizedBox(height: 110),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.store, required this.palette, required this.alertCount});

  final HerdStore store;
  final ScenePalette palette;
  final int alertCount;

  @override
  Widget build(BuildContext context) {
    final ranch = store.ranch;
    final ink = palette.isDark ? Colors.white : AppColors.ink;
    final soft = palette.isDark ? Colors.white70 : AppColors.inkSoft;
    final weather = palette.isDark
        ? ('14°', 'Despejado', Icons.nightlight_round)
        : palette.night > 0
        ? ('22°', 'Atardecer', Icons.wb_twilight_rounded)
        : ('27°', 'Soleado', Icons.wb_sunny_rounded);

    return FadeSlideIn(
      offset: const Offset(0, -12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Glass(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.location_on_rounded, size: 17, color: AppColors.green),
                    const SizedBox(width: 5),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 210),
                      child: Text(ranch.name, style: AppText.title(14), overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              CircleButton(
                icon: Icons.notifications_rounded,
                badge: alertCount,
                onTap: () => _showAllAlerts(context, store.alerts),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '${greetingFor(DateTime.now())}, ${ranch.owner}',
            style: AppText.title(17, color: soft, weight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              AnimatedNumber(
                value: store.insideCount.toDouble(),
                style: AppText.display(68, color: ink),
              ),
              Text(' /${store.cows.length}', style: AppText.title(28, color: soft)),
            ],
          ),
          Text(
            'vacas dentro del perímetro',
            style: AppText.body(15, color: ink, weight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Glass(
                child: Row(
                  children: [
                    PulseDot(color: store.simulating ? AppColors.leaf : AppColors.muted, size: 7),
                    const SizedBox(width: 2),
                    Text(
                      store.simulating ? 'GPS en vivo' : 'GPS en pausa',
                      style: AppText.label(12.5, color: AppColors.ink),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Glass(
                child: Row(
                  children: [
                    Icon(weather.$3, size: 16, color: AppColors.amber),
                    const SizedBox(width: 6),
                    Text('${weather.$1} · ${weather.$2}', style: AppText.label(12.5, color: AppColors.ink)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.82), borderRadius: BorderRadius.circular(99)),
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Stats
// ---------------------------------------------------------------------------

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.store});

  final HerdStore store;

  @override
  Widget build(BuildContext context) {
    final cows = store.cows;
    final now = DateTime.now();
    final total = cows.length;
    final inside = store.insideCount;
    final care = cows.where((c) => c.needsCare).length;
    final pendingVaccines = cows.fold<int>(0, (s, c) => s + c.vaccinesPending(now));
    final totalVaccines = cows.fold<int>(0, (s, c) => s + c.vaccines.length);
    final avg = total == 0 ? 0.0 : cows.fold<double>(0, (s, c) => s + c.weightKg) / total;
    final trend = [
      for (var m = 5; m >= 0; m--)
        total == 0 ? 0.0 : cows.fold<double>(0, (s, c) => s + c.weightOn(now.subtract(Duration(days: m * 30)))) / total,
    ];

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatTile(
                delay: 0,
                onTap: () => AppNav.tab.value = AppNav.map,
                icon: Icons.radar_rounded,
                color: AppColors.green,
                tint: AppColors.greenLight,
                label: 'Perímetro',
                value: '$inside de $total',
                caption: inside == total ? 'Todas en el rancho' : '${total - inside} fuera del cerco',
                captionColor: inside == total ? AppColors.green : AppColors.red,
                visual: SizedBox(
                  width: 46,
                  height: 46,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: total == 0 ? 0 : inside / total),
                    duration: const Duration(milliseconds: 1100),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => CustomPaint(
                      painter: RingPainter(progress: v, color: AppColors.green, track: AppColors.redLight, stroke: 6),
                      child: Center(
                        child: Text(
                          '${(v * 100).round()}%',
                          style: AppText.label(10.5, color: AppColors.ink, weight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatTile(
                delay: 80,
                onTap: () => AppNav.showHerd(HerdFilter.care),
                icon: Icons.favorite_rounded,
                color: AppColors.red,
                tint: AppColors.redLight,
                label: 'Salud',
                value: '${total - care} sanas',
                caption: care == 0 ? 'Sin pendientes' : '$care requieren atención',
                captionColor: care == 0 ? AppColors.green : AppColors.amber,
                visual: const _Heartbeat(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                delay: 160,
                onTap: () => AppNav.showHerd(HerdFilter.vaccines),
                icon: Icons.vaccines_rounded,
                color: AppColors.purple,
                tint: AppColors.purpleLight,
                label: 'Vacunas',
                value: '$pendingVaccines pendientes',
                caption: '${totalVaccines - pendingVaccines} de $totalVaccines al día',
                visual: SizedBox(
                  width: 46,
                  height: 46,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: totalVaccines == 0 ? 1 : (totalVaccines - pendingVaccines) / totalVaccines),
                    duration: const Duration(milliseconds: 1100),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => CustomPaint(
                      painter: RingPainter(
                        progress: v,
                        color: AppColors.purple,
                        track: AppColors.purpleLight,
                        stroke: 6,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatTile(
                delay: 240,
                onTap: () => AppNav.tab.value = AppNav.herd,
                icon: Icons.scale_rounded,
                color: AppColors.amber,
                tint: AppColors.amberLight,
                label: 'Peso promedio',
                value: '${avg.round()} kg',
                caption: trend.first == 0
                    ? '—'
                    : '${trend.last >= trend.first ? '+' : ''}${(trend.last - trend.first).round()} kg en 6 meses',
                visual: SizedBox(
                  width: 56,
                  height: 40,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1400),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => CustomPaint(
                      painter: SparklinePainter(values: trend, color: AppColors.amber, reveal: v),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.delay,
    required this.icon,
    required this.color,
    required this.tint,
    required this.label,
    required this.value,
    required this.caption,
    required this.visual,
    this.captionColor,
    this.onTap,
  });

  final int delay;
  final IconData icon;
  final Color color;
  final Color tint;
  final String label;
  final String value;
  final String caption;
  final Color? captionColor;
  final Widget visual;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      delay: Duration(milliseconds: 150 + delay),
      child: Pressable(
        onTap: onTap,
        child: Container(
          height: 150,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(26),
            boxShadow: AppShadows.soft,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(13)),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const Spacer(),
                  visual,
                ],
              ),
              const Spacer(),
              Text(label, style: AppText.label(12.5)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: AppText.title(19, weight: FontWeight.w800)),
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                style: AppText.label(11.5, color: captionColor ?? AppColors.muted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heartbeat extends StatefulWidget {
  const _Heartbeat();

  @override
  State<_Heartbeat> createState() => _HeartbeatState();
}

class _HeartbeatState extends State<_Heartbeat> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: 60, height: 40, child: CustomPaint(painter: _EcgPainter(_c)));
  }
}

class _EcgPainter extends CustomPainter {
  _EcgPainter(this.anim) : super(repaint: anim);

  final Animation<double> anim;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final mid = h * 0.6;
    final path = Path()
      ..moveTo(0, mid)
      ..lineTo(w * 0.3, mid)
      ..lineTo(w * 0.38, mid - h * 0.15)
      ..lineTo(w * 0.46, mid + h * 0.12)
      ..lineTo(w * 0.54, h * 0.05)
      ..lineTo(w * 0.62, h * 0.95)
      ..lineTo(w * 0.7, mid)
      ..lineTo(w, mid);
    final metric = path.computeMetrics().first;
    final head = anim.value * metric.length * 1.3;
    final start = math.max(0.0, head - metric.length * 0.55);
    canvas.drawPath(
      metric.extractPath(start, math.min(head, metric.length)),
      Paint()
        ..color = AppColors.red
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.red.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_EcgPainter old) => false;
}

// ---------------------------------------------------------------------------
// Alerts
// ---------------------------------------------------------------------------

(IconData, Color, Color) alertVisual(HerdAlert a) => switch (a.kind) {
  AlertKind.outOfRange => (Icons.wrong_location_rounded, AppColors.red, AppColors.redLight),
  AlertKind.fever => (Icons.thermostat_rounded, AppColors.red, AppColors.redLight),
  AlertKind.health => (a.cow.health.icon, a.cow.health.color, a.cow.health.tint),
  AlertKind.vaccine => (Icons.vaccines_rounded, AppColors.purple, AppColors.purpleLight),
  AlertKind.calving => (Icons.child_friendly_rounded, AppColors.sky, AppColors.skyLight),
  AlertKind.battery => (Icons.battery_alert_rounded, AppColors.amber, AppColors.amberLight),
};

void openAlert(BuildContext context, HerdAlert a) {
  if (a.kind == AlertKind.outOfRange) {
    AppNav.showOnMap(context, a.cow.id);
  } else {
    Navigator.of(context).push(pageRoute(CowDetailScreen(cowId: a.cow.id)));
  }
}

void _showAllAlerts(BuildContext context, List<HerdAlert> alerts) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
        children: [
          Text('Alertas', style: AppText.title(24)),
          const SizedBox(height: 4),
          Text('${alerts.length} pendientes en tu hato', style: AppText.body(14)),
          const SizedBox(height: 16),
          if (alerts.isEmpty) const _NoAlerts(),
          for (final a in alerts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AlertTile(
                alert: a,
                onTap: () {
                  Navigator.pop(context);
                  openAlert(context, a);
                },
              ),
            ),
        ],
      ),
    ),
  );
}

class _AlertsSection extends StatelessWidget {
  const _AlertsSection({required this.alerts});

  final List<HerdAlert> alerts;

  @override
  Widget build(BuildContext context) {
    final shown = alerts.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Alertas', style: AppText.title(20)),
            const SizedBox(width: 8),
            if (alerts.isNotEmpty)
              StatusPill(label: '${alerts.length}', color: AppColors.red, tint: AppColors.redLight, dense: true),
            const Spacer(),
            if (alerts.length > shown.length)
              Pressable(
                onTap: () => _showAllAlerts(context, alerts),
                child: Text(
                  'Ver todas',
                  style: AppText.label(14, color: AppColors.green, weight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (alerts.isEmpty) const _NoAlerts(),
        for (var i = 0; i < shown.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FadeSlideIn(
              key: ValueKey('${shown[i].kind}-${shown[i].cow.id}'),
              delay: Duration(milliseconds: 300 + i * 70),
              child: AlertTile(alert: shown[i], onTap: () => openAlert(context, shown[i])),
            ),
          ),
      ],
    );
  }
}

class _NoAlerts extends StatelessWidget {
  const _NoAlerts();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.greenLight, borderRadius: BorderRadius.circular(22)),
      child: Row(
        children: [
          const Icon(Icons.spa_rounded, color: AppColors.green),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Todo tranquilo en el rancho. Sin alertas por ahora.',
              style: AppText.body(14, color: AppColors.greenDark),
            ),
          ),
        ],
      ),
    );
  }
}

class AlertTile extends StatelessWidget {
  const AlertTile({super.key, required this.alert, this.onTap});

  final HerdAlert alert;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color, tint) = alertVisual(alert);
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(22),
          boxShadow: AppShadows.soft,
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CowAvatar(cow: alert.cow, size: 48),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: tint,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(icon, size: 13, color: color),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(alert.title, style: AppText.title(14.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(alert.detail, style: AppText.body(12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (alert.severity) {
                  0 => AppColors.red,
                  1 => AppColors.amber,
                  _ => AppColors.sky,
                },
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Quick actions
// ---------------------------------------------------------------------------

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.store});

  final HerdStore store;

  @override
  Widget build(BuildContext context) {
    final cows = store.cows;
    final points = [for (final c in cows) (store.metersOf(c), store.isInside(c))];
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _ActionTile(
                title: 'Mapa del rancho',
                tint: const Color(0xFFE6F2DA),
                onTap: () => AppNav.tab.value = AppNav.map,
                art: CustomPaint(
                  painter: MiniRanchMapPainter(radiusM: store.ranch.radiusM, points: points),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionTile(
                title: 'Mi hato',
                tint: AppColors.hay,
                onTap: () => AppNav.showHerd(HerdFilter.all),
                art: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (final (i, c) in cows.take(3).indexed)
                      Transform.translate(
                        offset: Offset((i - 1) * 34.0, i == 1 ? -6 : 6),
                        child: CowAvatar(cow: c, size: i == 1 ? 60 : 50, ringColor: Colors.white, ringWidth: 3),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ActionTile(
                title: 'Registrar vaca',
                tint: AppColors.skyLight,
                onTap: () => Navigator.of(context).push(pageRoute(const CowFormScreen(), modal: true)),
                art: Stack(
                  alignment: Alignment.center,
                  children: [
                    const CowFaceBadge(breed: 'Jersey', seed: 2, background: Colors.white, size: 64),
                    Positioned(
                      right: 34,
                      bottom: 12,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(color: AppColors.sky, shape: BoxShape.circle),
                        child: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionTile(
                title: 'Vacunación',
                tint: AppColors.purpleLight,
                onTap: () => AppNav.showHerd(HerdFilter.vaccines),
                art: const _SyringeArt(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.title, required this.tint, required this.art, required this.onTap});

  final String title;
  final Color tint;
  final Widget art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(26),
          boxShadow: AppShadows.soft,
        ),
        child: Column(
          children: [
            Container(
              height: 96,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(19)),
              child: art,
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title, style: AppText.title(14.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.muted),
                ],
              ),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _SyringeArt extends StatefulWidget {
  const _SyringeArt();

  @override
  State<_SyringeArt> createState() => _SyringeArtState();
}

class _SyringeArtState extends State<_SyringeArt> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final v = Curves.easeInOut.transform(_c.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              Positioned(
                left: 20.0 + i * 46,
                top: 18 + math.sin((v + i * 0.3) * math.pi) * 8,
                child: Icon(Icons.add_rounded, size: 14, color: AppColors.purple.withValues(alpha: 0.35)),
              ),
            Transform.rotate(
              angle: -0.6 + v * 0.12,
              child: const Icon(Icons.vaccines_rounded, size: 54, color: AppColors.purple),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Calvings and milk
// ---------------------------------------------------------------------------

class _CalvingSection extends StatelessWidget {
  const _CalvingSection({required this.store});

  final HerdStore store;

  @override
  Widget build(BuildContext context) {
    final pregnant = store.cows.where((c) => c.repro == ReproStatus.gestante && c.dueDate != null).toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    if (pregnant.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Text('Próximos partos', style: AppText.title(20)),
        const SizedBox(height: 14),
        SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: pregnant.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final c = pregnant[i];
              final days = daysUntil(c.dueDate!);
              final progress = (1 - days / kGestationDays).clamp(0.0, 1.0);
              return Pressable(
                onTap: () => Navigator.of(context).push(pageRoute(CowDetailScreen(cowId: c.id))),
                child: Container(
                  width: 230,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: AppShadows.soft,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CowAvatar(cow: c, size: 42),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.name, style: AppText.title(15)),
                                Text(fmtDate(c.dueDate!), style: AppText.label(11.5)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Text(
                            days <= 0 ? '¡Hoy!' : 'en $days días',
                            style: AppText.title(15, color: days <= 30 ? AppColors.sky : AppColors.ink),
                          ),
                          const Spacer(),
                          Text('${(progress * 100).round()}%', style: AppText.label(11.5)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: progress),
                          duration: const Duration(milliseconds: 1200),
                          curve: Curves.easeOutCubic,
                          builder: (context, v, _) => LinearProgressIndicator(
                            value: v,
                            minHeight: 7,
                            backgroundColor: AppColors.skyLight,
                            color: AppColors.sky,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MilkSection extends StatelessWidget {
  const _MilkSection({required this.store});

  final HerdStore store;

  @override
  Widget build(BuildContext context) {
    final milkers = store.cows.where((c) => (c.milkPerDay ?? 0) > 0).toList()
      ..sort((a, b) => b.milkPerDay!.compareTo(a.milkPerDay!));
    if (milkers.isEmpty) return const SizedBox.shrink();
    final total = milkers.fold<double>(0, (s, c) => s + c.milkPerDay!);
    final top = milkers.first.milkPerDay!;
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: SectionCard(
        title: 'Producción de leche',
        icon: Icons.water_drop_rounded,
        iconColor: AppColors.sky,
        iconTint: AppColors.skyLight,
        trailing: Text('${fmtNum(total, decimals: 1)} L/día', style: AppText.title(16, color: AppColors.sky)),
        child: Column(
          children: [
            for (final c in milkers)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: 84,
                      child: Text(c.name, style: AppText.label(13, color: AppColors.inkSoft)),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => Stack(
                          children: [
                            Container(
                              height: 12,
                              decoration: BoxDecoration(
                                color: AppColors.skyLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: c.milkPerDay! / top),
                              duration: const Duration(milliseconds: 1000),
                              curve: Curves.easeOutCubic,
                              builder: (context, v, _) => Container(
                                height: 12,
                                width: box.maxWidth * v,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(colors: [Color(0xFF8FD0F2), AppColors.sky]),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 52,
                      child: Text(
                        '${fmtNum(c.milkPerDay!, decimals: 1)} L',
                        textAlign: TextAlign.right,
                        style: AppText.title(13),
                      ),
                    ),
                  ],
                ),
              ),
            if (milkers.any((c) => c.health == HealthStatus.tratamiento))
              Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 15, color: AppColors.purple),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Leche de vacas en tratamiento va a retiro, no a venta.',
                      style: AppText.label(12, color: AppColors.purple),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
