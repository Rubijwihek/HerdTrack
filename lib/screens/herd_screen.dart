import 'package:flutter/material.dart';

import '../app_nav.dart';
import '../data/herd_store.dart';
import '../models/cow.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/art/cow_art.dart';
import '../widgets/common.dart';
import 'cow_detail_screen.dart';
import 'cow_form_screen.dart';

bool matchesFilter(HerdStore store, Cow c, HerdFilter f, DateTime now) => switch (f) {
  HerdFilter.all => true,
  HerdFilter.outside => !store.isInside(c),
  HerdFilter.care => c.needsCare,
  HerdFilter.vaccines => c.vaccinesPending(now) > 0,
  HerdFilter.pregnant => c.repro == ReproStatus.gestante,
  HerdFilter.milking => c.repro == ReproStatus.lactando,
};

class HerdScreen extends StatefulWidget {
  const HerdScreen({super.key});

  @override
  State<HerdScreen> createState() => _HerdScreenState();
}

class _HerdScreenState extends State<HerdScreen> {
  final _search = TextEditingController();
  var _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _delete(Cow cow) async {
    final store = HerdScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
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

  @override
  Widget build(BuildContext context) {
    final store = HerdScope.of(context);
    final now = DateTime.now();
    final top = MediaQuery.paddingOf(context).top;
    final q = _query.trim().toLowerCase();

    return ValueListenableBuilder<HerdFilter>(
      valueListenable: AppNav.herdFilter,
      builder: (context, filter, _) {
        final cows = store.cows
            .where((c) => matchesFilter(store, c, filter, now))
            .where(
              (c) =>
                  q.isEmpty ||
                  c.name.toLowerCase().contains(q) ||
                  c.tag.toLowerCase().contains(q) ||
                  c.breed.toLowerCase().contains(q),
            )
            .toList();
        final counts = {
          for (final f in HerdFilter.values) f: store.cows.where((c) => matchesFilter(store, c, f, now)).length,
        };

        return ScrollScrim(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, top + 14, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Mi hato', style: AppText.display(32)),
                            const SizedBox(height: 4),
                            Text(
                              '${store.cows.length} cabezas · ${store.insideCount} en rango',
                              style: AppText.body(14),
                            ),
                          ],
                        ),
                      ),
                      CircleButton(
                        icon: Icons.add_rounded,
                        background: AppColors.greenDark,
                        foreground: Colors.white,
                        onTap: () => Navigator.of(context).push(pageRoute(const CowFormScreen(), modal: true)),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: TextField(
                    controller: _search,
                    onChanged: (v) => setState(() => _query = v),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Buscar por nombre, arete o raza',
                      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.muted),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: ChipChoice<HerdFilter>(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  options: HerdFilter.values,
                  selected: filter,
                  label: (f) => f == HerdFilter.all ? f.label : '${f.label} · ${counts[f]}',
                  onSelected: (f) => AppNav.herdFilter.value = f,
                ),
              ),
              SliverToBoxAdapter(child: _Composition(cows: store.cows)),
              if (cows.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: _Empty(filtered: store.cows.isNotEmpty))
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  sliver: SliverList.builder(
                    itemCount: cows.length,
                    itemBuilder: (context, i) {
                      final cow = cows[i];
                      return FadeSlideIn(
                        key: ValueKey('${filter.name}-${cow.id}'),
                        delay: Duration(milliseconds: 40 * i.clamp(0, 10)),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Dismissible(
                            key: ValueKey('dismiss-${cow.id}'),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) => confirmDialog(
                              context,
                              title: '¿Eliminar a ${cow.name}?',
                              message: 'Se borrará su registro de salud, pesos y vacunas.',
                            ),
                            onDismissed: (_) => _delete(cow),
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 26),
                              decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(26)),
                              child: const Icon(Icons.delete_rounded, color: Colors.white, size: 28),
                            ),
                            child: CowListCard(
                              cow: cow,
                              inside: store.isInside(cow),
                              onTap: () => Navigator.of(context).push(pageRoute(CowDetailScreen(cowId: cow.id))),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
        );
      },
    );
  }
}

class _Composition extends StatelessWidget {
  const _Composition({required this.cows});

  final List<Cow> cows;

  @override
  Widget build(BuildContext context) {
    final byCategory = <CowCategory, int>{};
    for (final c in cows) {
      byCategory[c.category] = (byCategory[c.category] ?? 0) + 1;
    }
    final parts = [
      for (final cat in CowCategory.values)
        if ((byCategory[cat] ?? 0) > 0)
          '${byCategory[cat]} ${cat.label.toLowerCase()}${byCategory[cat]! > 1 ? 's' : ''}',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 10),
      child: Text(parts.join('  ·  '), style: AppText.label(12.5)),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.filtered});

  final bool filtered;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 30, 40, 140),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CowFaceBadge(breed: 'Charolais', seed: 4, background: AppColors.hay, size: 96),
          const SizedBox(height: 16),
          Text(filtered ? 'Ninguna vaca coincide' : 'Tu hato está vacío', style: AppText.title(19)),
          const SizedBox(height: 6),
          Text(
            filtered ? 'Prueba con otro filtro o búsqueda.' : 'Registra tu primera vaca con el botón +.',
            style: AppText.body(14),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class CowListCard extends StatelessWidget {
  const CowListCard({super.key, required this.cow, required this.inside, this.onTap});

  final Cow cow;
  final bool inside;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final pending = cow.vaccinesPending(now);
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(26),
          boxShadow: AppShadows.soft,
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Hero(
                  tag: 'avatar-${cow.id}',
                  child: CowAvatar(cow: cow, size: 64, square: true),
                ),
                Positioned(
                  right: -3,
                  top: -3,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: inside ? AppColors.green : AppColors.red,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(cow.name, style: AppText.title(17), overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 6),
                      Text('#${cow.tag}', style: AppText.label(12)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${cow.breed} · ${cow.category.label} · ${fmtAgeShort(cow.birthDate, now)}',
                    style: AppText.body(13, color: AppColors.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (!inside) const RangePill(inside: false, dense: true),
                      StatusPill(
                        label: cow.health.label,
                        color: cow.health.color,
                        tint: cow.health.tint,
                        icon: cow.health.icon,
                        dense: true,
                      ),
                      if (pending > 0)
                        StatusPill(
                          label: '$pending vacuna${pending > 1 ? 's' : ''}',
                          color: AppColors.purple,
                          tint: AppColors.purpleLight,
                          icon: Icons.vaccines_rounded,
                          dense: true,
                        ),
                      if (cow.repro == ReproStatus.gestante)
                        const StatusPill(
                          label: 'Gestante',
                          color: AppColors.sky,
                          tint: AppColors.skyLight,
                          icon: Icons.child_friendly_rounded,
                          dense: true,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(fmtNum(cow.weightKg), style: AppText.title(18, weight: FontWeight.w800)),
                Text('kg', style: AppText.label(11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
