import 'package:flutter/material.dart';

import '../data/herd_store.dart';
import '../theme/app_theme.dart';
import '../widgets/art/cow_art.dart';
import '../widgets/art/farm_scene.dart';
import '../widgets/common.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = ScenePalette.forTime(DateTime.now());
    final bottom = MediaQuery.paddingOf(context).bottom;
    final top = MediaQuery.paddingOf(context).top;
    final onSky = palette.isDark ? Colors.white : AppColors.ink;

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: FarmScene(palette: palette, walker: true)),
                Positioned(
                  top: top + 20,
                  left: 24,
                  right: 24,
                  child: FadeSlideIn(
                    offset: const Offset(0, -16),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: AppShadows.soft,
                          ),
                          child: CustomPaint(painter: CowFacePainter(coat: CoatStyle.forBreed('Holstein'), seed: 3)),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Herd Track',
                          style: AppText.title(24, color: onSky, weight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Pulled up over the scene so its rounded corners overlap the meadow.
          Transform.translate(
            offset: const Offset(0, -32),
            child: FadeSlideIn(
              delay: const Duration(milliseconds: 250),
              offset: const Offset(0, 60),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(24, 28, 24, bottom + 4),
                decoration: const BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tu ganado,\nsiempre a la vista', style: AppText.display(32)),
                    const SizedBox(height: 10),
                    Text(
                      'Rastrea a cada vaca con su collar GPS, recibe una alerta cuando salga del rancho '
                      'y lleva su salud, peso y vacunas en un solo lugar.',
                      style: AppText.body(14.5),
                    ),
                    const SizedBox(height: 18),
                    const Row(
                      children: [
                        _Feature(
                          icon: Icons.my_location_rounded,
                          label: 'Rastreo GPS',
                          color: AppColors.sky,
                          tint: AppColors.skyLight,
                        ),
                        SizedBox(width: 10),
                        _Feature(
                          icon: Icons.favorite_rounded,
                          label: 'Salud',
                          color: AppColors.red,
                          tint: AppColors.redLight,
                        ),
                        SizedBox(width: 10),
                        _Feature(
                          icon: Icons.vaccines_rounded,
                          label: 'Vacunas',
                          color: AppColors.purple,
                          tint: AppColors.purpleLight,
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    PrimaryButton(
                      label: 'Comenzar',
                      icon: Icons.arrow_forward_rounded,
                      onTap: () {
                        final store = HerdScope.read(context);
                        store.updateRanch(store.ranch.copyWith(onboarded: true));
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.label, required this.color, required this.tint});

  final IconData icon;
  final String label;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(18)),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              style: AppText.label(12, color: AppColors.inkSoft, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
