import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/herd_store.dart';
import 'screens/shell.dart';
import 'screens/welcome_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  final store = await HerdStore.load();
  runApp(HerdTrackApp(store: store));
}

class HerdTrackApp extends StatelessWidget {
  const HerdTrackApp({super.key, required this.store});

  final HerdStore store;

  @override
  Widget build(BuildContext context) {
    return HerdScope(
      store: store,
      child: MaterialApp(
        title: 'Herd Track',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        locale: const Locale('es', 'MX'),
        supportedLocales: const [Locale('es', 'MX'), Locale('es'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const _Root(),
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final onboarded = HerdScope.of(context).ranch.onboarded;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 700),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: Tween(begin: 1.04, end: 1.0).animate(animation), child: child),
      ),
      child: onboarded ? const Shell(key: ValueKey('shell')) : const WelcomeScreen(key: ValueKey('welcome')),
    );
  }
}
