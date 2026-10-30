import 'package:flutter_test/flutter_test.dart';
import 'package:herd_track/data/herd_store.dart';
import 'package:herd_track/models/cow.dart';
import 'package:herd_track/models/ranch.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('first launch seeds ten demo cows, two outside the geofence', () async {
    final store = await HerdStore.load(allowSimulation: false);
    expect(store.cows, hasLength(10));
    expect(store.outsideCount, 2);
    expect(store.alerts.where((a) => a.kind == AlertKind.outOfRange), hasLength(2));
  });

  test('add, update and delete persist across reloads', () async {
    final store = await HerdStore.load(allowSimulation: false);
    final (lat, lng) = store.spawnPointIn('Potrero Sur');
    final cow = store.cows.first.copyWith(name: 'Pinta', tag: '9999', lat: lat, lng: lng);
    final newCow = Cow.fromJson({...cow.toJson(), 'id': store.newId()});

    await store.addCow(newCow);
    await store.updateCow(newCow.copyWith(weightKg: 777));
    await store.deleteCow(store.cows.first.id);

    final reloaded = await HerdStore.load(allowSimulation: false);
    expect(reloaded.cows, hasLength(10));
    expect(reloaded.byId(newCow.id)?.weightKg, 777);
    expect(reloaded.isInside(reloaded.byId(newCow.id)!), isTrue);
    expect(reloaded.isTagTaken('9999'), isTrue);
  });

  test('cow JSON round-trips', () async {
    final store = await HerdStore.load(allowSimulation: false);
    for (final c in store.cows) {
      expect(Cow.fromJson(c.toJson()).toJson(), c.toJson());
    }
  });

  test('local projection is reversible', () {
    const ranch = RanchSettings.demo;
    final (lat, lng) = ranch.fromMeters(const Offset(320, -150));
    final back = ranch.toMeters(lat, lng);
    expect(back.dx, closeTo(320, 0.01));
    expect(back.dy, closeTo(-150, 0.01));
  });

  test('widening the geofence brings stray cows back in range', () async {
    final store = await HerdStore.load(allowSimulation: false);
    await store.updateRanch(store.ranch.copyWith(radiusM: 1000));
    expect(store.outsideCount, 0);
  });
}
