import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opendash/layouts/dash_layout.dart';
import 'package:opendash/layouts/layout_host.dart';
import 'package:opendash/layouts/layout_kit.dart';
import 'package:opendash/layouts/layout_sounds.dart';
import 'package:opendash/providers/mock_provider.dart';
import 'package:opendash/screens/settings/sections/display_section.dart';
import 'package:opendash/services/prefs_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Layout sounds turned right down say so, and a layout on a parked scooter
/// draws half as often.
void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget child,
    Map<String, Object> prefs,
  ) async {
    SharedPreferences.setMockInitialValues(prefs);
    await PrefsService.init();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: Scaffold(body: child)),
      ),
    );
    await tester.pump();
    return ProviderScope.containerOf(tester.element(find.byWidget(child)));
  }

  testWidgets('a layout volume of nothing reads Muted, with what to do', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = await pump(
      tester,
      const SingleChildScrollView(child: DisplaySection()),
      {PrefsKeys.dashLayout: 'pinball', PrefsKeys.layoutCueVolume: 0},
    );
    final note = find.byKey(const ValueKey('layout-cues-muted'));
    expect(find.text('Muted'), findsOneWidget);
    expect(note, findsOneWidget);
    c.read(layoutCueVolumeProvider.notifier).set(60);
    await tester.pump();
    expect(find.text('Muted'), findsNothing);
    expect(find.text('60%'), findsOneWidget);
    expect(note, findsNothing);
  });

  testWidgets('draws every second frame parked and every frame riding', (
    tester,
  ) async {
    final c = await pump(
      tester,
      const LayoutHost(layout: DashLayout.warp),
      {},
    );
    double now() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<ArtPainter>()
        .single
        .times
        .now;
    Future<(int, double)> second() async {
      final seen = <double>{}, from = now();
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(microseconds: 16667));
        seen.add(now());
      }
      return (seen.length, now() - from);
    }

    await tester.pump(const Duration(seconds: 4));
    final (still, stillTime) = await second();
    expect(still, inInclusiveRange(28, 32));
    // Fewer pictures, not a slower animation.
    expect(stillTime, closeTo(1, .05));
    c.read(vehicleProvider.notifier).setSpeed(40);
    await tester.pump(const Duration(milliseconds: 40));
    final (riding, _) = await second();
    expect(riding, greaterThanOrEqualTo(59));
    await tester.pumpWidget(const SizedBox());
  });
}
