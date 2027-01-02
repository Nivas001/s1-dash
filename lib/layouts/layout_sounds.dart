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
/// They are short and play once. The sound that follows the speed is the
/// layout's riding loop ([RideLoop]).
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

/// The layout's quiet loop for riding: `assets/sounds/<layout>_ride.wav`.
String? rideAsset(DashLayout layout) =>
    layout.cues ? 'assets/sounds/${layout.name}_ride.wav' : null;

/// How the loop plays at a speed: [rate] is its pace and pitch together, so
/// a faster scooter has a faster, higher loop.
typedef RideTone = ({double rate, double level});

/// Silence at a standstill, then from two thirds pace at walking speed to
/// nearly double at the scooter's top speed. Quiet under the short sounds.
RideTone rideToneFor(num speed) {
  if (speed < 1) return (rate: .65, level: 0);
  final s = (speed / 110).clamp(0.0, 1.0);
  return (rate: .65 + 1.2 * s, level: .28 + .42 * s);
}

/// What the loop depends on besides the rider's settings.
typedef RideLoopState = ({int speed, bool quiet});

/// Quiet for a call, for the rider's own music, and once the scooter has
/// stopped sending: a loop at an old speed would be a lie.
RideLoopState rideLoopStateOf(VehicleData v) => (
  speed: v.speed,
  quiet:
      v.callActive ||
      v.callIncoming ||
      v.mediaPlaying ||
      v.hhmisStale ||
      v.vehicleState == VehicleState.parked,
);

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

final layoutRideSoundProvider = NotifierProvider<LayoutRideSound, bool>(
  LayoutRideSound.new,
);

/// Whether a layout's riding loop plays. On by default; the layout sounds
/// switch turns off both.
class LayoutRideSound extends Notifier<bool> {
  @override
  bool build() => PrefsService.getBool(PrefsKeys.layoutRideSound, true);

  void set(bool on) {
    state = on;
    PrefsService.setBool(PrefsKeys.layoutRideSound, on);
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

/// Keeps one layout's riding loop in step with the speed. The layout's host
/// owns it: [update] on every change, [stop] when the layout goes away.
class RideLoop {
  RideLoop(this.layout);
  final DashLayout layout;

  bool _playing = false;
  RideTone? _sent;
  int _volume = 0;

  Future<void> update({
    required int speed,
    required bool quiet,
    required int volume,
  }) async {
    final asset = rideAsset(layout), tone = rideToneFor(speed);
    if (asset == null || quiet || volume == 0 || tone.level == 0) {
      return stop();
    }
    if (_playing && tone == _sent && volume == _volume) return;
    _playing = true;
    _sent = tone;
    _volume = volume;
    await _call('ride', {
      'asset': asset,
      'volume': volume / 100 * tone.level,
      'rate': tone.rate,
    });
  }

  Future<void> stop() async {
    if (!_playing) return;
    _playing = false;
    _sent = null;
    await _call('rideStop');
  }

  static Future<void> _call(String method, [Map<String, Object>? args]) async {
    try {
      await LayoutCues.channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // Only the head unit has the player.
    } on PlatformException catch (e) {
      logEvent('layout', 'ride_sound_failed', {
        'method': method,
        'error': e.code,
      });
    }
  }
}
