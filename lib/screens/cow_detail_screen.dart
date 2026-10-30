import 'package:flutter/material.dart';

import '../app_nav.dart';
import '../data/herd_store.dart';
import '../models/cow.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/art/cow_art.dart';
import '../widgets/art/farm_scene.dart';
import '../widgets/art/scene_clock.dart';
import '../widgets/common.dart';
import '../widgets/map/ranch_map.dart';
import '../widgets/sheets.dart';
import 'cow_form_screen.dart';

class CowDetailScreen extends StatelessWidget {
  const CowDetailScreen({super.key, required this.cowId});

  final String cowId;

  Future<void> _delete(BuildContext context, HerdStore store, Cow cow) async {
    final ok = await confirmDialog(
      context,
      title: '¿Eliminar a ${cow.name}?',
      message: 'Se borrará su registro de salud, pesos y vacunas.',
    );
    if (!ok || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    final removed = await store.deleteCow(cow.id);
    if (removed == null) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: Text('${cow.name} se eliminó del hato'),
          action: SnackBarAction(label: 'Deshacer', onPressed: () => store.restoreCow(removed.$1, removed.$2)),
        ),
      );
  }

  Future<void> _addWeight(BuildContext context, HerdStore store, Cow cow) async {
    final kg = await showWeightDialog(context, current: cow.weightKg);
    if (kg != null) await store.addWeight(cow.id, kg, DateTime.now());
  }

  Future<void> _addVaccine(BuildContext context, HerdStore store, Cow cow) async {
    final v = await showVaccineSheet(context);
    if (v != null) await store.addVaccine(cow.id, v);
  }

  void _edit(BuildContext context, Cow cow) =>
      Navigator.of(context).push(pageRoute(CowFormScreen(cow: cow), modal: true));

  void _more(BuildContext context, HerdStore store, Cow cow) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) {
        Widget item(IconData icon, String label, VoidCallback onTap, {Color color = AppColors.ink}) => ListTile(
          leading: Icon(icon, color: color),
          title: Text(
            label,
            style: AppText.title(15.5, color: color, weight: FontWeight.w600),
          ),
          onTap: () {
            Navigator.pop(sheet);
            onTap();
          },
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                item(Icons.edit_rounded, 'Editar datos', () => _edit(context, cow)),
                item(Icons.scale_rounded, 'Registrar pesaje', () => _addWeight(context, store, cow)),
                item(Icons.vaccines_rounded, 'Aplicar vacuna', () => _addVaccine(context, store, cow)),
                item(Icons.map_rounded, 'Ver en el mapa', () => AppNav.showOnMap(context, cow.id)),
                item(
                  Icons.delete_rounded,
                  'Eliminar del hato',
                  () => _delete(context, store, cow),
                  color: AppColors.red,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = HerdScope.of(context);
    final cow = store.byId(cowId);
    if (cow == null) {
      return Scaffold(
        body: Center(child: Text('Esta vaca ya no está en el hato', style: AppText.body(15))),
      );
    }
    final palette = ScenePalette.forTime(DateTime.now());
    final top = MediaQuery.paddingOf(context).top;
    final inside = store.isInside(cow);
    final now = DateTime.now();

    return Scaffold(
      // One scroll child (not slivers) so the sheet paints on top of the scene.
      body: ScrollScrim(
        threshold: 300,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              SizedBox(
                height: 340,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: SceneClock(
                          builder: (context, time) => CustomPaint(
                            painter: CowPortraitPainter(
                              time: time,
                              palette: palette,
                              coat: CoatStyle.forBreed(cow.breed),
                              seed: cow.id.hashCode,
                              udder: cow.category.isAdultFemale,
                              calf: cow.category == CowCategory.becerra || cow.category == CowCategory.becerro,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: top + 6,
                      left: 16,
                      right: 16,
                      child: Row(
                        children: [
                          CircleButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.pop(context)),
                          const Spacer(),
                          CircleButton(icon: Icons.edit_rounded, onTap: () => _edit(context, cow)),
                          const SizedBox(width: 10),
                          CircleButton(icon: Icons.more_horiz_rounded, onTap: () => _more(context, store, cow)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -30),
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Hero(
                            tag: 'avatar-${cow.id}',
                            child: CowAvatar(cow: cow, size: 64, square: true),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(cow.name, style: AppText.display(30)),
                                const SizedBox(height: 4),
                                Text(
                                  'Arete #${cow.tag} · ${cow.breed} · ${cow.category.label}',
                                  style: AppText.body(14),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          RangePill(inside: inside),
                          StatusPill(
                            label: cow.health.label,
                            color: cow.health.color,
                            tint: cow.health.tint,
                            icon: cow.health.icon,
                          ),
                          StatusPill(
                            label: cow.purpose.label,
                            color: AppColors.brown,
                            tint: AppColors.hay,
                            icon: cow.purpose == Purpose.carne ? Icons.restaurant_rounded : Icons.water_drop_rounded,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _KeyStats(cow: cow, now: now),
                      const SizedBox(height: 16),
                      _LocationCard(store: store, cow: cow),
                      const SizedBox(height: 16),
                      _HealthCard(cow: cow),
                      if (cow.category.isAdultFemale) ...[const SizedBox(height: 16), _ReproCard(cow: cow, now: now)],
                      const SizedBox(height: 16),
                      _WeightCard(cow: cow, onAdd: () => _addWeight(context, store, cow)),
                      const SizedBox(height: 16),
                      _VaccinesCard(
                        cow: cow,
                        now: now,
                        onAdd: () => _addVaccine(context, store, cow),
                        onRemove: (v) => store.removeVaccine(cow.id, v.id),
                      ),
                      const SizedBox(height: 16),
                      _ProfileCard(cow: cow, now: now),
                      const SizedBox(height: 22),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => _delete(context, store, cow),
                          icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
                          label: Text(
                            'Eliminar del hato',
                            style: AppText.label(15, color: AppColors.red, weight: FontWeight.w700),
                          ),
                        ),
                      ),
                      SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeyStats extends StatelessWidget {
  const _KeyStats({required this.cow, required this.now});

  final Cow cow;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final age = fmtAgeShort(cow.birthDate, now);
    return Row(
      children: [
        _Stat(icon: Icons.cake_rounded, color: AppColors.amber, value: age, label: 'Edad'),
        const SizedBox(width: 10),
        _Stat(
          icon: Icons.scale_rounded,
          color: AppColors.green,
          value: fmtNum(cow.weightKg),
          unit: 'kg',
          label: 'Peso',
        ),
        const SizedBox(width: 10),
        _Stat(
          icon: Icons.straighten_rounded,
          color: AppColors.sky,
          value: fmtNum(cow.heightCm),
          unit: 'cm',
          label: cow.sizeLabel,
        ),
        const SizedBox(width: 10),
        _Stat(
          icon: Icons.fitness_center_rounded,
          color: AppColors.purple,
          value: fmtNum(cow.bodyCondition, decimals: 2),
          unit: '/5',
          label: 'Cond. corp.',
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.color, required this.value, required this.label, this.unit});

  final IconData icon;
  final Color color;
  final String value;
  final String? unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(22),
          boxShadow: AppShadows.soft,
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  text: value,
                  style: AppText.title(17, weight: FontWeight.w800),
                  children: [if (unit != null) TextSpan(text: unit, style: AppText.label(11))],
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: AppText.label(11), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.store, required this.cow});

  final HerdStore store;
  final Cow cow;

  @override
  Widget build(BuildContext context) {
    final inside = store.isInside(cow);
    final d = store.distanceOf(cow);
    final r = store.ranch.radiusM;
    final color = inside ? AppColors.green : AppColors.red;
    return SectionCard(
      title: 'Ubicación GPS',
      icon: Icons.my_location_rounded,
      iconColor: AppColors.sky,
      iconTint: AppColors.skyLight,
      trailing: Text(fmtAgo(cow.lastSeen), style: AppText.label(12)),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 116,
                height: 116,
                child: SceneClock(
                  builder: (context, time) => CustomPaint(
                    painter: MiniRanchMapPainter(
                      radiusM: r,
                      points: const [],
                      highlight: (store.metersOf(cow), inside),
                      pulse: time,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      inside ? 'Dentro del perímetro' : 'Fuera del perímetro',
                      style: AppText.title(16, color: color),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      inside ? 'A ${fmtDistance(d)} del centro' : '${fmtDistance(d - r)} más allá del cerco',
                      style: AppText.body(13.5),
                    ),
                    const SizedBox(height: 10),
                    _InfoLine(icon: Icons.grass_rounded, text: cow.paddock),
                    const SizedBox(height: 6),
                    _InfoLine(
                      icon: batteryIcon(cow.battery),
                      text: 'Collar al ${cow.battery}%',
                      color: cow.lowBattery ? AppColors.amber : AppColors.inkSoft,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: 'Ver en el mapa',
            icon: Icons.map_rounded,
            height: 48,
            color: AppColors.skyLight,
            foreground: AppColors.sky,
            onTap: () => AppNav.showOnMap(context, cow.id),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text, this.color = AppColors.inkSoft});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: AppText.label(13, color: color),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _HealthCard extends StatelessWidget {
  const _HealthCard({required this.cow});

  final Cow cow;

  String get _bcsLabel {
    final b = cow.bodyCondition;
    if (b < 2) return 'Muy flaca';
    if (b < 3) return 'Baja';
    if (b <= 3.5) return 'Ideal';
    if (b <= 4.25) return 'Alta';
    return 'Obesa';
  }

  @override
  Widget build(BuildContext context) {
    final fever = cow.hasFever;
    return SectionCard(
      title: 'Salud',
      icon: Icons.favorite_rounded,
      iconColor: AppColors.red,
      iconTint: AppColors.redLight,
      trailing: StatusPill(label: cow.health.label, color: cow.health.color, tint: cow.health.tint, dense: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Temperatura', style: AppText.label(13)),
              const Spacer(),
              Text(
                '${fmtNum(cow.temperature, decimals: 1)} °C',
                style: AppText.title(16, color: fever ? AppColors.red : AppColors.green),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _TempGauge(value: cow.temperature),
          const SizedBox(height: 4),
          Text(
            fever ? 'Fiebre: revisar con el veterinario' : 'Normal (38.0 – 39.3 °C)',
            style: AppText.label(11.5, color: fever ? AppColors.red : AppColors.muted),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text('Condición corporal', style: AppText.label(13)),
              const Spacer(),
              Text('${fmtNum(cow.bodyCondition, decimals: 2)} · $_bcsLabel', style: AppText.title(14)),
            ],
          ),
          const SizedBox(height: 10),
          _BcsScale(value: cow.bodyCondition),
          if (cow.lastDeworming != null) ...[
            const SizedBox(height: 18),
            _InfoLine(icon: Icons.bug_report_rounded, text: 'Última desparasitación: ${fmtDate(cow.lastDeworming!)}'),
          ],
          if (cow.health != HealthStatus.saludable && cow.notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: cow.health.tint, borderRadius: BorderRadius.circular(14)),
              child: Text(cow.notes, style: AppText.body(13, color: cow.health.color)),
            ),
          ],
        ],
      ),
    );
  }
}

class _TempGauge extends StatelessWidget {
  const _TempGauge({required this.value});

  final double value;

  static const _min = 36.5;
  static const _max = 41.5;

  @override
  Widget build(BuildContext context) {
    double frac(double v) => ((v - _min) / (_max - _min)).clamp(0.0, 1.0);
    final fever = value >= 39.5;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        return SizedBox(
          height: 18,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 8,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF9BD1F2), Color(0xFFBFE3B0), Color(0xFFF6C46A), AppColors.red],
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Positioned(
                left: w * frac(38.0),
                width: w * (frac(39.3) - frac(38.0)),
                child: Container(
                  height: 12,
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.green, width: 1.6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: frac(value)),
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeOutBack,
                builder: (context, f, _) => Positioned(
                  left: (w * f - 9).clamp(0, w - 18),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: fever ? AppColors.red : AppColors.green, width: 4),
                      boxShadow: AppShadows.soft,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BcsScale extends StatelessWidget {
  const _BcsScale({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Row(
        children: [
          for (var i = 1; i <= 5; i++) ...[
            Expanded(
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: (v - (i - 1)).clamp(0.0, 1.0),
                      minHeight: 10,
                      color: i <= 2 ? AppColors.amber : (i <= 3 ? AppColors.green : AppColors.purple),
                      backgroundColor: AppColors.line,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('$i', style: AppText.label(10.5)),
                ],
              ),
            ),
            if (i < 5) const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }
}

class _ReproCard extends StatelessWidget {
  const _ReproCard({required this.cow, required this.now});

  final Cow cow;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final due = cow.dueDate;
    final pregnant = cow.repro == ReproStatus.gestante && due != null;
    final days = pregnant ? daysUntil(due, now) : 0;
    final progress = pregnant ? (1 - days / kGestationDays).clamp(0.0, 1.0) : 0.0;
    return SectionCard(
      title: 'Reproducción',
      icon: Icons.child_friendly_rounded,
      iconColor: AppColors.sky,
      iconTint: AppColors.skyLight,
      trailing: StatusPill(label: cow.repro.label, color: AppColors.sky, tint: AppColors.skyLight, dense: true),
      child: Column(
        children: [
          if (pregnant) ...[
            Row(
              children: [
                SizedBox(
                  width: 74,
                  height: 74,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 1200),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => CustomPaint(
                      painter: RingPainter(progress: v, color: AppColors.sky, track: AppColors.skyLight, stroke: 8),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(days <= 0 ? '¡Ya!' : '$days', style: AppText.title(19, weight: FontWeight.w800)),
                            if (days > 0) Text('días', style: AppText.label(10)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Parto estimado', style: AppText.label(12.5)),
                      Text(fmtDate(due), style: AppText.title(17)),
                      const SizedBox(height: 4),
                      Text('${(progress * 100).round()}% de la gestación', style: AppText.body(13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              _Fact(label: 'Partos', value: '${cow.calvings}'),
              _Fact(label: 'Último parto', value: cow.lastCalving == null ? '—' : fmtShortDate(cow.lastCalving!)),
              _Fact(
                label: 'Leche',
                value: (cow.milkPerDay ?? 0) > 0 ? '${fmtNum(cow.milkPerDay!, decimals: 1)} L/día' : '—',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(16)),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: AppText.title(15)),
            ),
            const SizedBox(height: 2),
            Text(label, style: AppText.label(11)),
          ],
        ),
      ),
    );
  }
}

class _WeightCard extends StatelessWidget {
  const _WeightCard({required this.cow, required this.onAdd});

  final Cow cow;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final records = cow.weights.length > 7 ? cow.weights.sublist(cow.weights.length - 7) : cow.weights;
    final values = [for (final w in records) w.kg];
    final change = values.length >= 2 ? values.last - values.first : 0.0;
    return SectionCard(
      title: 'Historial de peso',
      icon: Icons.scale_rounded,
      iconColor: AppColors.amber,
      iconTint: AppColors.amberLight,
      trailing: _SmallAction(label: 'Pesar', icon: Icons.add_rounded, onTap: onAdd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (values.length >= 2)
            SizedBox(
              height: 140,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(values.length),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1300),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => CustomPaint(
                  size: Size.infinite,
                  painter: SparklinePainter(
                    values: values,
                    color: AppColors.amber,
                    reveal: v,
                    dots: true,
                    labels: [for (final w in records) fmtMonth(w.date)],
                  ),
                ),
              ),
            )
          else
            Text('Aún no hay suficientes pesajes para graficar.', style: AppText.body(13.5)),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                change >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                color: change >= 0 ? AppColors.green : AppColors.red,
                size: 20,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  values.length >= 2
                      ? '${change >= 0 ? '+' : ''}${fmtNum(change)} kg desde ${fmtShortDate(records.first.date)}'
                      : 'Peso actual: ${fmtNum(cow.weightKg)} kg',
                  style: AppText.label(13, color: AppColors.inkSoft),
                ),
              ),
              if (records.isNotEmpty) Text('Último: ${fmtShortDate(records.last.date)}', style: AppText.label(12)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: BoxDecoration(color: AppColors.greenLight, borderRadius: BorderRadius.circular(99)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: AppColors.green),
            const SizedBox(width: 3),
            Text(
              label,
              style: AppText.label(12.5, color: AppColors.green, weight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

class _VaccinesCard extends StatelessWidget {
  const _VaccinesCard({required this.cow, required this.now, required this.onAdd, required this.onRemove});

  final Cow cow;
  final DateTime now;
  final VoidCallback onAdd;
  final ValueChanged<Vaccine> onRemove;

  @override
  Widget build(BuildContext context) {
    final list = [...cow.vaccines]..sort((a, b) => a.statusAt(now).index.compareTo(b.statusAt(now).index) * -1);
    return SectionCard(
      title: 'Vacunas',
      icon: Icons.vaccines_rounded,
      iconColor: AppColors.purple,
      iconTint: AppColors.purpleLight,
      trailing: _SmallAction(label: 'Aplicar', icon: Icons.add_rounded, onTap: onAdd),
      child: Column(
        children: [
          if (list.isEmpty) Text('Sin vacunas registradas.', style: AppText.body(13.5)),
          for (final v in list)
            Dismissible(
              key: ValueKey(v.id),
              direction: DismissDirection.endToStart,
              confirmDismiss: (_) => confirmDialog(
                context,
                title: '¿Quitar registro?',
                message: 'Se eliminará "${v.name}" del historial de ${cow.name}.',
                confirm: 'Quitar',
              ),
              onDismissed: (_) => onRemove(v),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 18),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: AppColors.redLight, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.delete_rounded, color: AppColors.red),
              ),
              child: _VaccineRow(vaccine: v, status: v.statusAt(now)),
            ),
          if (list.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('Desliza un registro a la izquierda para quitarlo', style: AppText.label(11)),
            ),
        ],
      ),
    );
  }
}

class _VaccineRow extends StatelessWidget {
  const _VaccineRow({required this.vaccine, required this.status});

  final Vaccine vaccine;
  final VaccineStatus status;

  @override
  Widget build(BuildContext context) {
    final next = vaccine.nextDue;
    final when = next == null
        ? 'dosis única'
        : status == VaccineStatus.vencida
        ? 'venció ${fmtShortDate(next)}'
        : 'próx. ${next.year == DateTime.now().year ? fmtShortDate(next) : fmtDate(next)}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: status.tint, shape: BoxShape.circle),
            child: Icon(
              status == VaccineStatus.alDia ? Icons.check_rounded : Icons.priority_high_rounded,
              size: 18,
              color: status.color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vaccine.name, style: AppText.title(14)),
                const SizedBox(height: 2),
                Text('Aplicada ${fmtShortDate(vaccine.appliedOn)} · $when', style: AppText.label(11.5)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(label: status.label, color: status.color, tint: status.tint, dense: true),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.cow, required this.now});

  final Cow cow;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Nacimiento', '${fmtDate(cow.birthDate)} (${fmtAge(cow.birthDate, now)})'),
      ('Raza', cow.breed),
      ('Categoría', cow.category.label),
      ('Propósito', cow.purpose.label),
      ('Tamaño', '${cow.sizeLabel} · ${fmtNum(cow.heightCm)} cm a la cruz'),
      ('Potrero', cow.paddock),
    ];
    return SectionCard(
      title: 'Ficha',
      icon: Icons.badge_rounded,
      iconColor: AppColors.brown,
      iconTint: AppColors.hay,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 100, child: Text(label, style: AppText.label(13))),
                  Expanded(
                    child: Text(
                      value,
                      style: AppText.body(14, color: AppColors.ink, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          if (cow.notes.isNotEmpty) ...[
            const Divider(height: 24, color: AppColors.line),
            Text('Notas', style: AppText.label(13)),
            const SizedBox(height: 6),
            Text(cow.notes, style: AppText.body(14)),
          ],
        ],
      ),
    );
  }
}
