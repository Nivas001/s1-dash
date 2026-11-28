import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/prefs_service.dart';

/// The riding screen's layout. [standard] is OpenDash's dial; the others are
/// S1 Dash's full animated layouts. Every layout keeps the status bar, the
/// tell-tales, alerts, the trunk key and the control panel on top: a layout
/// only replaces the gauges in the middle.
enum DashLayout {
  standard('Standard', 'The dial, power bar and mode ladder'),
  ember('Ember', 'A capsule of light over a sunset road'),
  pulse('Pulse', 'Rings of glowing dots that ripple with your speed'),
  blades('RS Blades', 'Glass blades leaning in toward a central dial'),
  ribbon('Ribbon', 'A ribbon of light that fills as you speed up'),
  warp('Warp', 'Stars that stretch into streaks as you ride'),
  terrain('Terrain', 'Ridgelines that roll and rise with your ride');

  const DashLayout(this.label, this.description);

  final String label;
  final String description;

  /// Whether this layout draws the whole riding screen itself.
  bool get full => this != standard;

  static DashLayout parse(String raw) => DashLayout.values.firstWhere(
    (l) => l.name == raw,
    orElse: () => DashLayout.standard,
  );
}

final dashLayoutProvider = NotifierProvider<DashLayoutNotifier, DashLayout>(
  DashLayoutNotifier.new,
);

class DashLayoutNotifier extends Notifier<DashLayout> {
  @override
  DashLayout build() => DashLayout.parse(
    PrefsService.getString(PrefsKeys.dashLayout, DashLayout.standard.name),
  );

  void select(DashLayout layout) {
    if (layout == state) return;
    state = layout;
    PrefsService.setString(PrefsKeys.dashLayout, layout.name);
  }
}
