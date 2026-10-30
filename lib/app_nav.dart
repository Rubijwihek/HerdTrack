import 'package:flutter/material.dart';

enum HerdFilter {
  all('Todas'),
  outside('Fuera de rango'),
  care('Atención médica'),
  vaccines('Vacunas pendientes'),
  pregnant('Gestantes'),
  milking('Lactando');

  const HerdFilter(this.label);
  final String label;
}

/// Cross-screen navigation state: the selected tab and a cow the map should
/// fly to. Kept tiny on purpose; the herd data itself lives in HerdStore.
abstract final class AppNav {
  static const home = 0;
  static const map = 1;
  static const herd = 2;
  static const ranch = 3;

  static final tab = ValueNotifier<int>(home);
  static final focusCow = ValueNotifier<String?>(null);
  static final herdFilter = ValueNotifier<HerdFilter>(HerdFilter.all);

  static void showHerd(HerdFilter filter) {
    herdFilter.value = filter;
    tab.value = herd;
  }

  static void showOnMap(BuildContext context, String cowId) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    tab.value = map;
    focusCow.value = null;
    focusCow.value = cowId;
  }
}

/// Platform page route: on iOS it slides in and supports swipe-back.
/// [modal] pages (forms) rise from the bottom instead.
Route<T> pageRoute<T>(Widget page, {bool modal = false}) {
  return MaterialPageRoute<T>(builder: (_) => page, fullscreenDialog: modal);
}
