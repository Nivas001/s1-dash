import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/layouts/dash_layout.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/phone_remote.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Vehicle extends VehicleNotifier {
  _Vehicle(this.first);
  final VehicleData first;
  int locks = 0, boots = 0, checks = 0;
  bool deaf = false;

  @override
  VehicleData build() => first;
  @override
  Future<bool?> checkPasscode(String pin) async {
    checks++;
    return pin == VehicleNotifier.defaultPasscode;
  }

  @override
  void lockScooter() {
    locks++;
    if (!deaf) state = state.copyWith(lockState: 4);
  }

  @override
  void openTrunk() {
    boots++;
    if (!deaf) state = state.copyWith(trunkOpen: true, trunkStateKnown: true);
  }

  void drive() => state = state.copyWith(speed: 20);
}

const _pin = VehicleNotifier.defaultPasscode;
const _parked = VehicleData(hhmisConnected: true, trunkStateKnown: true);

void main() {
  late ProviderContainer c;
  late _Vehicle car;
  Future<Map<String, Object?>> ask(String what, {String pin = _pin, String arg = ''}) =>
      c.read(phoneRemoteProvider.notifier).act({'do': what, 'pin': pin, 'arg': arg});

  Future<void> start(VehicleData v) async {
    SharedPreferences.setMockInitialValues({});
    await PrefsService.init();
    car = _Vehicle(v);
    c = ProviderContainer(overrides: [vehicleProvider.overrideWith(() => car)]);
    addTearDown(c.dispose);
    c.read(phoneRemoteProvider);
    c.read(vehicleProvider);
  }

  TestWidgetsFlutterBinding.ensureInitialized();

  test('unlock, lock and boot each work with the PIN, and say so once it happened', () async {
    await start(_parked.copyWith(lockState: 4));
    expect(c.read(vehicleProvider).provenStopped, isTrue);
    expect(await ask('unlock'), containsPair('ok', true));
    expect(c.read(vehicleProvider).locked, isFalse);
    expect(await ask('boot'), allOf(containsPair('ok', true), containsPair('boot', 'open')));
    expect(await ask('lock'), allOf(containsPair('ok', true), containsPair('locked', true)));
    expect((car.boots, car.locks), (1, 1));
  });

  test('a wrong PIN does nothing, and five of them pause the phone', () async {
    await start(_parked);
    for (var left = 4; left > 0; left--) {
      expect(await ask('boot', pin: '000000'), allOf(containsPair('why', 'pin'), containsPair('left', left)));
    }
    expect(await ask('boot', pin: '000000'), containsPair('why', 'paused'));
    final asked = car.checks;
    expect(await ask('boot'), containsPair('why', 'paused'));
    expect(await ask('lock'), containsPair('why', 'paused'));
    expect(car.checks, asked);
    expect((car.boots, car.locks), (0, 0));
  });

  test('no PIN, no action', () async {
    await start(_parked);
    for (final p in ['', '12345', 'abcdef', '1234567']) {
      expect(await ask('lock', pin: p), containsPair('why', 'pin'));
    }
    expect((car.locks, car.checks), (0, 0));
  });

  test('nothing is sent while moving or without the vehicle', () async {
    await start(_parked);
    car.drive();
    for (final w in ['lock', 'boot', 'unlock', 'layout']) {
      expect(await ask(w, arg: 'ember'), containsPair('why', 'moving'));
    }
    await start(const VehicleData());
    expect(await ask('lock'), containsPair('why', 'no_vehicle'));
    expect((car.locks, car.boots), (0, 0));
  });

  test('the boot stays shut on a locked scooter', () async {
    await start(_parked.copyWith(lockState: 4));
    expect(await ask('boot'), containsPair('why', 'locked'));
    expect((car.boots, car.checks), (0, 0));
  });

  test('a lock the scooter never confirms is not called done', () async {
    await start(_parked);
    car.deaf = true;
    expect(await ask('lock'), containsPair('why', 'unconfirmed'));
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('the phone can change the layout, and only to one that exists', () async {
    await start(_parked);
    expect(await ask('layout', pin: '', arg: 'ember'), containsPair('layout', 'ember'));
    expect(c.read(dashLayoutProvider), DashLayout.ember);
    expect(await ask('layout', pin: '', arg: 'nope'), containsPair('why', 'unknown'));
    debugPrint('ok');
  });
}
