import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_nav.dart';
import '../data/herd_store.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/art/cow_art.dart';
import '../widgets/common.dart';
import 'cow_form_screen.dart';
import 'herd_screen.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'ranch_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  StreamSubscription<RangeEvent>? _sub;
  RangeEvent? _banner;
  Timer? _bannerTimer;

  static const _pages = [HomeScreen(), MapScreen(), HerdScreen(), RanchScreen()];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sub ??= HerdScope.read(context).rangeEvents.listen(_showBanner);
  }

  void _showBanner(RangeEvent e) {
    if (e.left) HapticFeedback.mediumImpact();
    _bannerTimer?.cancel();
    setState(() => _banner = e);
    _bannerTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _bannerTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ValueListenableBuilder<int>(
      valueListenable: AppNav.tab,
      builder: (context, tab, _) => Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            for (var i = 0; i < _pages.length; i++)
              IgnorePointer(
                ignoring: i != tab,
                child: ExcludeSemantics(
                  excluding: i != tab,
                  child: AnimatedOpacity(
                    opacity: i == tab ? 1 : 0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOut,
                    child: TickerMode(enabled: i == tab, child: _pages[i]),
                  ),
                ),
              ),
            Positioned(
              top: top + 6,
              left: 12,
              right: 12,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 380),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, anim) => SlideTransition(
                  position: Tween(begin: const Offset(0, -1.4), end: Offset.zero).animate(anim),
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: _banner == null
                    ? const SizedBox.shrink(key: ValueKey('none'))
                    : _RangeBanner(
                        key: ValueKey(_banner),
                        event: _banner!,
                        onView: () {
                          final id = _banner!.cow.id;
                          setState(() => _banner = null);
                          AppNav.showOnMap(context, id);
                        },
                      ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _NavBar(
          index: tab,
          onTap: (i) {
            HapticFeedback.selectionClick();
            AppNav.tab.value = i;
          },
          onAdd: () => Navigator.of(context).push(pageRoute(const CowFormScreen(), modal: true)),
        ),
      ),
    );
  }
}

class _RangeBanner extends StatelessWidget {
  const _RangeBanner({super.key, required this.event, required this.onView});

  final RangeEvent event;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final left = event.left;
    final color = left ? AppColors.red : AppColors.green;
    return Pressable(
      onTap: onView,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(24),
          boxShadow: AppShadows.lifted,
          border: Border.all(color: color.withValues(alpha: 0.35), width: 1.4),
        ),
        child: Row(
          children: [
            CowAvatar(cow: event.cow, size: 46, ringColor: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    left ? '${event.cow.name} salió del perímetro' : '${event.cow.name} regresó al rancho',
                    style: AppText.title(15),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    left
                        ? 'A ${fmtDistance(event.distance)} del centro · toca para ubicarla'
                        : 'De nuevo dentro del cerco',
                    style: AppText.body(12.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(left ? Icons.wrong_location_rounded : Icons.where_to_vote_rounded, color: color),
          ],
        ),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.index, required this.onTap, required this.onAdd});

  final int index;
  final ValueChanged<int> onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom > 0 ? bottom - 6 : 12),
      child: Container(
        height: 70,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(30),
          boxShadow: AppShadows.lifted,
        ),
        child: Row(
          children: [
            _NavItem(label: 'Inicio', selected: index == 0, onTap: () => onTap(0), icon: Icons.home_rounded),
            _NavItem(label: 'Mapa', selected: index == 1, onTap: () => onTap(1), icon: Icons.explore_rounded),
            Pressable(
              onTap: onAdd,
              scale: 0.9,
              child: Container(
                width: 54,
                height: 54,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.leaf, AppColors.green],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.green.withValues(alpha: 0.4),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
              ),
            ),
            _NavItem(label: 'Hato', selected: index == 2, onTap: () => onTap(2), cowIcon: true),
            _NavItem(label: 'Rancho', selected: index == 3, onTap: () => onTap(3), icon: Icons.agriculture_rounded),
          ],
        ),
      ),
    );
  }
}

const _greyscale = ColorFilter.matrix([
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 0.55, 0,
]);

class _NavItem extends StatelessWidget {
  const _NavItem({required this.label, required this.selected, required this.onTap, this.icon, this.cowIcon = false});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool cowIcon;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.greenDark : AppColors.muted;
    Widget glyph;
    if (cowIcon) {
      final face = SizedBox(
        width: 26,
        height: 26,
        child: CustomPaint(painter: CowFacePainter(coat: CoatStyle.forBreed('Holstein'), seed: 3)),
      );
      glyph = selected ? face : ColorFiltered(colorFilter: _greyscale, child: face);
    } else {
      glyph = Icon(icon, color: color, size: 25);
    }
    return Expanded(
      child: Pressable(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              padding: EdgeInsets.symmetric(horizontal: selected ? 14 : 6, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? AppColors.greenLight : Colors.transparent,
                borderRadius: BorderRadius.circular(99),
              ),
              child: AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: const Duration(milliseconds: 260),
                child: glyph,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: AppText.label(11, color: color, weight: selected ? FontWeight.w800 : FontWeight.w600),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}
