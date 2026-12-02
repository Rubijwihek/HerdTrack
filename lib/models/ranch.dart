import 'dart:math' as math;
import 'dart:ui';

class RanchSettings {
  const RanchSettings({
    required this.name,
    required this.owner,
    required this.place,
    required this.centerLat,
    required this.centerLng,
    required this.radiusM,
    required this.areaHa,
    this.simulate = true,
    this.onboarded = false,
  });

  static const demo = RanchSettings(
    name: 'Rancho La Esperanza',
    owner: 'José',
    place: 'Aldama, Chihuahua',
    centerLat: 28.8390,
    centerLng: -105.9110,
    radiusM: 600,
    areaHa: 113,
  );

  final String name;
  final String owner;
  final String place;
  final double centerLat;
  final double centerLng;

  /// Geofence radius around the ranch center, in meters.
  final double radiusM;
  final double areaHa;

  /// Whether the GPS collars are simulated (cows wander around).
  final bool simulate;
  final bool onboarded;

  RanchSettings copyWith({
    String? name,
    String? owner,
    String? place,
    double? centerLat,
    double? centerLng,
    double? radiusM,
    bool? simulate,
    bool? onboarded,
  }) {
    return RanchSettings(
      name: name ?? this.name,
      owner: owner ?? this.owner,
      place: place ?? this.place,
      centerLat: centerLat ?? this.centerLat,
      centerLng: centerLng ?? this.centerLng,
      radiusM: radiusM ?? this.radiusM,
      areaHa: areaHa,
      simulate: simulate ?? this.simulate,
      onboarded: onboarded ?? this.onboarded,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'owner': owner,
    'place': place,
    'centerLat': centerLat,
    'centerLng': centerLng,
    'radiusM': radiusM,
    'areaHa': areaHa,
    'simulate': simulate,
    'onboarded': onboarded,
  };

  factory RanchSettings.fromJson(Map<String, dynamic> j) => RanchSettings(
    name: j['name'] as String,
    owner: j['owner'] as String,
    place: j['place'] as String,
    centerLat: (j['centerLat'] as num).toDouble(),
    centerLng: (j['centerLng'] as num).toDouble(),
    radiusM: (j['radiusM'] as num).toDouble(),
    areaHa: (j['areaHa'] as num).toDouble(),
    simulate: j['simulate'] as bool? ?? true,
    onboarded: j['onboarded'] as bool? ?? false,
  );

  // --- Local projection -----------------------------------------------------
  // Positions are converted to meters east (x) and south (y) of the ranch
  // center. At ranch scale (< 2 km) a flat projection is accurate enough.

  static const _mPerDegLat = 110574.0;
  double get _mPerDegLng => 111320.0 * math.cos(centerLat * math.pi / 180);

  Offset toMeters(double lat, double lng) => Offset((lng - centerLng) * _mPerDegLng, -(lat - centerLat) * _mPerDegLat);

  (double lat, double lng) fromMeters(Offset m) => (centerLat - m.dy / _mPerDegLat, centerLng + m.dx / _mPerDegLng);
}

enum ZoneKind { house, corral, pasture, pond }

class RanchZone {
  const RanchZone(this.name, this.kind, this.rect);

  final String name;
  final ZoneKind kind;

  /// Bounds in meters relative to the ranch center (y grows southward).
  final Rect rect;
}

/// Fixed ranch layout drawn on the map. Cow paddocks match [kPaddocks].
const kRanchZones = [
  RanchZone('Casa', ZoneKind.house, Rect.fromLTRB(-420, -420, -160, -190)),
  RanchZone('Corrales', ZoneKind.corral, Rect.fromLTRB(-130, -420, 420, -190)),
  RanchZone('Potrero Norte', ZoneKind.pasture, Rect.fromLTRB(-420, -160, -15, 110)),
  RanchZone('Potrero Este', ZoneKind.pasture, Rect.fromLTRB(15, -160, 420, 110)),
  RanchZone('Potrero Sur', ZoneKind.pasture, Rect.fromLTRB(-420, 140, 120, 420)),
  RanchZone('Presa', ZoneKind.pond, Rect.fromLTRB(150, 140, 420, 420)),
];

RanchZone zoneNamed(String name) => kRanchZones.firstWhere((z) => z.name == name, orElse: () => kRanchZones[2]);
