import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../state/theme_state.dart';
import 'dash_layout.dart';
import 'blades_painter.dart';
import 'dragon_painter.dart';
import 'ember_painter.dart';
import 'layout_sounds.dart';
import 'mixtape_painter.dart';
import 'pulse_painter.dart';
import 'ribbon_painter.dart';
import 'terrain_painter.dart';
import 'warp_painter.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'unlock_reveal.dart';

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

  @override
  void initState() {
    super.initState();
    // Opened by the unlock animation: start up as its iris opens.
    final e = ref.read(unlockRevealProvider.notifier).elapsed();
    if (e != null) _bootAt = unlockIrisAt - e;
    _ticker = createTicker(
      (elapsed) => _clock.value = elapsed.inMicroseconds / 1e6,
    )..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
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
  }

  @override
  Widget build(BuildContext context) {
    final frame = ref.watch(vehicleProvider.select(rideFrameOf));
    final night = ref.watch(
      uiThemeProvider.select((t) => t.ink.computeLuminance() < .25),
    );
    ref.listen(unlockRevealProvider, (_, started) {
      if (started != null) _bootAt = _clock.value + unlockIrisAt;
    });
    // Its own sounds, for the layouts that have them.
    ref.listen(vehicleProvider.select(cueStateOf), (prev, next) {
      if (prev == null) return;
      final cue = cueFor(prev, next);
      if (cue != null) ref.read(layoutCuesProvider).play(widget.layout, cue);
    });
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
};
