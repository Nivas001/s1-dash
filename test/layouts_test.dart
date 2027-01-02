import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart' show CustomPaint, SizedBox;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/layouts/cruise_badge.dart';
import 'package:opendash/layouts/dash_layout.dart';
import 'package:opendash/layouts/departures_painter.dart';
import 'package:opendash/layouts/layout_batch.dart';
import 'package:opendash/layouts/layout_host.dart';
import 'package:opendash/layouts/layout_kit.dart';
import 'package:opendash/layouts/layout_skin.dart';
import 'package:opendash/layouts/ride_frame.dart';
import 'package:opendash/layouts/roar_painter.dart';
import 'package:opendash/layouts/turbo_painter.dart';
import 'package:opendash/layouts/turn_signals.dart';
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

    test('cruise shows only while it holds the speed, never in reverse', () {
      const on = VehicleData(
        cruiseMode: CruiseMode.active,
        cruiseSetSpeed: 48,
        speed: 49,
      );
      expect(rideFrameOf(on).cruise, isTrue);
      expect(cruiseWords(rideFrameOf(on)), 'CRUISE 48');
      expect(
        rideFrameOf(const VehicleData(cruiseMode: CruiseMode.standby)).cruise,
        isFalse,
      );
      expect(rideFrameOf(on.copyWith(reverse: true)).cruise, isFalse);
      expect(cruiseWords(const RideFrame(cruise: true)), 'CRUISE ON');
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

  test('half the frames only at a standstill with nothing going on', () {
    bool calm(RideFrame f, {double modeAt = -99, double bootAt = 0}) =>
        drawsCalmly(f, 10, modeAt: modeAt, bootAt: bootAt);
    expect(calm(const RideFrame()), isTrue);
    expect(calm(const RideFrame(speed: 1, parked: false)), isFalse);
    expect(calm(const RideFrame(turnLeft: true)), isFalse);
    expect(calm(const RideFrame(turnRight: true)), isFalse);
    expect(calm(const RideFrame(), modeAt: 9), isFalse);
    expect(calm(const RideFrame(), bootAt: 8), isFalse);
    // The unlock animation starts a layout up a moment from now.
    expect(calm(const RideFrame(), bootAt: 11), isFalse);
  });

  test('kept text stays bounded while the numbers keep changing', () {
    for (var i = 0; i < 900; i++) {
      final rec = ui.PictureRecorder();
      drawText(
        ui.Canvas(rec),
        '$i',
        0,
        0,
        size: 40,
        color: const ui.Color(0xFFFFFFFF),
      );
      rec.endRecording().dispose();
    }
    expect(keptTexts, lessThanOrEqualTo(160));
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

  group('turn signals', () {
    Future<List<int>> pixels(SignalStyle s, int dir, double t) async {
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      turnSignal(c, s, const ui.Offset(60, 40), dir, true, t, 40);
      final im = await rec.endRecording().toImage(120, 80);
      final data = await im.toByteData();
      im.dispose();
      return data!.buffer.asUint8List();
    }

    testWidgets(
      'every style is its own, lights for either side and goes out between flashes',
      (tester) async {
        await tester.runAsync(() async {
          final seen = <String>{};
          for (final s in SignalStyle.values) {
            final right = await pixels(s, 1, .2),
                left = await pixels(s, -1, .2);
            expect(right.any((b) => b > 0), isTrue, reason: s.name);
            // The left signal is the right one mirrored: it points the other way.
            double lean(List<int> px) {
              var sum = 0.0, all = 0.0;
              for (var i = 3; i < px.length; i += 4) {
                sum += px[i] * ((i ~/ 4) % 120 - 59.5);
                all += px[i];
              }
              return sum / all;
            }

            expect(lean(left), closeTo(-lean(right), .6), reason: s.name);
            seen.add(right.join(','));
            final gap = await pixels(s, 1, .5);
            expect(signalLit(.5), isFalse);
            if (s != SignalStyle.flaps) {
              expect(gap.every((b) => b == 0), isTrue, reason: s.name);
            }
          }
          expect(seen, hasLength(SignalStyle.values.length));
        });
      },
    );
  });

  testWidgets(
    'every full layout shows the cruise badge while cruise holds, and drops it after',
    (tester) async {
      tester.view.physicalSize = const ui.Size(1280, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        PrefsKeys.dashLayout: 'ember',
        PrefsKeys.unlockAnimation: false,
      });
      await PrefsService.init();
      await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
      await tester.pump(const Duration(seconds: 2));
      final c = ProviderScope.containerOf(
        tester.element(find.byType(OpenDashApp)),
      );
      final v = c.read(vehicleProvider.notifier)..setLocked(false);
      v.setVehicleState(VehicleState.ready);
      v.setSpeed(45);
      await tester.pump(const Duration(seconds: 3));
      final badge = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.foregroundPainter is CruisePainter,
      );
      for (final l in DashLayout.values.where((l) => l.full)) {
        c.read(dashLayoutProvider.notifier).select(l);
        v.setCruise(CruiseMode.active);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(badge, findsOneWidget, reason: l.name);
        v.setCruise(CruiseMode.off);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(badge, findsNothing, reason: l.name);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    },
  );

  test('cruise plates keep clear of the bars, the alert strip and the side buttons', () {
    for (final l in DashLayout.values.where((l) => l.full)) {
      final p = cruisePlateOf(l).at;
      expect(p.dy, inInclusiveRange(110, 610), reason: l.name);
      expect(p.dx, inInclusiveRange(130, 1000), reason: l.name);
    }
  });

  group('the picture layouts', () {
    test('every picture they can ask for is in the app', () {
      for (final name in [...roarPictures, ...turboPictures]) {
        expect(File('assets/layouts/$name').existsSync(), isTrue, reason: name);
      }
    });

    testWidgets('ride a long way, pictures loaded, without a bad position', (
      tester,
    ) async {
      for (final layout in [
        DashLayout.roar,
        DashLayout.departures,
        DashLayout.turbo,
        DashLayout.wave,
      ]) {
        final art = artFor(layout);
        var now = 0.0;
        void ride(RideMode mode, double speed, int frames) {
          for (var i = 0; i < frames; i++) {
            now += 1 / 30;
            final recorder = ui.PictureRecorder();
            ArtPainter(
              art: art,
              frame: RideFrame(
                speed: speed,
                mode: mode,
                battery: 60,
                batteryKnown: true,
                range: 80,
                rangeKnown: true,
                tripKm: 1284.6,
                powerKw: -10.4,
                turnRight: i % 90 < 45,
                parked: speed == 0,
              ),
              times: LayoutTimes(
                now: now,
                mode: mode,
                prevMode: RideMode.eco,
                modeAt: 2,
                bootAt: 0,
              ),
              night: i.isOdd,
            ).paint(ui.Canvas(recorder), layoutSize);
            recorder.endRecording().dispose();
          }
        }

        for (final mode in RideMode.values) {
          ride(mode, mode == RideMode.reverse ? 4 : 0, 2);
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          ride(mode, mode == RideMode.reverse ? 4 : 104, 120);
        }
        art.dispose();
        expect(tester.takeException(), isNull, reason: layout.label);
      }
    });

    test('a reading too long for six flaps loses decimals, never digits', () {
      expect(flapFigures('114 km'), ' 114KM');
      expect(flapFigures('12.6 km'), '12.6KM');
      expect(flapFigures('128.4 km'), ' 128KM');
      expect(flapFigures('1284.6 km'), '1284KM');
      expect(flapFigures('12846.2 km'), ' 12846');
      expect(flapFigures('-10.2 kW'), ' -10KW');
      expect(flapFigures('--'), '    --');
    });

    test('starting up never touches the speed on the move', () {
      LayoutTimes at(double now) => LayoutTimes(
        now: now,
        mode: RideMode.hyper,
        prevMode: RideMode.hyper,
        modeAt: -99,
        bootAt: 0,
      );
      const moving = RideFrame(speed: 106, parked: false);
      const still = RideFrame(speed: 0, parked: false);
      expect(startsUp(moving, at(.1), .45), isFalse);
      expect(startsUp(still, at(.1), .45), isTrue);
      expect(startsUp(still, at(.6), .45), isFalse);
      expect(boardFigures(moving), '106');
      expect(boardFigures(const RideFrame(speed: 8, parked: false)), '  8');
      expect(boardFigures(const RideFrame()), ' P ');
    });

    test('their trunk and Android Auto keys stay readable', () {
      double contrast(ui.Color a, ui.Color b) {
        final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
        return x > y ? x / y : y / x;
      }

      final dressed = DashLayout.values.where(
        (l) => layoutSkin(l, RideMode.eco, true) != null,
      );
      expect(dressed, hasLength(11));
      for (final layout in dressed) {
        for (final mode in RideMode.values) {
          for (final night in [true, false]) {
            final skin = layoutSkin(layout, mode, night)!;
            final at = '${layout.label} $mode night=$night';
            expect(
              contrast(skin.ink, skin.paper),
              greaterThan(4.5),
              reason: at,
            );
            expect(contrast(skin.litInk, skin.lit), greaterThan(3), reason: at);
          }
        }
      }
    });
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
