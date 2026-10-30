const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const _weekdays = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

String fmtDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String fmtShortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

String fmtLongToday(DateTime d) => '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

String fmtMonth(DateTime d) => _months[d.month - 1];

/// "4 años 3 m", "7 meses", "12 días".
String fmtAge(DateTime birth, [DateTime? now]) {
  now ??= DateTime.now();
  var months = (now.year - birth.year) * 12 + now.month - birth.month;
  if (now.day < birth.day) months--;
  if (months < 1) return '${now.difference(birth).inDays} días';
  if (months < 12) return '$months ${months == 1 ? 'mes' : 'meses'}';
  final years = months ~/ 12;
  final rest = months % 12;
  final y = '$years ${years == 1 ? 'año' : 'años'}';
  return rest == 0 ? y : '$y $rest m';
}

/// Compact age for tight spaces: "4a 3m", "7m".
String fmtAgeShort(DateTime birth, [DateTime? now]) {
  now ??= DateTime.now();
  var months = (now.year - birth.year) * 12 + now.month - birth.month;
  if (now.day < birth.day) months--;
  if (months < 12) return '${months.clamp(0, 11)}m';
  final rest = months % 12;
  return rest == 0 ? '${months ~/ 12}a' : '${months ~/ 12}a ${rest}m';
}

String fmtAgo(DateTime t, [DateTime? now]) {
  now ??= DateTime.now();
  final d = now.difference(t);
  if (d.inSeconds < 5) return 'ahora';
  if (d.inSeconds < 60) return 'hace ${d.inSeconds} s';
  if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
  if (d.inHours < 24) return 'hace ${d.inHours} h';
  return 'hace ${d.inDays} d';
}

String fmtDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(2)} km';
}

String fmtNum(double v, {int decimals = 0}) {
  final s = v.toStringAsFixed(decimals);
  if (decimals > 0 && s.contains('.')) {
    return s.replaceFirst(RegExp(r'\.?0+$'), '');
  }
  return s;
}

/// Days from today (date-only) to [d]; negative when in the past.
int daysUntil(DateTime d, [DateTime? now]) {
  now ??= DateTime.now();
  final a = DateTime(now.year, now.month, now.day);
  final b = DateTime(d.year, d.month, d.day);
  return b.difference(a).inDays;
}

String greetingFor(DateTime now) {
  if (now.hour < 12) return 'Buenos días';
  if (now.hour < 19) return 'Buenas tardes';
  return 'Buenas noches';
}
