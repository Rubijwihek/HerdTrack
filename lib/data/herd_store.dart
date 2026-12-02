import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cow.dart';
import '../models/ranch.dart';
import '../services/ble_telemetry_service.dart';
import '../utils/format.dart';
import 'seed_data.dart';

/// Fired when a collar crosses the geofence in either direction.
class RangeEvent {
  RangeEvent({required this.cow, required this.left, required this.distance});

  final Cow cow;
  final bool left;
  final double distance;
}

enum AlertKind { outOfRange, fever, health, vaccine, calving, battery }

class HerdAlert {
  const HerdAlert({
    required this.kind,
    required this.cow,
    required this.title,
    required this.detail,
    required this.severity,
  });

  final AlertKind kind;
  final Cow cow;
  final String title;
  final String detail;

  /// 0 = critical, 1 = warning, 2 = info.
  final int severity;
}

class _Wander {
  _Wander(this.target, this.linger, this.speed);

  Offset target;
  int linger;
  double speed;
}

/// Single source of truth for the herd. Everything lives in memory and is
/// mirrored to SharedPreferences as JSON — there is no backend.
class HerdStore extends ChangeNotifier {
  HerdStore._(this._prefs, this._cows, this._ranch, this._simulationAllowed) {
    _liveCowId = _prefs.getString(_liveCowKey) ?? (_cows.isNotEmpty ? _cows.first.id : null);
    ble.onPacket = _handleBlePacket;
    ble.addListener(notifyListeners);
  }

  static const _cowsKey = 'herd.cows.v1';
  static const _ranchKey = 'herd.ranch.v1';
  static const _liveCowKey = 'herd.liveCow.v1';
  static const tick = Duration(milliseconds: 1600);

  /// Loads persisted data, seeding the demo herd on first launch.
  /// Pass `allowSimulation: false` in tests to keep the collars still.
  static Future<HerdStore> load({bool allowSimulation = true}) async {
    final prefs = await SharedPreferences.getInstance();

    var ranch = RanchSettings.demo;
    final ranchRaw = prefs.getString(_ranchKey);
    if (ranchRaw != null) {
      try {
        ranch = RanchSettings.fromJson(jsonDecode(ranchRaw) as Map<String, dynamic>);
      } catch (_) {}
    }

    List<Cow>? cows;
    final cowsRaw = prefs.getString(_cowsKey);
    if (cowsRaw != null) {
      try {
        cows = [for (final j in jsonDecode(cowsRaw) as List) Cow.fromJson(j as Map<String, dynamic>)];
      } catch (_) {}
    }

    final store = HerdStore._(prefs, cows ?? buildSeedHerd(ranch), ranch, allowSimulation);
    if (cows == null) await store._saveCows();
    store._syncInside();
    store._applySimulation();
    return store;
  }

  final SharedPreferences _prefs;
  final List<Cow> _cows;
  RanchSettings _ranch;
  final bool _simulationAllowed;

  final _events = StreamController<RangeEvent>.broadcast();
  final _inside = <String, bool>{};
  final BleTelemetryService ble = BleTelemetryService();
  String? _liveCowId;

  List<Cow> get cows => List.unmodifiable(_cows);
  RanchSettings get ranch => _ranch;
  Stream<RangeEvent> get rangeEvents => _events.stream;
  bool get simulating => _timer != null;
  String? get liveCowId => (_liveCowId != null && byId(_liveCowId!) != null)
      ? _liveCowId
      : (_cows.isNotEmpty ? _cows.first.id : null);
  Cow? get liveCow => liveCowId == null ? null : byId(liveCowId!);

  Future<void> setLiveCow(String cowId) async {
    _liveCowId = cowId;
    await _prefs.setString(_liveCowKey, cowId);
    notifyListeners();
  }

  /// Recenters the ranch map on real GPS coordinates and preserves the
  /// relative positions of the other (simulated) cows around the new center.
  Future<void> centerRanchAt(double lat, double lng) async {
    final oldRanch = _ranch;
    final newRanch = _ranch.copyWith(centerLat: lat, centerLng: lng);
    final activeLiveId = liveCowId;
    for (var i = 0; i < _cows.length; i++) {
      final c = _cows[i];
      if (c.id == activeLiveId && ble.lastPacket?.hasValidCoordinates == true) {
        continue;
      }
      final rel = oldRanch.toMeters(c.lat, c.lng);
      final (newLat, newLng) = newRanch.fromMeters(rel);
      _cows[i] = c.copyWith(lat: newLat, lng: newLng);
    }
    _ranch = newRanch;
    _wander.clear();
    _syncInside();
    notifyListeners();
    await _prefs.setString(_ranchKey, jsonEncode(_ranch.toJson()));
    await _saveCows();
  }

  void _handleBlePacket(BleTelemetryPacket packet) {
    if (_cows.isEmpty) return;

    var idx = _cows.indexWhere((c) => c.tag.trim().toUpperCase() == packet.collarId.toUpperCase());
    if (idx < 0 && liveCowId != null) {
      idx = _cows.indexWhere((c) => c.id == liveCowId);
    }
    if (idx < 0) idx = 0;

    final cow = _cows[idx];

    if (!packet.hasValidCoordinates) {
      _cows[idx] = cow.copyWith(lastSeen: packet.receivedAt);
      notifyListeners();
      return;
    }

    final updated = cow.copyWith(
      lat: packet.lat,
      lng: packet.lng,
      lastSeen: packet.receivedAt,
    );
    _cows[idx] = updated;

    // If ranch is still on Chihuahua demo coordinates and real fix is > 5 km away,
    // automatically center the ranch on the collar's first real GPS fix.
    final isDemoCenter =
        (_ranch.centerLat - RanchSettings.demo.centerLat).abs() < 0.0001 &&
        (_ranch.centerLng - RanchSettings.demo.centerLng).abs() < 0.0001;
    final distFromCenter = _ranch.toMeters(packet.lat, packet.lng).distance;
    if (isDemoCenter && distFromCenter > 5000) {
      unawaited(centerRanchAt(packet.lat, packet.lng));
      return;
    }

    final inside = isInside(updated);
    final was = _inside[updated.id];
    _inside[updated.id] = inside;
    if (was != null && was != inside) {
      _events.add(RangeEvent(cow: updated, left: !inside, distance: distanceOf(updated)));
    }

    unawaited(_saveCows());
    notifyListeners();
  }

  Cow? byId(String id) {
    for (final c in _cows) {
      if (c.id == id) return c;
    }
    return null;
  }

  Offset metersOf(Cow c) => _ranch.toMeters(c.lat, c.lng);
  double distanceOf(Cow c) => metersOf(c).distance;
  bool isInside(Cow c) => distanceOf(c) <= _ranch.radiusM;

  int get insideCount => _cows.where(isInside).length;
  int get outsideCount => _cows.length - insideCount;

  bool isTagTaken(String tag, {String? exceptId}) => _cows.any((c) => c.id != exceptId && c.tag.trim() == tag.trim());

  String newId() => 'c${DateTime.now().microsecondsSinceEpoch}';

  /// A random spot inside [paddock] for a freshly registered animal.
  (double lat, double lng) spawnPointIn(String paddock) {
    final r = zoneNamed(paddock).rect.deflate(40);
    final rnd = math.Random();
    return _ranch.fromMeters(Offset(r.left + rnd.nextDouble() * r.width, r.top + rnd.nextDouble() * r.height));
  }

  List<HerdAlert> get alerts {
    final now = DateTime.now();
    final out = <HerdAlert>[];
    for (final c in _cows) {
      final d = distanceOf(c);
      if (d > _ranch.radiusM) {
        out.add(
          HerdAlert(
            kind: AlertKind.outOfRange,
            cow: c,
            title: '${c.name} salió del perímetro',
            detail: '${fmtDistance(d - _ranch.radiusM)} fuera del cerco · ${fmtAgo(c.lastSeen, now)}',
            severity: 0,
          ),
        );
      }
      if (c.hasFever) {
        out.add(
          HerdAlert(
            kind: AlertKind.fever,
            cow: c,
            title: 'Fiebre en ${c.name}: ${fmtNum(c.temperature, decimals: 1)} °C',
            detail: '${c.health.label} · ${c.paddock}',
            severity: 0,
          ),
        );
      } else if (c.health != HealthStatus.saludable) {
        out.add(
          HerdAlert(
            kind: AlertKind.health,
            cow: c,
            title: '${c.name} ${c.health.label.toLowerCase()}',
            detail: c.notes.isEmpty ? c.paddock : c.notes,
            severity: c.health == HealthStatus.enferma ? 0 : 1,
          ),
        );
      }
      final overdue = c.vaccines.where((v) => v.statusAt(now) == VaccineStatus.vencida).toList();
      final soon = c.vaccines.where((v) => v.statusAt(now) == VaccineStatus.proxima).toList();
      if (overdue.isNotEmpty) {
        out.add(
          HerdAlert(
            kind: AlertKind.vaccine,
            cow: c,
            title: 'Vacuna vencida · ${c.name}',
            detail: overdue.map((v) => v.name).join(', '),
            severity: 1,
          ),
        );
      } else if (soon.isNotEmpty) {
        final days = daysUntil(soon.first.nextDue!, now);
        out.add(
          HerdAlert(
            kind: AlertKind.vaccine,
            cow: c,
            title: 'Vacuna próxima · ${c.name}',
            detail: '${soon.first.name} ${days == 0 ? 'hoy' : 'en $days días'}',
            severity: 2,
          ),
        );
      }
      final due = c.dueDate;
      if (due != null && c.repro == ReproStatus.gestante) {
        final days = daysUntil(due, now);
        if (days <= 30) {
          out.add(
            HerdAlert(
              kind: AlertKind.calving,
              cow: c,
              title: 'Parto próximo · ${c.name}',
              detail: days <= 0 ? 'Fecha probable: hoy' : 'Fecha probable en $days días (${fmtShortDate(due)})',
              severity: 2,
            ),
          );
        }
      }
      if (c.lowBattery) {
        out.add(
          HerdAlert(
            kind: AlertKind.battery,
            cow: c,
            title: 'Batería baja · ${c.name}',
            detail: 'Collar GPS al ${c.battery}%',
            severity: 2,
          ),
        );
      }
    }
    out.sort((a, b) => a.severity.compareTo(b.severity));
    return out;
  }

  // --- Mutations --------------------------------------------------------------

  Future<void> addCow(Cow cow) async {
    _cows.add(cow);
    _inside[cow.id] = isInside(cow);
    notifyListeners();
    await _saveCows();
  }

  Future<void> updateCow(Cow cow) async {
    final i = _cows.indexWhere((c) => c.id == cow.id);
    if (i < 0) return;
    _cows[i] = cow;
    notifyListeners();
    await _saveCows();
  }

  /// Removes the cow and returns where it was, so the UI can offer undo.
  Future<(int, Cow)?> deleteCow(String id) async {
    final i = _cows.indexWhere((c) => c.id == id);
    if (i < 0) return null;
    final removed = _cows.removeAt(i);
    _inside.remove(id);
    _wander.remove(id);
    notifyListeners();
    await _saveCows();
    return (i, removed);
  }

  Future<void> restoreCow(int index, Cow cow) async {
    _cows.insert(index.clamp(0, _cows.length), cow);
    _inside[cow.id] = isInside(cow);
    notifyListeners();
    await _saveCows();
  }

  Future<void> addWeight(String id, double kg, DateTime date) async {
    final c = byId(id);
    if (c == null) return;
    final weights = [...c.weights, WeightRecord(date, kg)]..sort((a, b) => a.date.compareTo(b.date));
    await updateCow(c.copyWith(weights: weights, weightKg: weights.last.kg));
  }

  Future<void> addVaccine(String id, Vaccine vaccine) async {
    final c = byId(id);
    if (c == null) return;
    await updateCow(c.copyWith(vaccines: [...c.vaccines, vaccine]));
  }

  Future<void> removeVaccine(String id, String vaccineId) async {
    final c = byId(id);
    if (c == null) return;
    await updateCow(c.copyWith(vaccines: c.vaccines.where((v) => v.id != vaccineId).toList()));
  }

  Future<void> updateRanch(RanchSettings ranch) async {
    _ranch = ranch;
    _syncInside();
    _applySimulation();
    notifyListeners();
    await _prefs.setString(_ranchKey, jsonEncode(ranch.toJson()));
  }

  /// Puts the ten demo animals back, keeping the ranch profile.
  Future<void> resetDemo() async {
    _cows
      ..clear()
      ..addAll(buildSeedHerd(_ranch));
    _wander.clear();
    _syncInside();
    notifyListeners();
    await _saveCows();
  }

  Future<void> _saveCows() => _prefs.setString(_cowsKey, jsonEncode([for (final c in _cows) c.toJson()]));

  void _syncInside() {
    _inside
      ..clear()
      ..addEntries(_cows.map((c) => MapEntry(c.id, isInside(c))));
  }

  // --- Simulated GPS collars --------------------------------------------------
  // Each cow grazes for a while, then walks to a new spot in its paddock.
  // Now and then a healthy cow wanders past the fence, which is what the
  // geofence alerts are for.

  Timer? _timer;
  final _wander = <String, _Wander>{};
  final _rnd = math.Random();
  var _tickCount = 0;

  void _applySimulation() {
    final on = _simulationAllowed && _ranch.simulate;
    if (on && _timer == null) {
      _timer = Timer.periodic(tick, (_) => _tick());
    } else if (!on) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _tick() {
    final now = DateTime.now();
    for (var i = 0; i < _cows.length; i++) {
      final c = _cows[i];
      if (ble.isConnected && c.id == liveCowId) continue;
      final pos = metersOf(c);
      final w = _wander.putIfAbsent(c.id, () => _initialWander(c, pos));
      Offset next;
      if (w.linger > 0) {
        w.linger--;
        next = pos + Offset(_rnd.nextDouble() - 0.5, _rnd.nextDouble() - 0.5) * 1.5;
      } else {
        final delta = w.target - pos;
        if (delta.distance <= w.speed) {
          next = w.target;
          w.linger = 6 + _rnd.nextInt(26);
          _pickTarget(c, w);
        } else {
          final heading = delta.direction + (_rnd.nextDouble() - 0.5) * 0.7;
          next = pos + Offset.fromDirection(heading, w.speed * (0.7 + _rnd.nextDouble() * 0.6));
        }
      }
      final (lat, lng) = _ranch.fromMeters(next);
      _cows[i] = c.copyWith(lat: lat, lng: lng, lastSeen: now);
    }

    for (final c in _cows) {
      final inside = isInside(c);
      final was = _inside[c.id];
      _inside[c.id] = inside;
      if (was != null && was != inside) {
        _events.add(RangeEvent(cow: c, left: !inside, distance: distanceOf(c)));
      }
    }

    if (++_tickCount % 8 == 0) _saveCows();
    notifyListeners();
  }

  _Wander _initialWander(Cow c, Offset pos) {
    final outside = pos.distance > _ranch.radiusM;
    return _Wander(
      pos,
      outside ? 22 + _rnd.nextInt(20) : _rnd.nextInt(18),
      c.category == CowCategory.toro ? 3.5 : 4 + _rnd.nextDouble() * 4,
    );
  }

  void _pickTarget(Cow c, _Wander w) {
    final zone = zoneNamed(c.paddock).rect;
    final canStray =
        (c.health == HealthStatus.saludable || c.health == HealthStatus.observacion) &&
        zone.center.distance < _ranch.radiusM;
    if (canStray && c.paddock != 'Corrales' && _rnd.nextDouble() < 0.08) {
      final heading = zone.center.direction + (_rnd.nextDouble() - 0.5) * 1.2;
      w.target = Offset.fromDirection(heading, _ranch.radiusM + 50 + _rnd.nextDouble() * 170);
    } else {
      final r = zone.deflate(25);
      w.target = Offset(r.left + _rnd.nextDouble() * r.width, r.top + _rnd.nextDouble() * r.height);
    }
  }

  @override
  void dispose() {
    ble.removeListener(notifyListeners);
    ble.dispose();
    _timer?.cancel();
    _events.close();
    super.dispose();
  }
}

/// Exposes the [HerdStore] to the widget tree and rebuilds dependents on change.
class HerdScope extends InheritedNotifier<HerdStore> {
  const HerdScope({super.key, required HerdStore store, required super.child}) : super(notifier: store);

  /// Subscribes the caller to store changes.
  static HerdStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HerdScope>()!.notifier!;

  /// Reads the store without subscribing (for callbacks).
  static HerdStore read(BuildContext context) => context.getInheritedWidgetOfExactType<HerdScope>()!.notifier!;
}
