import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/vehicle_data.dart';
import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';
import '../state/alert_state.dart';
import 'dash_layout.dart';
import 'ride_frame.dart';

/// The moments a layout has a sound for. The files are
/// `assets/sounds/<layout>_<cue>.wav`, made by `tool/sounds/make_cues.py`.
///
/// They are short and play once. Nothing follows the throttle here: the
/// scooter already plays its motor sound through its own speaker, and a
/// layout picks which of those suits it (see [DashLayout.sound]).
enum LayoutCue {
  start,
  eco,
  normal,
  sport,
  hyper,
  reverse;

  static LayoutCue of(RideMode mode) => switch (mode) {
    RideMode.eco => eco,
    RideMode.normal => normal,
    RideMode.sport => sport,
    RideMode.hyper => hyper,
    RideMode.reverse => reverse,
  };
}

String? cueAsset(DashLayout layout, LayoutCue cue) =>
    layout.cues ? 'assets/sounds/${layout.name}_${cue.name}.wav' : null;

/// What the cues follow: whether the scooter is parked, and its mode.
typedef CueState = ({bool parked, RideMode mode});

CueState cueStateOf(VehicleData v) {
  final f = rideFrameOf(v);
  return (parked: f.parked, mode: f.mode);
}

/// The sound a change calls for. Leaving park plays the start-up sound alone,
/// even when the mode changes with it; a mode change while parked is silent.
LayoutCue? cueFor(CueState prev, CueState next) {
  if (prev.parked && !next.parked) return LayoutCue.start;
  if (!next.parked && prev.mode != next.mode) return LayoutCue.of(next.mode);
  return null;
}

final layoutCuesOnProvider = NotifierProvider<LayoutCuesOn, bool>(
  LayoutCuesOn.new,
);

/// Whether layouts play their own sounds. On by default.
class LayoutCuesOn extends Notifier<bool> {
  @override
  bool build() => PrefsService.getBool(PrefsKeys.layoutCues, true);

  void set(bool on) {
    state = on;
    PrefsService.setBool(PrefsKeys.layoutCues, on);
  }
}

final layoutCueVolumeProvider = NotifierProvider<LayoutCueVolume, int>(
  LayoutCueVolume.new,
);

/// 0-100, on top of the head unit's own media volume.
class LayoutCueVolume extends Notifier<int> {
  @override
  int build() =>
      PrefsService.getInt(PrefsKeys.layoutCueVolume, 60).clamp(0, 100);

  void set(int level) {
    state = level.clamp(0, 100);
    PrefsService.setInt(PrefsKeys.layoutCueVolume, state);
  }
}

final layoutCuesProvider = Provider<LayoutCues>(LayoutCues.new);

class LayoutCues {
  LayoutCues(this._ref);
  final Ref _ref;

  static const channel = MethodChannel(
    'in.abhijithvijayan.opendash.layout_sounds',
  );

  /// Plays [layout]'s sound for [cue], unless it has none, the rider turned
  /// them off, or something more important may need hearing: a phone call or
  /// a critical alert.
  Future<void> play(DashLayout layout, LayoutCue cue) async {
    final asset = cueAsset(layout, cue);
    final volume = _ref.read(layoutCueVolumeProvider);
    if (asset == null || volume == 0 || !_ref.read(layoutCuesOnProvider)) {
      return;
    }
    final v = _ref.read(vehicleProvider);
    if (v.callActive || v.callIncoming) return;
    if (_ref
        .read(activeAlertsProvider)
        .any((a) => a.priority == AlertPriority.critical)) {
      return;
    }
    try {
      await channel.invokeMethod<void>('play', {
        'asset': asset,
        'volume': volume / 100,
      });
    } on MissingPluginException {
      // Only the head unit has the player: silent on a desk and in tests.
    } on PlatformException catch (e) {
      logEvent('layout', 'cue_failed', {'asset': asset, 'error': e.code});
    }
  }
}
