import 'package:flutter/material.dart';

import '../models/cow.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'common.dart';

/// Tappable field that opens a date picker.
class DateTile extends StatelessWidget {
  const DateTile({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.first,
    this.last,
    this.helper,
    this.clearable = false,
    this.icon = Icons.event_rounded,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? first;
  final DateTime? last;
  final String? helper;
  final bool clearable;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Pressable(
      scale: 0.98,
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: v ?? now,
          firstDate: first ?? DateTime(now.year - 25),
          lastDate: last ?? DateTime(now.year + 3),
        );
        if (picked != null) onChanged(picked);
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.green, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.label(12)),
                  const SizedBox(height: 2),
                  Text(
                    v == null ? 'Sin registrar' : fmtDate(v),
                    style: AppText.title(
                      15,
                      color: v == null ? AppColors.muted : AppColors.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                  if (helper != null) Text(helper!, style: AppText.label(11.5, color: AppColors.green)),
                ],
              ),
            ),
            if (clearable && v != null)
              IconButton(
                icon: const Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                onPressed: () => onChanged(null),
              )
            else
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(Icons.expand_more_rounded, color: AppColors.muted),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet to record an applied vaccine.
Future<Vaccine?> showVaccineSheet(BuildContext context) {
  return showModalBottomSheet<Vaccine>(
    context: context,
    isScrollControlled: true,
    builder: (context) => const _VaccineSheet(),
  );
}

class _VaccineSheet extends StatefulWidget {
  const _VaccineSheet();

  @override
  State<_VaccineSheet> createState() => _VaccineSheetState();
}

class _VaccineSheetState extends State<_VaccineSheet> {
  String? _name = kCommonVaccines.first;
  final _custom = TextEditingController();
  var _applied = DateTime.now();
  int? _boosterMonths = 6;

  static const _boosters = <int?>[null, 3, 6, 12];

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  String get _finalName => _name ?? _custom.text.trim();

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottom + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Aplicar vacuna', style: AppText.title(22)),
            const SizedBox(height: 16),
            Text('Vacuna', style: AppText.label(13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in kCommonVaccines)
                  _SheetChip(label: v, selected: _name == v, onTap: () => setState(() => _name = v)),
                _SheetChip(label: 'Otra…', selected: _name == null, onTap: () => setState(() => _name = null)),
              ],
            ),
            if (_name == null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _custom,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Nombre de la vacuna'),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 18),
            DateTile(
              label: 'Fecha de aplicación',
              value: _applied,
              last: DateTime.now(),
              onChanged: (d) => setState(() => _applied = d ?? _applied),
            ),
            const SizedBox(height: 18),
            Text('Refuerzo', style: AppText.label(13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final m in _boosters)
                  _SheetChip(
                    label: switch (m) {
                      null => 'Sin refuerzo',
                      12 => '1 año',
                      _ => '$m meses',
                    },
                    selected: _boosterMonths == m,
                    onTap: () => setState(() => _boosterMonths = m),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Guardar vacuna',
              icon: Icons.check_rounded,
              onTap: _finalName.isEmpty
                  ? null
                  : () {
                      final m = _boosterMonths;
                      Navigator.pop(
                        context,
                        Vaccine(
                          id: 'v${DateTime.now().microsecondsSinceEpoch}',
                          name: _finalName,
                          appliedOn: _applied,
                          nextDue: m == null ? null : DateTime(_applied.year, _applied.month + m, _applied.day),
                        ),
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetChip extends StatelessWidget {
  const _SheetChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple : AppColors.card,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? AppColors.purple : AppColors.line),
        ),
        child: Text(
          label,
          style: AppText.label(13, color: selected ? Colors.white : AppColors.inkSoft, weight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Dialog to log a new weighing. Returns the weight in kg.
Future<double?> showWeightDialog(BuildContext context, {required double current}) {
  return showDialog<double>(
    context: context,
    builder: (context) => _WeightDialog(current: current),
  );
}

class _WeightDialog extends StatefulWidget {
  const _WeightDialog({required this.current});

  final double current;

  @override
  State<_WeightDialog> createState() => _WeightDialogState();
}

class _WeightDialogState extends State<_WeightDialog> {
  late final _controller = TextEditingController(text: fmtNum(widget.current));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final v = double.tryParse(_controller.text.replaceAll(',', '.'));
    if (v != null && v > 0) Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Registrar pesaje'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Peso de hoy, ${fmtDate(DateTime.now())}', style: AppText.body(14)),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: AppText.title(22),
            decoration: const InputDecoration(suffixText: 'kg'),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancelar', style: AppText.label(15, color: AppColors.inkSoft)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.green,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _save,
          child: Text(
            'Guardar',
            style: AppText.label(15, color: Colors.white, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
