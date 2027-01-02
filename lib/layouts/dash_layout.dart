import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';
import '../state/sound_settings.dart';

/// The riding screen's layout. [standard] is OpenDash's dial; the others are
/// S1 Dash's full animated layouts. Every layout keeps the status bar, the
/// tell-tales, alerts, the trunk key and the control panel on top: a layout
/// only replaces the gauges in the middle.
enum DashLayout {
  standard('Standard', 'The dial, power bar and mode ladder', null),
  ember(
    'Ember',
    'A capsule of light over a sunset road',
    SoundPreset.vintage,
    cues: true,
  ),
  pulse(
    'Pulse',
    'Rings of glowing dots that ripple with your speed',
    SoundPreset.eclipse,
    cues: true,
  ),
  blades(
    'RS Blades',
    'Glass blades leaning in toward a central dial',
    SoundPreset.bolt,
    cues: true,
  ),
  ribbon(
    'Ribbon',
    'A ribbon of light that fills as you speed up',
    SoundPreset.eclipse,
    cues: true,
  ),
  warp(
    'Warp',
    'Stars that stretch into streaks as you ride',
    SoundPreset.bolt,
    cues: true,
  ),
  terrain(
    'Terrain',
    'Ridgelines that roll and rise with your ride',
    SoundPreset.vintage,
    cues: true,
  ),
  dragon(
    'Dragon Gate',
    'A koi that grows with your speed and becomes a dragon in Hyper',
    SoundPreset.eclipse,
    cues: true,
  ),
  mixtape(
    'Mixtape',
    'A cassette whose reels and beat follow your speed',
    SoundPreset.vintage,
    cues: true,
  ),
  roar(
    'Roar',
    'A tiger holds your speed in its jaws and gets fiercer as you ride',
    SoundPreset.bolt,
    cues: true,
  ),
  departures(
    'Departures',
    'A railway flap board on a wall that paints the view going by',
    SoundPreset.vintage,
    cues: true,
  ),
  turbo(
    'Turbo',
    'A 16-bit racing game with a new stage for every mode',
    SoundPreset.bolt,
    cues: true,
  ),
  wave(
    'Big Wave',
    'A woodblock sea whose waves rise around the sun with your speed',
    SoundPreset.eclipse,
    cues: true,
  ),
  hole(
    'Black Hole',
    'Your speed in the dark heart of a black hole, hot gas racing round it',
    SoundPreset.eclipse,
    cues: true,
  ),
  truck(
    'Horn OK',
    'Indian truck art: petals spin and a little truck rolls past with your speed',
    SoundPreset.bolt,
    cues: true,
  ),
  pinball(
    'Multiball',
    'A pinball table whose balls race faster, and multiply, as you ride',
    SoundPreset.bolt,
    cues: true,
  ),
  other(
    'Other Side',
    'A lantern forest where the air tears open onto a storm world as you ride',
    SoundPreset.eclipse,
    cues: true,
  ),
  duck(
    'Duck Dash',
    'A jump-and-run game in felt: Pim the duck runs as fast as you ride',
    SoundPreset.vintage,
    cues: true,
  );

  const DashLayout(
    this.label,
    this.description,
    this.sound, {
    this.cues = false,
  });

  final String label;
  final String description;

  /// The scooter's own engine sound that suits this layout. The scooter
  /// plays its motor sound through its own speaker, following the motor; a
  /// layout only picks which of its presets to use (see [layoutSoundProvider]).
  final SoundPreset? sound;

  /// Has short sounds of its own for starting up and for each drive mode
  /// (`layout_sounds.dart`).
  final bool cues;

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

  /// Picks [layout]; with [layoutSoundProvider] on, also switches the
  /// scooter's engine sound to the layout's preset.
  void select(DashLayout layout) {
    if (layout == state) return;
    logSettingsChange('dashLayout', state.name, layout.name);
    state = layout;
    PrefsService.setString(PrefsKeys.dashLayout, layout.name);
    final sound = layout.sound;
    if (sound != null &&
        ref.read(layoutSoundProvider) &&
        ref.read(soundSettingsProvider).preset != sound) {
      ref.read(soundSettingsProvider.notifier).setPreset(sound);
    }
  }
}

/// Whether picking a layout also picks its engine sound. On by default.
final layoutSoundProvider = NotifierProvider<LayoutSoundSetting, bool>(
  LayoutSoundSetting.new,
);

class LayoutSoundSetting extends Notifier<bool> {
  @override
  bool build() => PrefsService.getBool(PrefsKeys.layoutSound, true);

  void set(bool on) {
    state = on;
    PrefsService.setBool(PrefsKeys.layoutSound, on);
  }
}
