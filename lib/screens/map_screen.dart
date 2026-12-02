import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_nav.dart';
import '../data/herd_store.dart';
import '../models/cow.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/art/cow_art.dart';
import '../widgets/art/scene_clock.dart';
import '../widgets/common.dart';
import '../widgets/map/ranch_map.dart';
import 'cow_detail_screen.dart';

enum _MapFilter { all, inside, outside }

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with SingleTickerProviderStateMixin {
  final _tc = TransformationController();
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 850))
    ..addListener(() {
      final a = _flyAnim;
      if (a != null) _tc.value = a.value;
    });
  Animation<Matrix4>? _flyAnim;
  final _pages = PageController(viewportFraction: 0.86);
  var _pagingProgrammatically = false;

  String? _selected;
  var _filter = _MapFilter.all;
  var _viewport = Size.zero;
  var _safe = EdgeInsets.zero;
  double? _fittedRadius;

  @override
  void initState() {
    super.initState();
    AppNav.focusCow.addListener(_onFocusRequest);
  }

  @override
  void dispose() {
    AppNav.focusCow.removeListener(_onFocusRequest);
    _fly.dispose();
    _tc.dispose();
    _pages.dispose();
    super.dispose();
  }

  // --- Camera ----------------------------------------------------------------

  double get _topInset => _safe.top + 132;
  double get _bottomInset => _safe.bottom + 162;

  Offset get _focusPoint => Offset(_viewport.width / 2, (_topInset + _viewport.height - _bottomInset) / 2);

  Matrix4 _matrixFor(Offset world, double scale) {
    final f = _focusPoint;
    return Matrix4.identity()
      ..translateByDouble(f.dx - world.dx * scale, f.dy - world.dy * scale, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  double _fitScale(MapGeometry geo) {
    final visibleH = _viewport.height - _topInset - _bottomInset;
    final d = geo.radiusPx * 2 * 1.1;
    return math.min((_viewport.width - 16) / d, visibleH / d);
  }

  void _animateTo(Matrix4 target) {
    _flyAnim = Matrix4Tween(
      begin: _tc.value.clone(),
      end: target,
    ).animate(CurvedAnimation(parent: _fly, curve: Curves.easeInOutCubic));
    _fly.forward(from: 0);
  }

  void _fit(MapGeometry geo, {bool animate = true}) {
    final m = _matrixFor(geo.center, _fitScale(geo));
    if (animate) {
      _animateTo(m);
    } else {
      _tc.value = m;
    }
  }

  // --- Selection ---------------------------------------------------------------

  List<Cow> _visible(HerdStore store) => switch (_filter) {
    _MapFilter.all => store.cows,
    _MapFilter.inside => store.cows.where(store.isInside).toList(),
    _MapFilter.outside => store.cows.where((c) => !store.isInside(c)).toList(),
  };

  void _select(HerdStore store, Cow cow, {bool movePager = true, double? zoom}) {
    setState(() => _selected = cow.id);
    final geo = MapGeometry(store.ranch.radiusM);
    final scale = zoom ?? math.max(_tc.value.getMaxScaleOnAxis(), 0.9);
    _animateTo(_matrixFor(geo.toWorld(store.metersOf(cow)), scale));
    if (!movePager || !_pages.hasClients) return;
    final i = _visible(store).indexWhere((c) => c.id == cow.id);
    if (i < 0) return;
    _pagingProgrammatically = true;
    _pages
        .animateToPage(i, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic)
        .whenComplete(() => _pagingProgrammatically = false);
  }

  void _onFocusRequest() {
    final id = AppNav.focusCow.value;
    if (id == null) return;
    setState(() => _filter = _MapFilter.all);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final store = HerdScope.read(context);
      final cow = store.byId(id);
      if (cow != null) _select(store, cow, zoom: 1.15);
    });
  }

  void _setFilter(_MapFilter f, MapGeometry geo) {
    if (f == _filter) return;
    setState(() {
      _filter = f;
      _selected = null;
    });
    if (_pages.hasClients) _pages.jumpToPage(0);
    _fit(geo);
  }

  // --- Build -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final store = HerdScope.of(context);
    final geo = MapGeometry(store.ranch.radiusM);
    final visible = _visible(store);
    final insideCount = store.insideCount;

    return LayoutBuilder(
      builder: (context, box) {
        _viewport = box.biggest;
        _safe = MediaQuery.paddingOf(context);
        if (_fittedRadius != geo.radiusM) {
          final first = _fittedRadius == null;
          _fittedRadius = geo.radiusM;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _fit(geo, animate: !first);
          });
        }

        // Draw the selected marker last so it sits on top.
        final ordered = [...visible]..sort((a, b) => (a.id == _selected ? 1 : 0) - (b.id == _selected ? 1 : 0));

        return Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: AppColors.dryGrass)),
            InteractiveViewer(
              transformationController: _tc,
              constrained: false,
              boundaryMargin: const EdgeInsets.all(700),
              minScale: 0.25,
              maxScale: 12.0,
              onInteractionStart: (_) => _fly.stop(),
              child: SizedBox.square(
                dimension: MapGeometry.worldSize,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(child: CustomPaint(isComplex: true, painter: RanchMapPainter(geo))),
                    ),
                    Positioned.fill(
                      child: SceneClock(
                        builder: (context, time) => CustomPaint(
                          painter: GeofenceOverlayPainter(time: time, geo: geo),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _tc,
                builder: (context, _) {
                  final m = _tc.value;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final cow in ordered)
                        _CowMarker(
                          key: ValueKey(cow.id),
                          cow: cow,
                          world: geo.toWorld(store.metersOf(cow)),
                          matrix: m,
                          inside: store.isInside(cow),
                          selected: cow.id == _selected,
                          onTap: () => _select(store, cow),
                        ),
                    ],
                  );
                },
              ),
            ),
            Positioned(
              top: _safe.top + 8,
              left: 16,
              right: 16,
              child: _Header(
                store: store,
                filter: _filter,
                insideCount: insideCount,
                onFilter: (f) => _setFilter(f, geo),
                onFit: () {
                  setState(() => _selected = null);
                  _fit(geo);
                },
              ),
            ),
            if (visible.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: _safe.bottom + 6,
                height: 148,
                child: PageView.builder(
                  controller: _pages,
                  itemCount: visible.length,
                  onPageChanged: (i) {
                    if (_pagingProgrammatically || i >= visible.length) return;
                    _select(store, visible[i], movePager: false);
                  },
                  itemBuilder: (context, i) {
                    final cow = visible[i];
                    return _CowCard(
                      cow: cow,
                      distance: store.distanceOf(cow),
                      radius: store.ranch.radiusM,
                      selected: cow.id == _selected,
                      onLocate: () => _select(store, cow),
                      onOpen: () => Navigator.of(context).push(pageRoute(CowDetailScreen(cowId: cow.id))),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.store,
    required this.filter,
    required this.insideCount,
    required this.onFilter,
    required this.onFit,
  });

  final HerdStore store;
  final _MapFilter filter;
  final int insideCount;
  final ValueChanged<_MapFilter> onFilter;
  final VoidCallback onFit;

  @override
  Widget build(BuildContext context) {
    final total = store.cows.length;
    final ble = store.ble;
    final pkt = ble.lastPacket;
    final badgeColor = ble.isConnected
        ? (pkt?.hasValidCoordinates == true ? AppColors.green : AppColors.sky)
        : (store.simulating ? AppColors.green : AppColors.muted);
    final badgeTint = ble.isConnected
        ? (pkt?.hasValidCoordinates == true ? AppColors.greenLight : AppColors.skyLight)
        : (store.simulating ? AppColors.greenLight : AppColors.line);
    final badgeText = ble.isConnected
        ? (pkt == null
              ? 'BLE OK'
              : (pkt.hasValidCoordinates ? 'GPS · ${pkt.rssi ?? '--'} dBm' : 'BLE · Sin fix'))
        : (ble.isBusy ? 'Buscando...' : (store.simulating ? 'Simulado' : 'En pausa'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
          decoration: BoxDecoration(
            color: AppColors.card.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(24),
            boxShadow: AppShadows.lifted,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Rastreo', style: AppText.title(21, weight: FontWeight.w800)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.fromLTRB(2, 2, 9, 2),
                          decoration: BoxDecoration(
                            color: badgeTint,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            children: [
                              PulseDot(color: badgeColor, size: 6),
                              Text(
                                badgeText,
                                style: AppText.label(
                                  11,
                                  color: badgeColor,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ble.isConnected && pkt != null
                          ? '${pkt.collarId} · ${pkt.satellites} sat · SNR ${pkt.snr?.toStringAsFixed(1) ?? '--'} · radio ${store.ranch.radiusM.round()} m'
                          : '${store.ranch.name} · radio ${store.ranch.radiusM.round()} m',
                      style: AppText.label(12.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              CircleButton(
                icon: ble.isConnected
                    ? Icons.bluetooth_connected_rounded
                    : (ble.isBusy ? Icons.bluetooth_searching_rounded : Icons.bluetooth_rounded),
                onTap: ble.isBusy ? null : () => ble.isConnected ? ble.disconnect() : ble.connect(),
                size: 42,
                background: ble.isConnected ? AppColors.skyLight : AppColors.cream,
                foreground: ble.isConnected ? AppColors.sky : AppColors.ink,
                shadow: false,
              ),
              const SizedBox(width: 6),
              CircleButton(
                icon: Icons.fit_screen_rounded,
                onTap: onFit,
                size: 42,
                background: AppColors.cream,
                shadow: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _FilterPill(
              label: 'Todas',
              count: total,
              color: AppColors.greenDark,
              selected: filter == _MapFilter.all,
              onTap: () => onFilter(_MapFilter.all),
            ),
            const SizedBox(width: 8),
            _FilterPill(
              label: 'En rango',
              count: insideCount,
              color: AppColors.green,
              selected: filter == _MapFilter.inside,
              onTap: () => onFilter(_MapFilter.inside),
            ),
            const SizedBox(width: 8),
            _FilterPill(
              label: 'Fuera',
              count: total - insideCount,
              color: AppColors.red,
              selected: filter == _MapFilter.outside,
              onTap: () => onFilter(_MapFilter.outside),
            ),
          ],
        ),
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(
          color: selected ? color : AppColors.card,
          borderRadius: BorderRadius.circular(99),
          boxShadow: AppShadows.soft,
        ),
        child: Row(
          children: [
            Text(
              label,
              style: AppText.label(13, color: selected ? Colors.white : AppColors.ink, weight: FontWeight.w700),
            ),
            const SizedBox(width: 6),
            Container(
              constraints: const BoxConstraints(minWidth: 22),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: selected ? Colors.white.withValues(alpha: 0.25) : color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: AppText.label(12, color: selected ? Colors.white : color, weight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Map pin that glides between GPS fixes and keeps a constant on-screen size.
class _CowMarker extends StatelessWidget {
  const _CowMarker({
    super.key,
    required this.cow,
    required this.world,
    required this.matrix,
    required this.inside,
    required this.selected,
    required this.onTap,
  });

  final Cow cow;
  final Offset world;
  final Matrix4 matrix;
  final bool inside;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = inside ? AppColors.green : AppColors.red;
    return TweenAnimationBuilder<Offset>(
      tween: Tween(end: world),
      duration: HerdStore.tick,
      curve: Curves.linear,
      builder: (context, pos, child) {
        final p = MatrixUtils.transformPoint(matrix, pos);
        return Positioned(left: p.dx - 32, top: p.dy - 32, child: child!);
      },
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 64,
          height: 84,
          child: Column(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (!inside || selected) _Halo(color: color),
                    AnimatedScale(
                      scale: selected ? 1.2 : 1,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutBack,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: CowAvatar(cow: cow, size: 42, ringColor: color, ringWidth: 3),
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? AppColors.greenDark : Colors.white,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: AppShadows.soft,
                ),
                child: Text(
                  cow.name,
                  style: AppText.label(10.5, color: selected ? Colors.white : AppColors.ink, weight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Halo extends StatefulWidget {
  const _Halo({required this.color});

  final Color color;

  @override
  State<_Halo> createState() => _HaloState();
}

class _HaloState extends State<_Halo> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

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
        final v = Curves.easeOut.transform(_c.value);
        return Container(
          width: 40 + 24 * v,
          height: 40 + 24 * v,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: 0.4 * (1 - v)),
          ),
        );
      },
    );
  }
}

class _CowCard extends StatelessWidget {
  const _CowCard({
    required this.cow,
    required this.distance,
    required this.radius,
    required this.selected,
    required this.onLocate,
    required this.onOpen,
  });

  final Cow cow;
  final double distance;
  final double radius;
  final bool selected;
  final VoidCallback onLocate;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final inside = distance <= radius;
    return Pressable(
      onTap: onLocate,
      scale: 0.98,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(26),
          boxShadow: AppShadows.lifted,
          border: Border.all(color: selected ? AppColors.green : Colors.transparent, width: 2),
        ),
        child: Column(
          children: [
            Row(
              children: [
                CowAvatar(cow: cow, size: 48, ringColor: inside ? AppColors.green : AppColors.red),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cow.name, style: AppText.title(17), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        '#${cow.tag} · ${cow.breed}',
                        style: AppText.label(12.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                RangePill(inside: inside, dense: true),
              ],
            ),
            const Spacer(),
            Row(
              children: [
                _Metric(
                  icon: Icons.near_me_rounded,
                  text: inside ? '${fmtDistance(distance)} del centro' : '${fmtDistance(distance - radius)} fuera',
                  color: inside ? AppColors.inkSoft : AppColors.red,
                ),
                const SizedBox(width: 12),
                _Metric(
                  icon: batteryIcon(cow.battery),
                  text: '${cow.battery}%',
                  color: cow.lowBattery ? AppColors.amber : AppColors.inkSoft,
                ),
                const SizedBox(width: 12),
                _Metric(icon: Icons.schedule_rounded, text: fmtAgo(cow.lastSeen)),
                const Spacer(),
                CircleButton(
                  icon: Icons.arrow_forward_rounded,
                  size: 36,
                  background: AppColors.greenDark,
                  foreground: Colors.white,
                  shadow: false,
                  onTap: onOpen,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.text, this.color = AppColors.inkSoft});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: AppText.label(12, color: color, weight: FontWeight.w700),
        ),
      ],
    );
  }
}
