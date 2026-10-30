import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum CowCategory {
  vaca('Vaca'),
  vaquilla('Vaquilla'),
  becerra('Becerra'),
  becerro('Becerro'),
  novillo('Novillo'),
  toro('Toro');

  const CowCategory(this.label);
  final String label;

  bool get isFemale => this == vaca || this == vaquilla || this == becerra;
  bool get isAdultFemale => this == vaca || this == vaquilla;
}

enum Purpose {
  leche('Leche'),
  carne('Carne'),
  doble('Doble propósito');

  const Purpose(this.label);
  final String label;
}

enum HealthStatus {
  saludable('Saludable', AppColors.green, AppColors.greenLight, Icons.favorite_rounded),
  observacion('En observación', AppColors.amber, AppColors.amberLight, Icons.visibility_rounded),
  enferma('Enferma', AppColors.red, AppColors.redLight, Icons.sick_rounded),
  tratamiento('En tratamiento', AppColors.purple, AppColors.purpleLight, Icons.medication_rounded);

  const HealthStatus(this.label, this.color, this.tint, this.icon);
  final String label;
  final Color color;
  final Color tint;
  final IconData icon;
}

enum ReproStatus {
  vacia('Vacía'),
  gestante('Gestante'),
  lactando('Lactando'),
  seca('Seca'),
  noAplica('No aplica');

  const ReproStatus(this.label);
  final String label;
}

enum VaccineStatus {
  alDia('Al día', AppColors.green, AppColors.greenLight),
  proxima('Próxima', AppColors.amber, AppColors.amberLight),
  vencida('Vencida', AppColors.red, AppColors.redLight);

  const VaccineStatus(this.label, this.color, this.tint);
  final String label;
  final Color color;
  final Color tint;
}

const kBreeds = [
  'Holstein',
  'Jersey',
  'Suizo Pardo',
  'Angus',
  'Hereford',
  'Charolais',
  'Brahman',
  'Simmental',
  'Beefmaster',
  'Brangus',
  'Gyr',
  'Criolla',
];

const kPaddocks = ['Potrero Norte', 'Potrero Este', 'Potrero Sur', 'Corrales', 'Presa'];

const kCommonVaccines = [
  'Clostridiales (8 vías)',
  'Brucelosis RB51',
  'Rabia paralítica bovina',
  'IBR / DVB',
  'Leptospirosis',
  'Pasteurelosis',
  'Carbón sintomático',
  'Anaplasmosis',
];

/// Gestation length used for due-date countdowns.
const kGestationDays = 283;

class Vaccine {
  const Vaccine({required this.id, required this.name, required this.appliedOn, this.nextDue});

  final String id;
  final String name;
  final DateTime appliedOn;
  final DateTime? nextDue;

  VaccineStatus statusAt(DateTime now) {
    final due = nextDue;
    if (due == null) return VaccineStatus.alDia;
    if (due.isBefore(now)) return VaccineStatus.vencida;
    if (due.difference(now).inDays <= 30) return VaccineStatus.proxima;
    return VaccineStatus.alDia;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'appliedOn': appliedOn.toIso8601String(),
    'nextDue': nextDue?.toIso8601String(),
  };

  factory Vaccine.fromJson(Map<String, dynamic> j) => Vaccine(
    id: j['id'] as String,
    name: j['name'] as String,
    appliedOn: DateTime.parse(j['appliedOn'] as String),
    nextDue: j['nextDue'] == null ? null : DateTime.parse(j['nextDue'] as String),
  );
}

class WeightRecord {
  const WeightRecord(this.date, this.kg);

  final DateTime date;
  final double kg;

  Map<String, dynamic> toJson() => {'date': date.toIso8601String(), 'kg': kg};

  factory WeightRecord.fromJson(Map<String, dynamic> j) =>
      WeightRecord(DateTime.parse(j['date'] as String), (j['kg'] as num).toDouble());
}

class Cow {
  const Cow({
    required this.id,
    required this.name,
    required this.tag,
    required this.breed,
    required this.category,
    required this.purpose,
    required this.birthDate,
    required this.weightKg,
    required this.heightCm,
    required this.bodyCondition,
    required this.temperature,
    required this.health,
    required this.repro,
    required this.paddock,
    required this.lat,
    required this.lng,
    required this.lastSeen,
    this.calvings = 0,
    this.lastCalving,
    this.dueDate,
    this.milkPerDay,
    this.lastDeworming,
    this.notes = '',
    this.vaccines = const [],
    this.weights = const [],
    this.battery = 100,
  });

  final String id;
  final String name;
  final String tag;
  final String breed;
  final CowCategory category;
  final Purpose purpose;
  final DateTime birthDate;
  final double weightKg;

  /// Height at the withers, in centimeters.
  final double heightCm;

  /// Body condition score, 1 (emaciated) to 5 (obese).
  final double bodyCondition;
  final double temperature;
  final HealthStatus health;
  final ReproStatus repro;
  final int calvings;
  final DateTime? lastCalving;
  final DateTime? dueDate;
  final double? milkPerDay;
  final DateTime? lastDeworming;
  final String paddock;
  final String notes;
  final List<Vaccine> vaccines;
  final List<WeightRecord> weights;

  // GPS collar
  final double lat;
  final double lng;
  final DateTime lastSeen;
  final int battery;

  bool get hasFever => temperature >= 39.5;
  bool get needsCare => health != HealthStatus.saludable || hasFever;
  bool get lowBattery => battery <= 20;

  String get sizeLabel {
    if (heightCm < 115) return 'Chica';
    if (heightCm < 135) return 'Mediana';
    return 'Grande';
  }

  int vaccinesPending(DateTime now) => vaccines.where((v) => v.statusAt(now) != VaccineStatus.alDia).length;

  /// Last recorded weight on or before [date] (falls back to the oldest record).
  double weightOn(DateTime date) {
    if (weights.isEmpty) return weightKg;
    var best = weights.first;
    for (final w in weights) {
      if (!w.date.isAfter(date)) best = w;
    }
    return best.kg;
  }

  Cow copyWith({
    String? name,
    String? tag,
    String? breed,
    CowCategory? category,
    Purpose? purpose,
    DateTime? birthDate,
    double? weightKg,
    double? heightCm,
    double? bodyCondition,
    double? temperature,
    HealthStatus? health,
    ReproStatus? repro,
    String? paddock,
    String? notes,
    List<Vaccine>? vaccines,
    List<WeightRecord>? weights,
    double? lat,
    double? lng,
    DateTime? lastSeen,
    int? battery,
  }) {
    return Cow(
      id: id,
      name: name ?? this.name,
      tag: tag ?? this.tag,
      breed: breed ?? this.breed,
      category: category ?? this.category,
      purpose: purpose ?? this.purpose,
      birthDate: birthDate ?? this.birthDate,
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      bodyCondition: bodyCondition ?? this.bodyCondition,
      temperature: temperature ?? this.temperature,
      health: health ?? this.health,
      repro: repro ?? this.repro,
      paddock: paddock ?? this.paddock,
      notes: notes ?? this.notes,
      vaccines: vaccines ?? this.vaccines,
      weights: weights ?? this.weights,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      lastSeen: lastSeen ?? this.lastSeen,
      battery: battery ?? this.battery,
      calvings: calvings,
      lastCalving: lastCalving,
      dueDate: dueDate,
      milkPerDay: milkPerDay,
      lastDeworming: lastDeworming,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'tag': tag,
    'breed': breed,
    'category': category.name,
    'purpose': purpose.name,
    'birthDate': birthDate.toIso8601String(),
    'weightKg': weightKg,
    'heightCm': heightCm,
    'bodyCondition': bodyCondition,
    'temperature': temperature,
    'health': health.name,
    'repro': repro.name,
    'calvings': calvings,
    'lastCalving': lastCalving?.toIso8601String(),
    'dueDate': dueDate?.toIso8601String(),
    'milkPerDay': milkPerDay,
    'lastDeworming': lastDeworming?.toIso8601String(),
    'paddock': paddock,
    'notes': notes,
    'vaccines': vaccines.map((v) => v.toJson()).toList(),
    'weights': weights.map((w) => w.toJson()).toList(),
    'lat': lat,
    'lng': lng,
    'lastSeen': lastSeen.toIso8601String(),
    'battery': battery,
  };

  factory Cow.fromJson(Map<String, dynamic> j) {
    DateTime? date(String key) => j[key] == null ? null : DateTime.parse(j[key] as String);
    return Cow(
      id: j['id'] as String,
      name: j['name'] as String,
      tag: j['tag'] as String,
      breed: j['breed'] as String,
      category: CowCategory.values.byName(j['category'] as String),
      purpose: Purpose.values.byName(j['purpose'] as String),
      birthDate: DateTime.parse(j['birthDate'] as String),
      weightKg: (j['weightKg'] as num).toDouble(),
      heightCm: (j['heightCm'] as num).toDouble(),
      bodyCondition: (j['bodyCondition'] as num).toDouble(),
      temperature: (j['temperature'] as num).toDouble(),
      health: HealthStatus.values.byName(j['health'] as String),
      repro: ReproStatus.values.byName(j['repro'] as String),
      calvings: j['calvings'] as int? ?? 0,
      lastCalving: date('lastCalving'),
      dueDate: date('dueDate'),
      milkPerDay: (j['milkPerDay'] as num?)?.toDouble(),
      lastDeworming: date('lastDeworming'),
      paddock: j['paddock'] as String,
      notes: j['notes'] as String? ?? '',
      vaccines: [for (final v in (j['vaccines'] as List? ?? const [])) Vaccine.fromJson(v as Map<String, dynamic>)],
      weights: [for (final w in (j['weights'] as List? ?? const [])) WeightRecord.fromJson(w as Map<String, dynamic>)],
      lat: (j['lat'] as num).toDouble(),
      lng: (j['lng'] as num).toDouble(),
      lastSeen: DateTime.parse(j['lastSeen'] as String),
      battery: j['battery'] as int? ?? 100,
    );
  }
}
