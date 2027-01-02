import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/layouts/dash_layout.dart';
import 'package:opendash/layouts/layout_kit.dart';
import 'package:opendash/layouts/lock/lock_backdrop.dart';
import 'package:opendash/layouts/lock/lock_scene.dart';
import 'package:opendash/layouts/lock/lock_scenes.dart';
import 'package:opendash/layouts/unlock_reveal.dart';
import 'package:opendash/main.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/screens/locked/keypad.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/passcode_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<int> coverage(LockScene s, bool night, double u) async {
    final rec = ui.PictureRecorder(), c = ui.Canvas(rec)..scale(.1);
    s.open(c, night, u);
    final img = await rec.endRecording().toImage(128, 76);
    final px = (await img.toByteData())!;
    var on = 0;
    for (var i = 3; i < px.lengthInBytes; i += 4) {
      if (px.getUint8(i) > 200) on++;
    }
    img.dispose();
    return on * 100 ~/ (128 * 76);
  }

  test('every layout has a lock scene of its own', () {
    final scenes = [for (final l in DashLayout.values) lockSceneFor(l)];
    expect(scenes.map((s) => s.runtimeType).toSet(), hasLength(DashLayout.values.length));
    for (final s in scenes) {
      s.dispose();
    }
  });

  for (final layout in DashLayout.values) {
    testWidgets('${layout.name}: locked, every digit, then open', (tester) async {
      await tester.runAsync(() async {
        for (final night in [true, false]) {
          final s = lockSceneFor(layout);
          for (var n = 0; n <= 6; n++) {
            s.setDigits(n);
            s.advance(.05);
            final rec = ui.PictureRecorder(), c = ui.Canvas(rec);
            s.draw(c, night);
            s.key(c, Keypad.keySize, n.isOdd, night);
            rec.endRecording().dispose();
          }
          // It starts by hiding the dashboard and ends by leaving it be.
          expect(await coverage(s, night, 0), greaterThan(98));
          for (var u = .1; u < 2.9; u += .1) {
            s.advance(.1);
            await coverage(s, night, u);
          }
          expect(await coverage(s, night, 2.97), lessThan(3));
          expect(s.opensAt, inInclusiveRange(.5, 2));
          s.dispose();
        }
      });
    });

    test('${layout.name}: the words read on what they sit on', () {
      for (final night in [true, false]) {
        final s = lockSceneFor(layout), look = s.look(night);
        double ratio(Color a, Color b) {
          final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
          return x > y ? x / y : y / x;
        }

        expect(ratio(look.plate, look.base.critical), greaterThan(3.5), reason: 'Emergency, night $night');
        s.dispose();
      }
    });
  }

  Future<ProviderContainer> app(WidgetTester tester, DashLayout layout) async {
    SharedPreferences.setMockInitialValues({PrefsKeys.dashLayout: layout.name});
    await PrefsService.init();
    await tester.pumpWidget(const ProviderScope(child: OpenDashApp()));
    await tester.pump();
    final c = ProviderScope.containerOf(tester.element(find.byType(OpenDashApp)));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    return c;
  }

  testWidgets('the real lock screen is handed to the unlock animation', (tester) async {
    final c = await app(tester, DashLayout.truck);
    expect(find.byType(LockBackdrop), findsOneWidget);
    c.read(vehicleProvider.notifier).setLocked(false);
    await tester.pump();
    expect(c.read(unlockRevealProvider), isNotNull);
    expect(c.read(lockSceneProvider(DashLayout.truck)).shot, isNotNull);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 4));
    expect(c.read(unlockRevealProvider), isNull);
    expect(find.byType(LockBackdrop), findsNothing);
  });

  testWidgets('locking again half way uncovers the lock screen', (tester) async {
    final c = await app(tester, DashLayout.hole);
    c.read(vehicleProvider.notifier).setLocked(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    c.read(vehicleProvider.notifier).setLocked(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.read(unlockRevealProvider), isNull);
    expect(find.byType(LockBackdrop), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('with nobody there the scene comes to rest, and a digit wakes it', (tester) async {
    final c = await app(tester, DashLayout.ember);
    final scene = c.read(lockSceneProvider(DashLayout.ember));
    for (var i = 0; i < 140; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    final at = scene.t;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(scene.t, at);
    c.read(passcodeProvider.notifier).enterDigit(1);
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(scene.t, greaterThan(at));
    await tester.pump(const Duration(seconds: 4));
  });

  test('the canvas size the scenes draw on is the layouts\' own', () => expect(lockRect.size, layoutSize));
}
