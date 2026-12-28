import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/prefs_service.dart';
import '../state/screen_state.dart';
import '../state/theme_state.dart';
import 'dash_layout.dart';
import 'layout_kit.dart';

/// The unlock animation, played once each time the passcode opens the
/// dashboard: the padlock opens, a spark drops to the centre, a dotted ring
/// of light draws itself from the top, stretches into a glowing capsule with
/// a sunset inside, and opens like an iris onto the dashboard.
///
/// It only draws: the passcode, its attempts and lockout stay with the lock
/// screen, and the animation starts after the scooter has already unlocked.
/// It sits under the alerts and safety screens, so they still show on top.
const unlockRevealDuration = Duration(milliseconds: 3400);

/// When the iris starts to open, in seconds: layouts begin their start-up
/// then, so it plays where the rider can see it.
const unlockIrisAt = 2.3;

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
              next == ScreenState.riding);
      if (opened && ref.read(unlockAnimationProvider)) state = DateTime.now();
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

/// The accent the animation glows in, matching the chosen layout.
Color unlockAccent(DashLayout layout) => switch (layout) {
  DashLayout.ember => const Color(0xFFFF4A26),
  DashLayout.pulse => const Color(0xFFFFA95C),
  DashLayout.blades => const Color(0xFFFF2A1A),
  DashLayout.ribbon => const Color(0xFFFFC46B),
  DashLayout.warp => const Color(0xFF6FB6FF),
  DashLayout.terrain => const Color(0xFFFF5A36),
  DashLayout.dragon => const Color(0xFFFFC93C),
  DashLayout.mixtape => const Color(0xFFFF5C93),
  DashLayout.roar => const Color(0xFFFF8A24),
  DashLayout.departures => const Color(0xFFFFB63C),
  DashLayout.turbo => const Color(0xFFFF6A3C),
  DashLayout.wave => const Color(0xFFE8603C),
  DashLayout.hole => const Color(0xFFFF7A2A),
  DashLayout.truck => const Color(0xFFFF9A1E),
  DashLayout.pinball => const Color(0xFFFF9A30),
  DashLayout.other => const Color(0xFF8FF5A8),
  DashLayout.duck => const Color(0xFFFFD34A),
  DashLayout.standard => const Color(0xFFFF6A2A),
};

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

  @override
  Widget build(BuildContext context) {
    ref.listen(unlockRevealProvider, (_, started) {
      if (started != null) _c.forward(from: 0);
    });
    if (ref.watch(unlockRevealProvider) == null) return const SizedBox.shrink();
    final accent = unlockAccent(ref.watch(dashLayoutProvider));
    final night = ref.watch(
      uiThemeProvider.select((t) => t.ink.computeLuminance() < .25),
    );
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: UnlockRevealPainter(
            u: _c.value * unlockRevealDuration.inMicroseconds / 1e6,
            accent: accent,
            night: night,
          ),
        ),
      ),
    );
  }
}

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

  static const _ctr = Offset(640, 372), _lock = Offset(960, 150);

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

  void _padlock(
    Canvas c,
    Offset p,
    double s,
    double open,
    Color col,
    Color bg,
  ) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(p.dx - .36 * s, p.dy - .06 * s, .72 * s, .56 * s),
        Radius.circular(.1 * s),
      ),
      Paint()..color = col,
    );
    final lift = open * .2 * s;
    final shackle = Path()
      ..moveTo(p.dx - .22 * s, p.dy - .06 * s - lift)
      ..lineTo(p.dx - .22 * s, p.dy - .3 * s - lift)
      ..arcTo(
        Rect.fromCircle(
          center: Offset(p.dx, p.dy - .3 * s - lift),
          radius: .22 * s,
        ),
        math.pi,
        math.pi,
        false,
      )
      ..lineTo(p.dx + .22 * s, p.dy - (open > 0 ? .2 : .06) * s - lift);
    c.drawPath(
      shackle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .11 * s
        ..strokeCap = StrokeCap.round
        ..color = col,
    );
    c.drawCircle(Offset(p.dx, p.dy + .18 * s), .07 * s, Paint()..color = bg);
  }

  void _draw(Canvas c) {
    final bg = night ? const Color(0xFF050304) : const Color(0xFFF2EEE9);
    final full = Offset.zero & layoutSize;
    if (u >= unlockIrisAt) {
      final k = easeIO(clampD((u - unlockIrisAt) / 1.1, 0, 1));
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
    // The padlock opens, its ring full, then unwinds into the top.
    if (u < .8) {
      final open = easeBack(clampD(u / .3, 0, 1));
      final prog = u < .35 ? 1.0 : 1 - easeIO((u - .35) / .4);
      _ring(c, _lock, 100, 100, prog, 1, len: 12, gap: 8);
      final fade = 1 - clampD((u - .35) / .3, 0, 1);
      c.saveLayer(full, Paint()..color = withA(const Color(0xFF000000), fade));
      _padlock(c, _lock + const Offset(0, 4), 44, open, accent, bg);
      drawText(
        c,
        'Unlocked',
        _lock.dx,
        240,
        size: 24,
        color: accent,
        align: TextAlign.center,
        spacing: .5,
      );
      c.restore();
    }
    // A spark drops from the padlock to the top of the ring.
    if (u >= .6 && u < 1.12) {
      final q = easeIO(clampD((u - .6) / .45, 0, 1));
      const p0 = Offset(960, 100),
          p1 = Offset(820, 30),
          p2 = Offset(640, 372 - 150.0);
      Offset at(double t) =>
          Offset.lerp(Offset.lerp(p0, p1, t)!, Offset.lerp(p1, p2, t)!, t)!;
      final fade = u > 1.05 ? (1.12 - u) / .07 : 1.0;
      for (var j = 7; j >= 0; j--) {
        final pos = at(math.max(0, q - j * .035));
        if (j == 0) {
          c.drawCircle(
            pos,
            10,
            Paint()
              ..color = withA(accent, .6 * fade)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
          );
        }
        c.drawCircle(
          pos,
          j == 0 ? 5 : 3.4 - j * .3,
          Paint()..color = withA(accent, (1 - j / 8) * fade),
        );
      }
    }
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
