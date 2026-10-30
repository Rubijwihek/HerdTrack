import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_nav.dart';
import '../data/herd_store.dart';
import '../models/cow.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/art/cow_art.dart';
import '../widgets/common.dart';
import '../widgets/sheets.dart';
import 'cow_detail_screen.dart';

class CowFormScreen extends StatefulWidget {
  const CowFormScreen({super.key, this.cow});

  /// The cow being edited, or null to register a new one.
  final Cow? cow;

  @override
  State<CowFormScreen> createState() => _CowFormScreenState();
}

class _CowFormScreenState extends State<CowFormScreen> {
  final _form = GlobalKey<FormState>();
  Cow? get _orig => widget.cow;

  late final _name = TextEditingController(text: _orig?.name ?? '');
  late final _tag = TextEditingController(text: _orig?.tag ?? '');
  late final _weight = TextEditingController(text: _orig == null ? '' : fmtNum(_orig!.weightKg));
  late final _height = TextEditingController(text: _orig == null ? '' : fmtNum(_orig!.heightCm));
  late final _temp = TextEditingController(text: fmtNum(_orig?.temperature ?? 38.6, decimals: 1));
  late final _milk = TextEditingController(
    text: _orig?.milkPerDay == null ? '' : fmtNum(_orig!.milkPerDay!, decimals: 1),
  );
  late final _notes = TextEditingController(text: _orig?.notes ?? '');

  late String _breed = _orig?.breed ?? 'Holstein';
  late CowCategory _category = _orig?.category ?? CowCategory.vaca;
  late Purpose _purpose = _orig?.purpose ?? Purpose.leche;
  late DateTime _birth = _orig?.birthDate ?? DateTime.now().subtract(const Duration(days: 3 * 365));
  late double _bcs = _orig?.bodyCondition ?? 3;
  late HealthStatus _health = _orig?.health ?? HealthStatus.saludable;
  late ReproStatus _repro = _orig?.repro ?? ReproStatus.vacia;
  late int _calvings = _orig?.calvings ?? 0;
  late DateTime? _lastCalving = _orig?.lastCalving;
  late DateTime? _dueDate = _orig?.dueDate;
  late DateTime? _deworming = _orig?.lastDeworming;
  late String _paddock = _orig?.paddock ?? kPaddocks.first;
  late List<Vaccine> _vaccines = [...?_orig?.vaccines];

  var _saving = false;

  bool get _isEdit => _orig != null;
  bool get _showRepro => _category.isAdultFemale;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_name, _tag, _weight, _height, _temp, _milk, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setCategory(CowCategory c) {
    setState(() {
      _category = c;
      if (!c.isAdultFemale) {
        _repro = ReproStatus.noAplica;
      } else if (_repro == ReproStatus.noAplica) {
        _repro = ReproStatus.vacia;
      }
    });
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Revisa los campos marcados en rojo')));
      return;
    }
    setState(() => _saving = true);
    final store = HerdScope.read(context);
    final now = DateTime.now();
    final weight = _num(_weight)!;
    final orig = _orig;

    var weights = orig?.weights ?? const <WeightRecord>[];
    if (orig == null || weight != orig.weightKg) {
      weights = [...weights, WeightRecord(now, weight)];
    }

    var (lat, lng) = orig == null ? store.spawnPointIn(_paddock) : (orig.lat, orig.lng);
    if (orig != null && orig.paddock != _paddock) {
      // Moved to another paddock: put the collar fix there.
      (lat, lng) = store.spawnPointIn(_paddock);
    }

    final milk = _num(_milk);
    final cow = Cow(
      id: orig?.id ?? store.newId(),
      name: _name.text.trim(),
      tag: _tag.text.trim(),
      breed: _breed,
      category: _category,
      purpose: _purpose,
      birthDate: _birth,
      weightKg: weight,
      heightCm: _num(_height) ?? 0,
      bodyCondition: _bcs,
      temperature: _num(_temp) ?? 38.6,
      health: _health,
      repro: _showRepro ? _repro : ReproStatus.noAplica,
      calvings: _showRepro ? _calvings : 0,
      lastCalving: _showRepro ? _lastCalving : null,
      dueDate: _showRepro && _repro == ReproStatus.gestante ? _dueDate : null,
      milkPerDay: _showRepro && _repro == ReproStatus.lactando && (milk ?? 0) > 0 ? milk : null,
      lastDeworming: _deworming,
      paddock: _paddock,
      notes: _notes.text.trim(),
      vaccines: _vaccines,
      weights: weights,
      lat: lat,
      lng: lng,
      lastSeen: now,
      battery: orig?.battery ?? 100,
    );

    if (orig == null) {
      await store.addCow(cow);
    } else {
      await store.updateCow(cow);
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    navigator.pop();
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: Text(orig == null ? '${cow.name} se agregó al hato' : 'Cambios guardados'),
          action: orig == null
              ? SnackBarAction(
                  label: 'Ver',
                  onPressed: () => navigator.push(pageRoute(CowDetailScreen(cowId: cow.id))),
                )
              : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final store = HerdScope.read(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final name = _name.text.trim();

    return Scaffold(
      body: Form(
        key: _form,
        child: Stack(
          children: [
            ScrollScrim(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverToBoxAdapter(
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Row(
                          children: [
                            CircleButton(icon: Icons.close_rounded, onTap: () => Navigator.pop(context)),
                            Expanded(
                              child: Text(
                                _isEdit ? 'Editar vaca' : 'Nueva vaca',
                                textAlign: TextAlign.center,
                                style: AppText.title(18),
                              ),
                            ),
                            const SizedBox(width: 44),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                    sliver: SliverList.list(
                      children: [
                        _Preview(
                          breed: _breed,
                          name: name.isEmpty ? 'Sin nombre' : name,
                          subtitle: '${_category.label} · ${fmtAge(_birth)}',
                          seed: (_orig?.id ?? 'new').hashCode,
                          noseRing: _category == CowCategory.toro,
                        ),
                        const SizedBox(height: 18),
                        _Section(
                          title: 'Identificación',
                          icon: Icons.badge_rounded,
                          children: [
                            TextFormField(
                              controller: _name,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(labelText: 'Nombre'),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Ponle un nombre' : null,
                            ),
                            TextFormField(
                              controller: _tag,
                              decoration: const InputDecoration(labelText: 'No. de arete', prefixText: '# '),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'El arete es obligatorio';
                                if (store.isTagTaken(v, exceptId: _orig?.id)) return 'Ya existe una vaca con ese arete';
                                return null;
                              },
                            ),
                            const _Label('Raza'),
                            _BreedPicker(selected: _breed, onSelected: (b) => setState(() => _breed = b)),
                            const _Label('Categoría'),
                            ChipChoice<CowCategory>(
                              wrap: true,
                              options: CowCategory.values,
                              selected: _category,
                              label: (c) => c.label,
                              onSelected: _setCategory,
                            ),
                            const _Label('Propósito'),
                            ChipChoice<Purpose>(
                              wrap: true,
                              options: Purpose.values,
                              selected: _purpose,
                              label: (p) => p.label,
                              onSelected: (p) => setState(() => _purpose = p),
                            ),
                          ],
                        ),
                        _Section(
                          title: 'Datos físicos',
                          icon: Icons.straighten_rounded,
                          children: [
                            DateTile(
                              label: 'Fecha de nacimiento',
                              value: _birth,
                              last: DateTime.now(),
                              helper: fmtAge(_birth),
                              icon: Icons.cake_rounded,
                              onChanged: (d) => setState(() => _birth = d ?? _birth),
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _NumberField(
                                    controller: _weight,
                                    label: 'Peso',
                                    suffix: 'kg',
                                    validator: (v) {
                                      final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                                      if (n == null || n <= 0) return 'Peso válido';
                                      if (n > 1500) return 'Muy alto';
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _NumberField(controller: _height, label: 'Altura a la cruz', suffix: 'cm'),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Text('Condición corporal', style: AppText.label(13)),
                                const Spacer(),
                                Text('${fmtNum(_bcs, decimals: 2)} / 5', style: AppText.title(15)),
                              ],
                            ),
                            Slider(
                              value: _bcs,
                              min: 1,
                              max: 5,
                              divisions: 16,
                              label: fmtNum(_bcs, decimals: 2),
                              onChanged: (v) => setState(() => _bcs = v),
                            ),
                          ],
                        ),
                        _Section(
                          title: 'Salud',
                          icon: Icons.favorite_rounded,
                          iconColor: AppColors.red,
                          iconTint: AppColors.redLight,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final h in HealthStatus.values)
                                  _ColorChip(
                                    label: h.label,
                                    icon: h.icon,
                                    color: h.color,
                                    tint: h.tint,
                                    selected: _health == h,
                                    onTap: () => setState(() => _health = h),
                                  ),
                              ],
                            ),
                            _NumberField(controller: _temp, label: 'Temperatura', suffix: '°C'),
                            DateTile(
                              label: 'Última desparasitación',
                              value: _deworming,
                              last: DateTime.now(),
                              clearable: true,
                              icon: Icons.bug_report_rounded,
                              onChanged: (d) => setState(() => _deworming = d),
                            ),
                          ],
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: !_showRepro
                              ? const SizedBox(width: double.infinity)
                              : _Section(
                                  title: 'Reproducción',
                                  icon: Icons.child_friendly_rounded,
                                  iconColor: AppColors.sky,
                                  iconTint: AppColors.skyLight,
                                  children: [
                                    ChipChoice<ReproStatus>(
                                      wrap: true,
                                      options: ReproStatus.values.where((r) => r != ReproStatus.noAplica).toList(),
                                      selected: _repro,
                                      label: (r) => r.label,
                                      onSelected: (r) => setState(() => _repro = r),
                                    ),
                                    Row(
                                      children: [
                                        Text('Número de partos', style: AppText.label(13)),
                                        const Spacer(),
                                        _Stepper(value: _calvings, onChanged: (v) => setState(() => _calvings = v)),
                                      ],
                                    ),
                                    DateTile(
                                      label: 'Último parto',
                                      value: _lastCalving,
                                      last: DateTime.now(),
                                      clearable: true,
                                      onChanged: (d) => setState(() => _lastCalving = d),
                                    ),
                                    if (_repro == ReproStatus.gestante)
                                      DateTile(
                                        label: 'Fecha probable de parto',
                                        value: _dueDate,
                                        first: DateTime.now().subtract(const Duration(days: 30)),
                                        clearable: true,
                                        icon: Icons.event_available_rounded,
                                        helper: _dueDate == null ? null : 'Faltan ${daysUntil(_dueDate!)} días',
                                        onChanged: (d) => setState(() => _dueDate = d),
                                      ),
                                    if (_repro == ReproStatus.lactando)
                                      _NumberField(controller: _milk, label: 'Producción de leche', suffix: 'L/día'),
                                  ],
                                ),
                        ),
                        _Section(
                          title: 'Potrero asignado',
                          icon: Icons.grass_rounded,
                          children: [
                            ChipChoice<String>(
                              wrap: true,
                              options: kPaddocks,
                              selected: _paddock,
                              label: (p) => p,
                              onSelected: (p) => setState(() => _paddock = p),
                            ),
                          ],
                        ),
                        _Section(
                          title: 'Vacunas',
                          icon: Icons.vaccines_rounded,
                          iconColor: AppColors.purple,
                          iconTint: AppColors.purpleLight,
                          children: [
                            for (final v in _vaccines)
                              Container(
                                padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                                decoration: BoxDecoration(
                                  color: AppColors.cream,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(v.name, style: AppText.title(14)),
                                          Text(
                                            'Aplicada ${fmtShortDate(v.appliedOn)}${v.nextDue == null ? '' : ' · próxima ${fmtShortDate(v.nextDue!)}'}',
                                            style: AppText.label(11.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle_outline_rounded, color: AppColors.red),
                                      onPressed: () =>
                                          setState(() => _vaccines = _vaccines.where((x) => x.id != v.id).toList()),
                                    ),
                                  ],
                                ),
                              ),
                            Pressable(
                              onTap: () async {
                                final v = await showVaccineSheet(context);
                                if (v != null) setState(() => _vaccines = [..._vaccines, v]);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  color: AppColors.purpleLight,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.add_rounded, color: AppColors.purple),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Agregar vacuna',
                                      style: AppText.label(14, color: AppColors.purple, weight: FontWeight.w800),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        _Section(
                          title: 'Notas',
                          icon: Icons.sticky_note_2_rounded,
                          iconColor: AppColors.brown,
                          iconTint: AppColors.hay,
                          children: [
                            TextFormField(
                              controller: _notes,
                              minLines: 3,
                              maxLines: 6,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                hintText: 'Observaciones, tratamientos, comportamiento…',
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 100 + bottom),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: bottom + 12,
              child: PrimaryButton(
                label: _saving ? 'Guardando…' : (_isEdit ? 'Guardar cambios' : 'Agregar al hato'),
                icon: Icons.check_rounded,
                onTap: _saving ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.breed,
    required this.name,
    required this.subtitle,
    required this.seed,
    required this.noseRing,
  });

  final String breed;
  final String name;
  final String subtitle;
  final int seed;
  final bool noseRing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE3F2DA), Color(0xFFD5ECF7)],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: CowFaceBadge(
              key: ValueKey('$breed-$noseRing'),
              breed: breed,
              seed: seed,
              noseRing: noseRing,
              background: Colors.white,
              size: 88,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: AppText.display(24), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Text(breed, style: AppText.title(14, color: AppColors.green)),
                Text(subtitle, style: AppText.body(13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.children,
    this.iconColor = AppColors.green,
    this.iconTint = AppColors.greenLight,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final Color iconColor;
  final Color iconTint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SectionCard(
        title: title,
        icon: icon,
        iconColor: iconColor,
        iconTint: iconTint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 12), children[i]],
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(text, style: AppText.label(13)),
  );
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label, required this.suffix, this.validator});

  final TextEditingController controller;
  final String label;
  final String suffix;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: InputDecoration(labelText: label, suffixText: suffix),
      validator: validator,
    );
  }
}

class _BreedPicker extends StatelessWidget {
  const _BreedPicker({required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: kBreeds.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final b = kBreeds[i];
          final sel = b == selected;
          return Pressable(
            onTap: () => onSelected(b),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 78,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: sel ? AppColors.greenLight : AppColors.cream,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: sel ? AppColors.green : Colors.transparent, width: 2),
              ),
              child: Column(
                children: [
                  CowFaceBadge(breed: b, seed: i, background: Colors.white, size: 46),
                  const SizedBox(height: 6),
                  Text(
                    b,
                    style: AppText.label(
                      11,
                      color: sel ? AppColors.greenDark : AppColors.inkSoft,
                      weight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ColorChip extends StatelessWidget {
  const _ColorChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.tint,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color tint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: selected ? color : tint, borderRadius: BorderRadius.circular(99)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: selected ? Colors.white : color),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppText.label(13, color: selected ? Colors.white : color, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(99)),
      child: Row(
        children: [
          IconButton(icon: const Icon(Icons.remove_rounded), onPressed: value > 0 ? () => onChanged(value - 1) : null),
          SizedBox(
            width: 28,
            child: Text('$value', textAlign: TextAlign.center, style: AppText.title(17)),
          ),
          IconButton(icon: const Icon(Icons.add_rounded), onPressed: () => onChanged(value + 1)),
        ],
      ),
    );
  }
}
