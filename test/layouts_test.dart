import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/layouts/dash_layout.dart';
import 'package:opendash/layouts/layout_host.dart';
import 'package:opendash/layouts/layout_kit.dart';
import 'package:opendash/layouts/ride_frame.dart';
import 'package:opendash/layouts/unlock_reveal.dart';
import 'package:opendash/main.dart';
import 'package:opendash/models/vehicle_data.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/sound_settings.dart';
import 'package:opendash/widgets/gauges/speed_dial.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('DashLayout', () {
    test('an unknown saved name falls back to the standard dial', () {
      expect(DashLayout.parse('nope'), DashLayout.standard);
      expect(DashLayout.parse('ember'), DashLayout.ember);
      expect(DashLayout.standard.full, isFalse);
      expect(DashLayout.ember.full, isTrue);
    });
  });

  group('rideFrameOf', () {
    test('reverse wins over the drive mode, and the label says so', () {
      final f = rideFrameOf(
        const VehicleData(driveMode: DriveMode.sport, reverse: true),
      );
      expect(f.mode, RideMode.reverse);
      expect(f.modeLabel, 'REVERSE');
      expect(
        rideFrameOf(const VehicleData(driveMode: DriveMode.hyper)).mode,
        RideMode.hyper,
      );
    });

    test('hill hold counts only at a standstill', () {
      expect(
        rideFrameOf(const VehicleData(hillHoldActive: true, speed: 0)).hillHold,
        isTrue,
      );
      expect(
        rideFrameOf(const VehicleData(hillHoldActive: true, speed: 4)).hillHold,
        isFalse,
      );
    });
  });

  group('every full layout', () {
    void paintOnce(LayoutArt art, RideFrame f, LayoutTimes times, bool night) {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      ArtPainter(
        art: art,
        frame: f,
        times: times,
        night: night,
      ).paint(canvas, layoutSize);
      recorder.endRecording().dispose();
    }

    for (final layout in DashLayout.values.where((l) => l.full)) {
      test(
        '${layout.label} paints every mode, by day and night, through start-up and a mode change',
        () {
          final art = artFor(layout);
          for (final mode in RideMode.values) {
            for (final night in [true, false]) {
              for (final (now, modeAt, bootAt) in [
                (0.5, -99.0, 0.0),
                (3.0, -99.0, 0.0),
                (5.0, 4.6, 0.0),
                (9.0, 4.6, 0.0),
              ]) {
                final f = RideFrame(
                  speed: 64,
                  mode: mode,
                  modeLabel: mode.name.toUpperCase(),
                  battery: 78,
                  batteryKnown: true,
                  powerKw: mode == RideMode.reverse ? -1.2 : 4.5,
                  powerFraction: .5,
                  regen: mode == RideMode.reverse,
                  turnLeft: true,
                  highBeam: night,
                  parked: false,
                );
                final times = LayoutTimes(
                  now: now,
                  mode: mode,
                  prevMode: RideMode.eco,
                  modeAt: modeAt,
                  bootAt: bootAt,
                );
                expect(
                  () => paintOnce(art, f, times, night),
                  returnsNormally,
                  reason: '$mode night=$night t=$now',
                );
              }
            }
          }
        },
      );
    }
  });

  testWidgets(
    'with Ember chosen, the dashboard draws the layout instead of the dial',
    (tester) async {
      SharedPreferences.setMockInitialValues({PrefsKeys.dashLayout: 'ember'});
      await PrefsService.init();
      await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(OpenDashApp)),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 500));
      container.read(vehicleProvider.notifier).setLocked(false);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));
      expect(container.read(dashLayoutProvider), DashLayout.ember);
      expect(find.byType(LayoutHost), findsOneWidget);
      expect(find.byType(SpeedDial), findsNothing);

      container.read(dashLayoutProvider.notifier).select(DashLayout.standard);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(LayoutHost), findsNothing);
      expect(find.byType(SpeedDial), findsOneWidget);
      expect(PrefsService.getString(PrefsKeys.dashLayout, ''), 'standard');
    },
  );

  test('the unlock animation paints through every stage, by day and night', () {
    for (final night in [true, false]) {
      for (var u = 0.0; u <= 3.4; u += .1) {
        final recorder = ui.PictureRecorder();
        UnlockRevealPainter(
          u: u,
          accent: unlockAccent(DashLayout.ember),
          night: night,
        ).paint(ui.Canvas(recorder), layoutSize);
        recorder.endRecording().dispose();
      }
    }
  });

  Future<ProviderContainer> unlockApp(
    WidgetTester tester,
    Map<String, Object> prefs,
  ) async {
    SharedPreferences.setMockInitialValues(prefs);
    await PrefsService.init();
    await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(OpenDashApp)),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    container.read(vehicleProvider.notifier).setLocked(false);
    await tester.pump();
    return container;
  }

  testWidgets('unlocking plays the animation once, then it clears', (
    tester,
  ) async {
    final container = await unlockApp(tester, {PrefsKeys.dashLayout: 'ember'});
    expect(container.read(unlockRevealProvider), isNotNull);
    expect(find.byType(UnlockRevealOverlay), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(container.read(unlockRevealProvider), isNotNull);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 100));
    expect(container.read(unlockRevealProvider), isNull);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets(
    'with the unlock animation off, unlocking opens the dashboard straight away',
    (tester) async {
      final container = await unlockApp(tester, {
        PrefsKeys.unlockAnimation: false,
      });
      expect(container.read(unlockRevealProvider), isNull);
      await tester.pump(const Duration(seconds: 5));
    },
  );

  group('layout engine sound', () {
    Future<ProviderContainer> container(Map<String, Object> prefs) async {
      SharedPreferences.setMockInitialValues(prefs);
      await PrefsService.init();
      final c = ProviderContainer();
      addTearDown(c.dispose);
      return c;
    }

    test('picking a layout switches the scooter to its engine sound', () async {
      final c = await container({});
      c.read(soundSettingsProvider.notifier).setPreset(SoundPreset.bolt);
      c.read(dashLayoutProvider.notifier).select(DashLayout.ember);
      expect(c.read(soundSettingsProvider).preset, SoundPreset.vintage);
      c.read(dashLayoutProvider.notifier).select(DashLayout.pulse);
      expect(c.read(soundSettingsProvider).preset, SoundPreset.eclipse);
    });

    test(
      'with the setting off, the engine sound stays as the rider set it',
      () async {
        final c = await container({PrefsKeys.layoutSound: false});
        c.read(soundSettingsProvider.notifier).setPreset(SoundPreset.bolt);
        c.read(dashLayoutProvider.notifier).select(DashLayout.ember);
        expect(c.read(soundSettingsProvider).preset, SoundPreset.bolt);
      },
    );

    test('the standard dial leaves the engine sound alone', () async {
      final c = await container({PrefsKeys.dashLayout: 'ember'});
      c.read(soundSettingsProvider.notifier).setPreset(SoundPreset.vintage);
      c.read(dashLayoutProvider.notifier).select(DashLayout.standard);
      expect(c.read(soundSettingsProvider).preset, SoundPreset.vintage);
    });
  });
}
