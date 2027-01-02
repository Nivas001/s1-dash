import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/prefs_service.dart';
import '../services/analytics_logger.dart';
import '../state/screen_state.dart';
import '../state/theme_state.dart';
import 'dash_layout.dart';
import 'layout_kit.dart';
import 'lock/lock_backdrop.dart';
import 'lock/lock_scene.dart';
import 'lock/lock_scenes.dart';

/// The unlock animation, played once each time the passcode opens the
/// dashboard. Every layout has its own: its lock screen comes apart in its
/// own way and the dashboard is behind it (`lock/lock_scenes.dart`).
///
/// It only draws: the passcode, its attempts and lockout stay with the lock
/// screen, and the animation starts after the scooter has already unlocked.
/// It sits under the alerts and safety screens, so they still show on top.
const unlockRevealDuration = Duration(milliseconds: 3000);

/// When the capsule's iris starts to open, on the capsule's own clock.
const _irisAt = 2.3;

final unlockAnimationProvider = NotifierProvider<UnlockAnimationSetting, bool>(
  UnlockAnimationSetting.new,
);

class UnlockAnimationSetting extends Notifier<bool> {
  @override
  bool build() => PrefsService.getBool(PrefsKeys.unlockAnimation, true);

  void set(bool on) {
    state = on;
    PrefsService.setBool(PrefsKeys.unlockAnimation, on);
  }
}

/// When the current unlock animation started, or null when none is playing.
final unlockRevealProvider = NotifierProvider<UnlockReveal, DateTime?>(
  UnlockReveal.new,
);

class UnlockReveal extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    ref.listen(screenStateProvider, (prev, next) {
      final opened =
          prev == ScreenState.locked &&
          (next == ScreenState.parked ||
              next == ScreenState.ready ||
              next == ScreenState.riding ||
              // Unlocked on the charger: the charging screen is behind it.
              next == ScreenState.charging);
      if (opened && ref.read(unlockAnimationProvider)) {
        // The lock screen is still up: this runs before the next frame.
        final scene = ref.read(lockSceneProvider(ref.read(dashLayoutProvider)));
        scene.shot?.dispose();
        scene.shot = LockShot.take();
        state = DateTime.now();
      } else if (next == ScreenState.locked) {
        // Locked again half way: the lock screen must not stay covered.
        state = null;
      }
    });
    return null;
  }

  void finish() => state = null;

  /// Seconds into the playing animation, or null.
  double? elapsed() {
    final s = state;
    if (s == null) return null;
    final e = DateTime.now().difference(s).inMicroseconds / 1e6;
    return e < unlockRevealDuration.inMicroseconds / 1e6 ? e : null;
  }
}

/// When [scene]'s dashboard starts to show, in seconds: layouts begin their
/// start-up then, so it plays where the rider can see it.
final unlockOpensAtProvider = Provider.autoDispose<double>(
  (ref) => ref.watch(lockSceneProvider(ref.watch(dashLayoutProvider))).opensAt,
);

class UnlockRevealOverlay extends ConsumerStatefulWidget {
  const UnlockRevealOverlay({super.key});

  @override
  ConsumerState<UnlockRevealOverlay> createState() =>
      _UnlockRevealOverlayState();
}

class _UnlockRevealOverlayState extends ConsumerState<UnlockRevealOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: unlockRevealDuration,
  );

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        ref.read(unlockRevealProvider.notifier).finish();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _last = 0;

  @override
  Widget build(BuildContext context) {
    ref.listen(unlockRevealProvider, (_, started) {
      if (started == null) return _c.stop();
      _last = 0;
      _c.forward(from: 0);
    });
    if (ref.watch(unlockRevealProvider) == null) return const SizedBox.shrink();
    final scene = ref.watch(lockSceneProvider(ref.watch(dashLayoutProvider)));
    final night = ref.watch(
      uiThemeProvider.select((t) => t.ink.computeLuminance() < .25),
    );
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _OpenPainter(this, scene, night),
      ),
    );
  }

  /// Seconds in, moving the scene's own clock along.
  double _step(LockScene scene) {
    final u = _c.value * unlockRevealDuration.inMicroseconds / 1e6;
    scene.advance(math.max(0, u - _last));
    _last = u;
    return u;
  }
}

class _OpenPainter extends CustomPainter {
  _OpenPainter(this.state, this.scene, this.night) : super(repaint: state._c);
  final _UnlockRevealOverlayState state;
  final LockScene scene;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final u = state._step(scene);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(
      size.width / layoutSize.width,
      size.height / layoutSize.height,
    );
    try {
      scene.open(canvas, night, u);
    } on Object catch (e) {
      // A drawing must never stand between the rider and the dashboard.
      logEvent('layout', 'unlock_failed', {'scene': '${scene.runtimeType}', 'error': '$e'});
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OpenPainter old) =>
      old.scene != scene || old.night != night;
}

/// The capsule of light Ember opens with: a dotted ring draws itself from
/// the top, stretches into a glowing capsule with a sunset inside, and opens
/// like an iris.
class UnlockRevealPainter extends CustomPainter {
  UnlockRevealPainter({
    required this.u,
    required this.accent,
    required this.night,
  });

  /// Seconds into the animation.
  final double u;
  final Color accent;
  final bool night;

  static const _ctr = Offset(640, 372);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / layoutSize.width,
      size.height / layoutSize.height,
    );
    _draw(canvas);
    canvas.restore();
  }

  void _ring(
    Canvas c,
    Offset ctr,
    double w,
    double h,
    double prog,
    double alpha, {
    double len = 18,
    double gap = 9,
    double glow = 22,
  }) {
    if (prog <= 0 || alpha <= 0) return;
    final total = stadiumLength(w, h),
        count = math.max(8, (total / gap).round()),
        lim = prog * total / 2 + .01;
    final lines = <(Offset, Offset)>[];
    for (var i = 0; i < count; i++) {
      final s = i * total / count;
      if (math.min(s, total - s) > lim) continue;
      final (p, n) = stadiumPoint(ctr, w, h, s);
      lines.add((p - n * len * .5, p + n * len * .5));
    }
    strokeLines(c, lines, withA(accent, alpha), 2.4, glow: glow);
  }

  void _sunset(Canvas c, double w, double h, double k) {
    if (k <= 0) return;
    final top = _ctr.dy - h / 2, bot = _ctr.dy + h / 2;
    c.save();
    c.clipPath(stadiumPath(_ctr, w, h));
    final hot = night ? const Color(0xFFFFD2B0) : accent;
    c.drawRect(
      Rect.fromLTRB(_ctr.dx - w / 2, top, _ctr.dx + w / 2, bot),
      Paint()
        ..shader = linearV(
          top,
          bot,
          [
            withA(accent, 0),
            withA(accent, .12 * k),
            withA(accent, .55 * k),
            withA(hot, .85 * k),
            withA(accent, .25 * k),
            withA(accent, 0),
          ],
          [0, .5, .6, .64, .7, 1],
        ),
    );
    final hz = Offset(_ctr.dx, _ctr.dy + h * .14);
    c.drawRect(
      Rect.fromLTRB(_ctr.dx - w / 2, top, _ctr.dx + w / 2, bot),
      Paint()
        ..shader = ui.Gradient.radial(hz, w * .45, [
          withA(night ? const Color(0xFFFFF1E0) : accent, .5 * k),
          withA(accent, 0),
        ]),
    );
    c.restore();
  }

  void _draw(Canvas c) {
    final bg = night ? const Color(0xFF050304) : const Color(0xFFF2EEE9);
    final full = Offset.zero & layoutSize;
    if (u >= _irisAt) {
      final k = easeIO(clampD((u - _irisAt) / 1.1, 0, 1));
      final w = lerpD(980, 2300, k), h = lerpD(330, 1500, k);
      final cover = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(full)
        ..addPath(stadiumPath(_ctr, w, h), Offset.zero);
      c.drawPath(cover, Paint()..color = bg);
      _sunset(c, w, h, 1 - clampD(k * 1.7, 0, 1));
      _ring(c, _ctr, w, h, 1, 1 - k, len: 18, gap: 10);
      return;
    }
    c.drawRect(full, Paint()..color = bg);
    final breath = .78 + .22 * math.sin(u * 1.3);
    c.drawRect(
      full,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(640, 888), 820, [
          withA(accent, (night ? .3 : .14) * breath),
          withA(accent, 0),
        ]),
    );
    // The ring draws itself from the top, then stretches into the capsule.
    if (u >= 1.0) {
      final p = easeOut(clampD((u - 1) / .75, 0, 1)),
          m = easeIO(clampD((u - 1.75) / .55, 0, 1));
      final w = lerpD(300, 980, m), h = lerpD(300, 330, m);
      _sunset(c, w, h, m);
      c.drawRect(
        full,
        Paint()
          ..shader = ui.Gradient.radial(_ctr, w * .6, [
            withA(accent, .05 + .05 * m),
            withA(accent, 0),
          ]),
      );
      _ring(c, _ctr, w, h, p, 1);
    }
  }

  @override
  bool shouldRepaint(UnlockRevealPainter old) =>
      old.u != u || old.accent != accent || old.night != night;
}
