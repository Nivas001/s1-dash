import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/layouts/dash_layout.dart';
import 'package:opendash/layouts/layout_sounds.dart';
import 'package:opendash/layouts/ride_frame.dart';
import 'package:opendash/main.dart';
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
            .play(DashLayout.ember, LayoutCue.hyper);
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
