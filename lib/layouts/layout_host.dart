import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/vehicle_data.dart';
import '../providers/mock_provider.dart';
import '../state/alert_state.dart';
import '../state/theme_state.dart';
import 'dash_layout.dart';
import 'blades_painter.dart';
import 'duck_painter.dart';
import 'hole_painter.dart';
import 'other_painter.dart';
import 'pinball_painter.dart';
import 'truck_painter.dart';
import 'cruise_badge.dart';
import 'departures_painter.dart';
import 'dragon_painter.dart';
import 'ember_painter.dart';
import 'layout_sounds.dart';
import 'mixtape_painter.dart';
import 'pulse_painter.dart';
import 'ribbon_painter.dart';
import 'roar_painter.dart';
import 'terrain_painter.dart';
import 'turbo_painter.dart';
import 'warp_painter.dart';
import 'wave_painter.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'unlock_reveal.dart';

/// Just over one 60 Hz frame, so a calm layout draws every second one.
const calmGap = Duration(milliseconds: 20);

/// Whether half the frames will do: the scooter stands still and nothing is
/// starting up, changing mode or signalling. A parked scene only drifts, and
/// drawing it at full pace is wasted battery.
bool drawsCalmly(
  RideFrame f,
  double now, {
  required double modeAt,
  required double bootAt,
}) =>
    f.speed == 0 &&
    !f.turnLeft &&
    !f.turnRight &&
    now - modeAt > 2 &&
    now - bootAt > 3;

/// Draws a full layout behind the dashboard's controls. It owns the clock
/// the layout animates on, and notices mode changes and start-ups so every
/// layout can animate them the same way.
class LayoutHost extends ConsumerStatefulWidget {
  const LayoutHost({super.key, required this.layout});

  final DashLayout layout;

  @override
  ConsumerState<LayoutHost> createState() => _LayoutHostState();
}

class _LayoutHostState extends ConsumerState<LayoutHost>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _clock = ValueNotifier<double>(0);
  late final LayoutArt _art = artFor(widget.layout);
  RideMode? _mode;
  RideMode _prevMode = RideMode.normal;
  double _modeAt = -99;
  // The layout starts up when it opens (after unlock, or on picking it).
  double _bootAt = 0;
  bool? _parked;
  bool _cruise = false;
  double _cruiseAt = -99;
  late final RideLoop _loop = RideLoop(widget.layout);
  late final AppLifecycleListener _life;
  bool _front = true;
  RideFrame _frame = const RideFrame();
  Timer? _nap;

  @override
  void initState() {
    super.initState();
    // Opened by the unlock animation: start up as its iris opens.
    final e = ref.read(unlockRevealProvider.notifier).elapsed();
    if (e != null) _bootAt = ref.read(unlockOpensAtProvider) - e;
    _ticker = createTicker(_tick)..start();
    // Android Auto or another app on top: the dash falls silent.
    final now = WidgetsBinding.instance.lifecycleState;
    _front = now == null || now == AppLifecycleState.resumed;
    _life = AppLifecycleListener(
      onStateChange: (s) {
        _front = s == AppLifecycleState.resumed;
        _sound();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _sound());
  }

  void _tick(Duration elapsed) {
    final now = _clock.value = elapsed.inMicroseconds / 1e6;
    if (!drawsCalmly(_frame, now, modeAt: _modeAt, bootAt: _bootAt)) return;
    // Sit the next frame out. The ticker's clock runs on while it is muted,
    // so the animation keeps its pace.
    _ticker.muted = true;
    _nap?.cancel();
    _nap = Timer(calmGap, () {
      if (mounted) _ticker.muted = !TickerMode.valuesOf(context).enabled;
    });
  }

  @override
  void dispose() {
    _nap?.cancel();
    _loop.stop();
    _life.dispose();
    _ticker.dispose();
    _clock.dispose();
    _art.dispose();
    super.dispose();
  }

  /// Brings the riding loop in line with the speed and the rider's settings.
  void _sound() {
    if (!mounted) return;
    final s = rideLoopStateOf(ref.read(vehicleProvider));
    final critical = ref
        .read(activeAlertsProvider)
        .any((a) => a.priority == AlertPriority.critical);
    _loop.update(
      speed: s.speed,
      quiet:
          s.quiet ||
          critical ||
          !_front ||
          !ref.read(layoutCuesOnProvider) ||
          !ref.read(layoutRideSoundProvider),
      volume: ref.read(layoutCueVolumeProvider),
    );
  }

  void _track(RideFrame f) {
    final now = _clock.value;
    if (_mode == null) {
      _mode = f.mode;
      _prevMode = f.mode;
    } else if (f.mode != _mode) {
      _prevMode = _mode!;
      _mode = f.mode;
      _modeAt = now;
    }
    if (_parked == true && !f.parked) _bootAt = now;
    _parked = f.parked;
    if (f.cruise && !_cruise) _cruiseAt = now;
    _cruise = f.cruise;
  }

  @override
  Widget build(BuildContext context) {
    final frame = ref.watch(vehicleProvider.select(rideFrameOf));
    final night = ref.watch(
      uiThemeProvider.select((t) => t.ink.computeLuminance() < .25),
    );
    ref.listen(unlockRevealProvider, (_, started) {
      if (started != null) {
        _bootAt = _clock.value + ref.read(unlockOpensAtProvider);
      }
    });
    // Its own sounds, for the layouts that have them.
    ref.listen(vehicleProvider.select(cueStateOf), (prev, next) {
      if (prev == null) return;
      final cue = cueFor(prev, next);
      if (cue != null) ref.read(layoutCuesProvider).play(widget.layout, cue);
    });
    ref.listen(vehicleProvider.select(rideLoopStateOf), (_, _) => _sound());
    ref.listen(activeAlertsProvider, (_, _) => _sound());
    ref.listen(layoutCuesOnProvider, (_, _) => _sound());
    ref.listen(layoutRideSoundProvider, (_, _) => _sound());
    ref.listen(layoutCueVolumeProvider, (_, _) => _sound());
    _frame = frame;
    _track(frame);
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _clock,
        builder: (context, now, _) {
          final times = LayoutTimes(
            now: now,
            mode: frame.mode,
            prevMode: _prevMode,
            modeAt: _modeAt,
            bootAt: _bootAt,
          );
          return CustomPaint(
            size: layoutSize,
            painter: ArtPainter(
              art: _art,
              frame: frame,
              times: times,
              night: night,
            ),
            foregroundPainter: frame.cruise
                ? CruisePainter(widget.layout, frame, now, now - _cruiseAt)
                : null,
          );
        },
      ),
    );
  }
}

/// A fresh drawing for [layout], with its own state.
LayoutArt artFor(DashLayout layout) => switch (layout) {
  DashLayout.standard || DashLayout.ember => EmberArt(),
  DashLayout.pulse => PulseArt(),
  DashLayout.blades => BladesArt(),
  DashLayout.ribbon => RibbonArt(),
  DashLayout.warp => WarpArt(),
  DashLayout.terrain => TerrainArt(),
  DashLayout.dragon => DragonArt(),
  DashLayout.mixtape => MixtapeArt(),
  DashLayout.roar => RoarArt(),
  DashLayout.departures => DeparturesArt(),
  DashLayout.turbo => TurboArt(),
  DashLayout.wave => WaveArt(),
  DashLayout.hole => HoleArt(),
  DashLayout.truck => TruckArt(),
  DashLayout.pinball => PinballArt(),
  DashLayout.other => OtherArt(),
  DashLayout.duck => DuckArt(),
};
