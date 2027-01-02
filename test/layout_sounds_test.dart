import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/layouts/dash_layout.dart';
import 'package:opendash/layouts/layout_sounds.dart';
import 'package:opendash/layouts/ride_frame.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/services/platform_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/apps_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dragon Gate and Mixtape: their own sounds, and Android Auto within reach
/// while riding.
void main() {
  Finder k(String id) => find.byKey(ValueKey(id));

  test('a layout with sounds has a file for every one, and only those do', () {
    for (final layout in DashLayout.values) {
      for (final cue in LayoutCue.values) {
        final asset = cueAsset(layout, cue);
        expect(asset != null, layout.cues, reason: layout.name);
        if (asset != null) {
          expect(File(asset).existsSync(), isTrue, reason: asset);
        }
      }
    }
  });

  test('every full layout has sounds of its own, no two alike', () {
    expect(DashLayout.values.where((l) => l.full && !l.cues), isEmpty);
    final seen = <String, String>{};
    for (final f in Directory('assets/sounds').listSync().whereType<File>()) {
      if (!f.path.endsWith('.wav')) continue;
      final twin = seen[String.fromCharCodes(f.readAsBytesSync())];
      expect(twin, isNull, reason: '${f.path} is the same as $twin');
      seen[String.fromCharCodes(f.readAsBytesSync())] = f.path;
    }
    expect(seen, hasLength(17 * 7));
  });

  test('leaving park plays the start-up sound; a mode change its own', () {
    const parked = (parked: true, mode: RideMode.eco);
    const eco = (parked: false, mode: RideMode.eco);
    const sport = (parked: false, mode: RideMode.sport);
    expect(cueFor(parked, sport), LayoutCue.start);
    expect(cueFor(eco, sport), LayoutCue.sport);
    expect(cueFor(eco, eco), isNull);
    expect(cueFor(eco, parked), isNull);
    expect(cueFor(parked, (parked: true, mode: RideMode.sport)), isNull);
  });

  group('the riding loop', () {
    test('there is one for every layout with sounds', () {
      for (final l in DashLayout.values) {
        expect(rideAsset(l) != null, l.cues, reason: l.name);
        if (rideAsset(l) case final a?) {
          expect(File(a).existsSync(), isTrue, reason: a);
        }
      }
    });

    test('is silent stopped, and always faster and louder with speed', () {
      expect(rideToneFor(0).level, 0);
      for (var s = 2; s <= 110; s++) {
        expect(rideToneFor(s).rate, greaterThan(rideToneFor(s - 1).rate));
        expect(rideToneFor(s).level, greaterThan(rideToneFor(s - 1).level));
      }
      // What the head unit's player can do.
      expect(rideToneFor(1).rate, greaterThan(.5));
      expect(rideToneFor(200).rate, lessThanOrEqualTo(2));
    });

    test('goes quiet for calls, music, park and a silent scooter', () {
      const riding = VehicleData(speed: 40, vehicleState: VehicleState.ready);
      expect(rideLoopStateOf(riding).quiet, isFalse);
      for (final v in [
        riding.copyWith(callActive: true),
        riding.copyWith(callIncoming: true),
        riding.copyWith(mediaPlaying: true),
        riding.copyWith(hhmisStale: true),
        riding.copyWith(vehicleState: VehicleState.parked),
      ]) {
        expect(rideLoopStateOf(v).quiet, isTrue);
      }
    });

    test('follows the speed, says nothing twice, and stops once', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(LayoutCues.channel, (call) async {
            calls.add(call.method);
            return null;
          });
      final loop = RideLoop(DashLayout.turbo);
      await loop.update(speed: 0, quiet: false, volume: 60);
      expect(calls, isEmpty);
      await loop.update(speed: 30, quiet: false, volume: 60);
      await loop.update(speed: 30, quiet: false, volume: 60);
      await loop.update(speed: 31, quiet: false, volume: 60);
      await loop.update(speed: 31, quiet: true, volume: 60);
      await loop.stop();
      expect(calls, ['ride', 'ride', 'rideStop']);
      final none = RideLoop(DashLayout.standard);
      await none.update(speed: 30, quiet: false, volume: 60);
      expect(calls, hasLength(3));
    });
  });

  group('playing', () {
    final played = <String>[];
    late ProviderContainer c;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await PrefsService.init();
      played.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(LayoutCues.channel, (call) async {
            played.add((call.arguments as Map)['asset'] as String);
            return null;
          });
      c = ProviderContainer();
      addTearDown(c.dispose);
    });

    test(
      'plays, and stays silent when turned off or for a layout without sounds',
      () async {
        await c
            .read(layoutCuesProvider)
            .play(DashLayout.dragon, LayoutCue.hyper);
        expect(played, ['assets/sounds/dragon_hyper.wav']);
        await c
            .read(layoutCuesProvider)
            .play(DashLayout.standard, LayoutCue.hyper);
        c.read(layoutCuesOnProvider.notifier).set(false);
        await c
            .read(layoutCuesProvider)
            .play(DashLayout.dragon, LayoutCue.hyper);
        expect(played, hasLength(1));
      },
    );

    test('never over a phone call or a critical alert', () async {
      final v = c.read(vehicleProvider.notifier);
      v.simulateIncomingCall();
      await c.read(layoutCuesProvider).play(DashLayout.mixtape, LayoutCue.eco);
      v.endCall();
      v.setThermalRunaway(true);
      await c.read(layoutCuesProvider).play(DashLayout.mixtape, LayoutCue.eco);
      expect(played, isEmpty);
    });
  });

  group('Android Auto on a full layout', () {
    late ProviderContainer container;
    late MockPlatformService platform;

    Future<void> pumpDash(
      WidgetTester tester, {
      required bool installed,
    }) async {
      SharedPreferences.setMockInitialValues({
        PrefsKeys.dashLayout: 'dragon',
        PrefsKeys.unlockAnimation: false,
      });
      await PrefsService.init();
      platform = MockPlatformService();
      if (installed) platform.setInstalled('com.andrerinas.headunitrevived');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [platformServiceProvider.overrideWithValue(platform)],
          child: const OpenDashApp(),
        ),
      );
      await tester.pump();
      container = ProviderScope.containerOf(
        tester.element(find.byType(OpenDashApp)),
      );
      await tester.pump(const Duration(seconds: 2));
      container.read(vehicleProvider.notifier).setLocked(false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
    }

    testWidgets(
      'is there parked and riding, and opens while riding; the trunk is there only parked',
      (tester) async {
        await pumpDash(tester, installed: true);
        expect(k('dash-projection'), findsOneWidget);
        expect(k('dash-trunk'), findsOneWidget);
        final place = tester.getTopLeft(k('dash-projection'));
        container.read(vehicleProvider.notifier).setSpeed(45);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(k('dash-trunk'), findsNothing);
        expect(tester.getTopLeft(k('dash-projection')), place);
        await tester.tap(k('dash-projection'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(container.read(mockAppProvider)?.id, 'android-auto');
        await tester.pump(const Duration(seconds: 6));
      },
    );

    testWidgets('not installed, riding: says to stop, and opens nothing', (
      tester,
    ) async {
      await pumpDash(tester, installed: false);
      container.read(vehicleProvider.notifier).setSpeed(45);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(k('dash-projection'));
      await tester.pump();
      expect(container.read(mockAppProvider), isNull);
      expect(
        find.textContaining('Stop to set up Android Auto'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 6));
    });
  });
}
