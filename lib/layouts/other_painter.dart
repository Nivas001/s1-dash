import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'theme_base.dart';
import 'turn_signals.dart';

/// Other Side: a forest at dusk, hung with paper lanterns, where the air has
/// split open inside a ring of living roots. Behind it a small town sleeps
/// under a storm, and a whale swims the clouds. The faster you ride, the wider
/// the tear opens and the closer the whale comes. (An homage to the mood of
/// 80s small-town sci-fi, with nothing of any one show in it.)
const _keys = 'w1 w2 f1 f2 trim in1 in2 in3 glow num vine lt card ci';

final _day = {
  RideMode.eco: hexPal(
    _keys,
    'cfdc9e a3bd72 fbf3d2 6f9448 6b4526 04170f 0c4a30 8ff5a8 38f594 f6ffe4 22401f 22301a fbf4dc 2c3c18',
  ),
  RideMode.normal: hexPal(
    _keys,
    'f2c465 dc9434 fff2d2 b8501f 6a2e14 1a0508 7a1612 ff9440 ff3a28 fff4dc 3e1610 34150c fff4da 4c1c0e',
  ),
  RideMode.sport: hexPal(
    _keys,
    'e8603e b42a1e ffd6a4 7a1414 4a120e 160204 960c10 ff6a34 ff2430 fff2e0 340a0c 34080a ffeeda 560e0c',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '8a3aa4 4c1870 f6b0e4 2e0a4e 2c0a34 0a0210 640a48 ff4a7c ff2a5e fff0f6 28062e 1c0628 f8e2f4 3a0a4c',
  ),
  RideMode.reverse: hexPal(
    _keys,
    'dcd2be b4a68c fffaee 867658 54483a 14120f 4a443a e8dcc0 ffe9b8 fffaf0 2e2820 282219 fffaf0 3a3226',
  ),
};
final _night = {
  RideMode.eco: hexPal(
    _keys,
    '37482a 1c2a16 7f9458 2a3f1e 2a1c10 020d08 08341f 5fd488 34f090 f0ffe0 14260f 0c140a e2dcba 243214',
  ),
  RideMode.normal: hexPal(
    _keys,
    '62391a 34180b b27a3c 7c3014 2e140a 100204 5a0c0c f0742c ff3a28 fff0d4 260c08 160804 ecd8b0 401808',
  ),
  RideMode.sport: hexPal(
    _keys,
    '681a16 34090c c0603c 4c0a0c 240808 0c0103 6a060c e84424 ff2430 ffeadc 1e0406 140304 eccdb4 480a0a',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '38144e 180828 8c4a92 1a0630 160618 060109 440632 e02c62 ff2a5e ffe8f2 14031a 0c0312 dcc0dc 2c083a',
  ),
  RideMode.reverse: hexPal(
    _keys,
    '4a443a 28241e 8c8270 3a342a 221d17 0a0908 332f28 c4b898 ffe2a8 fff6e4 1a1713 12100d e0d8c6 30291f',
  ),
};

const _cx = 640.0, _cy = 346.0;
const _paperCols = [
  Color(0xFFFF7A4A),
  Color(0xFFFFC23A),
  Color(0xFF9FE07A),
  Color(0xFFFF8AC0),
  Color(0xFFFFF0C0),
];

/// The look the host's own keys take over this layout.
({Color card, Color ink, Color lit, Color litInk}) otherInk(
  RideMode mode,
  bool night,
) {
  final p = (night ? _night : _day)[mode]!;
  final lit = p.col('glow');
  Color light(Color c) => c.computeLuminance() > .55
      ? c
      : Color.lerp(c, const Color(0xFFFFFFFF), .86)!;
  Color dark(Color c) => c.computeLuminance() < .18
      ? c
      : Color.lerp(c, const Color(0xFF000000), .82)!;
  return (
    card: light(p.col('card')),
    ink: dark(p.col('ci')),
    lit: lit,
    litInk: lit.computeLuminance() > .18
        ? const Color(0xFF1A0A08)
        : const Color(0xFFFFFFFF),
  );
}

class _Lamp {
  _Lamp(this.x, this.y, this.s, this.k, this.col, this.shape);
  final double x, y, s, k;
  final Color col;
  final int shape;
}

final _lamps = List.generate(10, (i) {
  return _Lamp(
    236 + i * 89.8,
    92 + math.sin(((i % 5) + .5) / 5 * math.pi) * 16,
    .82 + (i * 7 % 5) * .07,
    i * 1.7,
    _paperCols[(i * 3) % 5],
    i % 3,
  );
});

/// A root that winds round the tear.
class _Root {
  _Root(this.a, this.l, this.o, this.w, this.freq, this.k, this.dir, this.lift);
  final double a, l, o, w, freq, k, lift;
  final int dir;
}

final _roots = () {
  final r = math.Random(18);
  return List.generate(
    19,
    (i) => _Root(
      i / 19 * 6.283 + r.nextDouble() * .3,
      1.5 + r.nextDouble() * 1.5,
      -7 + r.nextDouble() * 27,
      15 + r.nextDouble() * 17,
      2 + r.nextDouble() * 3,
      r.nextDouble() * 6.283,
      i.isOdd ? 1 : -1,
      4 + r.nextDouble() * 24,
    ),
  )..sort((a, b) => b.o.compareTo(a.o));
}();

class OtherArt extends LayoutArt {
  final _go = Motion();
  final _text = TextKeep(headingFont);
  final _forest = <(RideMode, bool), ui.Image>{};
  final _storm = <(RideMode, bool), ui.Image>{};

  @override
  void dispose() {
    _text.dispose();
    for (final i in [..._forest.values, ..._storm.values]) {
      i.dispose();
    }
  }

  Pal _palOf(RideMode m, bool night) => (night ? _night : _day)[m]!;

  /// The forest: sky, light shafts, trunks, canopy, floor with mushrooms.
  ui.Image _forestImg(
    RideMode mode,
    bool night,
  ) => _forest[(mode, night)] ??= () {
    final p = _palOf(mode, night), rec = ui.PictureRecorder();
    final c = Canvas(rec), r = math.Random(7);
    c.drawRect(
      const Rect.fromLTWH(0, 0, 1280, 768),
      Paint()
        ..shader = linearV(
          0,
          680,
          [
            shade(p.col('w1'), 1.12),
            p.col('w1'),
            Color.lerp(p.col('w2'), p.col('f1'), .25)!,
          ],
          [0, .55, 1],
        ),
    );
    // Light shafts between trees.
    for (var i = 0; i < 7; i++) {
      final x = 60 + i * 200 + r.nextDouble() * 80,
          w = 40 + r.nextDouble() * 70;
      c.drawPath(
        polyPath([
          Offset(x, 60),
          Offset(x + w, 60),
          Offset(x + w - 120, 640),
          Offset(x - 190, 640),
        ]),
        Paint()
          ..shader = linearV(60, 640, [
            withA(p.col('f1'), .3),
            withA(p.col('f1'), 0),
          ]),
      );
    }
    // Trunks, paler the further away.
    Color far(double k) => Color.lerp(p.col('w1'), p.col('w2'), k)!;
    void trunk(double x, double w, Color col, double base) {
      final path = Path();
      final pts = <Offset>[];
      for (var y = 40.0; y <= base; y += 40) {
        pts.add(Offset(x + math.sin(y * .012 + x) * w * .13, y));
      }
      double wd(double u) =>
          w * (.8 + .2 * u + math.pow(u, 14).toDouble() * 1.1);
      for (final (i, pt) in pts.indexed) {
        final hw = wd(pt.dy / base) / 2;
        i == 0
            ? path.moveTo(pt.dx - hw, pt.dy)
            : path.lineTo(pt.dx - hw, pt.dy);
      }
      for (var i = pts.length - 1; i >= 0; i--) {
        path.lineTo(pts[i].dx + wd(pts[i].dy / base) / 2, pts[i].dy);
      }
      c.drawPath(path..close(), fillOf(col));
    }

    for (var i = 0; i < 30; i++) {
      trunk(
        r.nextDouble() * 1280,
        9 + r.nextDouble() * 9,
        Color.lerp(far(.55), p.col('f2'), .12)!,
        618,
      );
    }
    for (var i = 0; i < 17; i++) {
      trunk(
        i * 78 + r.nextDouble() * 52,
        18 + r.nextDouble() * 14,
        Color.lerp(far(1), p.col('f2'), .32)!,
        640,
      );
    }
    final near = Color.lerp(p.col('trim'), p.col('f2'), .45)!;
    for (final (x, w) in [
      (20.0, 82.0),
      (196.0, 50.0),
      (318.0, 34.0),
      (962.0, 34.0),
      (1086.0, 52.0),
      (1262.0, 86.0),
    ]) {
      trunk(x, w, near, 668);
    }
    // Canopy leaves, kept pale at the very top.
    void leaves(int n, double y0, double y1, Color col, double a, double s) {
      for (var i = 0; i < n; i++) {
        final x = r.nextDouble() * 1280,
            e = (x - 640).abs() / 640,
            y = lerpD(y0, y1, r.nextDouble() * (.35 + e * .65));
        c.save();
        c.translate(x, y);
        c.rotate(r.nextDouble() * 6.283);
        final z = s * (.6 + r.nextDouble() * .8);
        c.drawPath(
          Path()
            ..moveTo(-z, 0)
            ..quadraticBezierTo(0, -z * .7, z, 0)
            ..quadraticBezierTo(0, z * .7, -z, 0),
          fillOf(withA(shade(col, .8 + r.nextDouble() * .5), a)),
        );
        c.restore();
      }
    }

    leaves(420, 72, 190, Color.lerp(p.col('f2'), p.col('w2'), .45)!, .75, 11);
    leaves(300, 74, 230, p.col('f2'), .85, 14);
    // Sky-bar scrim at the top for the status bar.
    c.drawRect(
      const Rect.fromLTWH(0, 0, 1280, 118),
      Paint()
        ..shader = linearV(0, 118, [
          withA(shade(p.col('w1'), 1.1), .98),
          withA(p.col('w1'), 0),
        ]),
    );
    // Floor.
    final floor = Path()..moveTo(0, 768);
    for (var x = 0.0; x <= 1280; x += 20) {
      floor.lineTo(x, 634 + math.sin(x * .011) * 9);
    }
    c.drawPath(
      floor
        ..lineTo(1280, 768)
        ..close(),
      Paint()
        ..shader = linearV(612, 768, [
          Color.lerp(p.col('f2'), p.col('w2'), .3)!,
          shade(p.col('trim'), .5),
        ]),
    );
    // Glowing mushrooms.
    for (var i = 0; i < 15; i++) {
      final x = 20 + r.nextDouble() * 1240,
          y = 690 + r.nextDouble() * 60,
          s = 7 + r.nextDouble() * 9;
      glow(c, Offset(x, y - s), s * 2.5, p.col('glow'), .4);
      c.drawRect(
        Rect.fromLTWH(x - s * .17, y - s, s * .34, s * 1.1),
        fillOf(p.col('num')),
      );
      c.drawPath(
        Path()
          ..moveTo(x - s, y - s * .8)
          ..quadraticBezierTo(x, y - s * 2.5, x + s, y - s * .8)
          ..close(),
        fillOf(shade(p.col('glow'), 1.25)),
      );
    }
    return rec.endRecording().toImageSync(1280, 768);
  }();

  /// The lock screen's forest.
  void forest(Canvas c, bool night) => c.drawImageRect(
    _forestImg(RideMode.normal, night),
    const Rect.fromLTWH(0, 0, 1280, 768),
    const Rect.fromLTWH(0, 0, 1280, 768),
    Paint(),
  );

  /// The storm world behind the tear: sky, cloud band, a sleeping town. A
  /// 1600-wide strip that scrolls.
  ui.Image _stormImg(RideMode mode, bool night) =>
      _storm[(mode, night)] ??= () {
        final p = _palOf(mode, night), rec = ui.PictureRecorder();
        final c = Canvas(rec), r = math.Random(31);
        c.drawRect(
          const Rect.fromLTWH(0, 0, 1600, 500),
          Paint()
            ..shader = linearV(
              0,
              480,
              [
                p.col('in1'),
                p.col('in2'),
                Color.lerp(p.col('in2'), p.col('in3'), .75)!,
              ],
              [0, .45, 1],
            ),
        );
        // Cloud puffs.
        for (var i = 0; i < 80; i++) {
          final x = r.nextDouble() * 1600,
              y = 60 + math.pow(r.nextDouble(), 1.3).toDouble() * 300,
              rr = 70 + r.nextDouble() * 90;
          c.drawOval(
            Rect.fromCenter(
              center: Offset(x, y),
              width: rr * 2.6,
              height: rr * 1.4,
            ),
            Paint()
              ..color = withA(Color.lerp(p.col('in2'), p.col('in3'), .3)!, .5)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
          );
        }
        // A sleeping town silhouette.
        final dk = shade(p.col('in1'), .55);
        c.drawRect(const Rect.fromLTWH(0, 452, 1600, 48), fillOf(dk));
        var x = 0.0;
        final win = shade(p.col('in3'), 1.45);
        while (x < 1540) {
          final w = 54 + r.nextDouble() * 60,
              h1 = 34 + r.nextDouble() * 30,
              y = 452 - h1;
          final k = r.nextDouble();
          if (k < .7) {
            c.drawRect(Rect.fromLTWH(x, y, w, h1 + 4), fillOf(dk));
            c.drawPath(
              polyPath([
                Offset(x - 7, y + 2),
                Offset(x + w * .5, y - 24 - r.nextDouble() * 16),
                Offset(x + w + 7, y + 2),
              ]),
              fillOf(dk),
            );
            for (var wi = 0; wi < 3; wi++) {
              if (r.nextDouble() > .45) {
                c.drawRect(
                  Rect.fromLTWH(x + 9 + wi * (w - 22) / 2.6, y + 12, 8, 11),
                  fillOf(win),
                );
              }
            }
          } else {
            c.drawRect(Rect.fromLTWH(x + w / 2 - 2, 342, 4, 112), fillOf(dk));
          }
          x += w + 8 + r.nextDouble() * 34;
        }
        return rec.endRecording().toImageSync(1600, 500);
      }();

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool night, double dt) {
    final p = blendMode(night ? _night : _day, times);
    _go.step(f, times.now, dt);
    final v = _go.v, sf = _go.share, t = times.now;
    final w = {for (final m in RideMode.values) m: modeShare(times, m)};

    c.drawImageRect(
      _forestImg(times.mode, night),
      const Rect.fromLTWH(0, 0, 1280, 768),
      const Rect.fromLTWH(0, 0, 1280, 768),
      Paint(),
    );

    // The opening: breathes and widens with speed.
    final wild =
        sf * .8 +
        (w[RideMode.hyper] ?? 0) * .26 +
        (w[RideMode.sport] ?? 0) * .1;
    final beat = math
        .pow(math.max(0, math.sin(t * (2.2 + sf * 4))), 6)
        .toDouble();
    final rx =
        lerpD(212, lerpD(282, 520, clampD(wild, 0, 1)), 1 - _go.pkFor(f)) +
        beat * 5;
    final ry =
        lerpD(
          150,
          lerpD(164, 188, clampD(wild * 1.3, 0, 1)),
          1 - _go.pkFor(f),
        ) +
        beat * 3;

    Offset at(double a, [double o = 0]) {
      final ca = math.cos(a), sa = math.sin(a);
      final k =
          math
              .pow(math.pow(ca.abs(), 2.3) + math.pow(sa.abs(), 2.3), -1 / 2.3)
              .toDouble() *
          (1 +
              .028 * math.sin(a * 3 + t * .7) +
              .02 * math.sin(a * 5 - t * 1.1));
      return Offset(_cx + ca * k * rx + o * ca, _cy + sa * k * ry + o * sa);
    }

    final hole = [for (var i = 0; i < 72; i++) at(i / 72 * 6.283)];

    // Light spilling round the tear.
    c.save();
    c.clipRect(const Rect.fromLTWH(0, 74, 1280, 568));
    c.drawCircle(
      const Offset(_cx, _cy),
      rx + 210,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(_cx, _cy),
          rx + 210,
          [withA(shade(p.col('in1'), .6), .9), withA(p.col('in1'), 0)],
          [.6, 1],
        ),
    );
    c.restore();

    // The storm world inside.
    c.save();
    c.clipPath(polyPath(hole));
    const hz = _cy + 84;
    final img = _stormImg(times.mode, night);
    for (final (ph, yoff, h, al) in [
      (_go.flow * 5 + t * 1, -400.0, 420.0, 1.0),
      (_go.flow * 26 + t * 5, -360.0, 420.0, .9),
    ]) {
      final s = wrapD(ph, 1600);
      c.drawImageRect(
        img,
        const Rect.fromLTWH(0, 0, 1600, 500),
        Rect.fromLTWH(-s, hz + yoff, 1600, h),
        Paint()..color = withA(const Color(0xFFFFFFFF), al),
      );
      if (s > 320) {
        c.drawImageRect(
          img,
          const Rect.fromLTWH(0, 0, 1600, 500),
          Rect.fromLTWH(1600 - s, hz + yoff, 1600, h),
          Paint()..color = withA(const Color(0xFFFFFFFF), al),
        );
      }
    }
    // Lightning.
    final lr = .4 + sf * .85 + (w[RideMode.hyper] ?? 0) * .6;
    final lp = (t * lr) % 1;
    if (lp < .14) {
      final lr2 = math.Random((t * lr).floor() * 77 + 3);
      final lx =
          _cx +
          (lr2.nextDouble() > .5 ? 1 : -1) * (150 + lr2.nextDouble() * 300);
      glow(
        c,
        Offset(lx, _cy - 90),
        260,
        shade(p.col('in3'), 1.3),
        .8 * (1 - lp / .14),
      );
    }
    // The whale, in sport/hyper.
    final big = clampD(
      (w[RideMode.sport] ?? 0) * .8 + (w[RideMode.hyper] ?? 0),
      0,
      1,
    );
    if (big > .04) {
      _whale(c, p, t, big);
    }
    // A dark calm middle so the number always reads.
    c.drawCircle(
      const Offset(_cx, _cy - 4),
      250,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(_cx, _cy - 4),
          250,
          [withA(shade(p.col('in1'), .6), .7), withA(p.col('in1'), 0)],
          [.24, 1],
        ),
    );
    c.restore();

    // The thick edge, lit from behind.
    for (final (lw, col) in [
      (70.0, withA(shade(p.col('in1'), .5), .26)),
      (34.0, withA(p.col('glow'), .38)),
      (18.0, withA(shade(p.col('glow'), 1.3), .7)),
    ]) {
      c.drawPath(
        polyPath(hole),
        lineOf(col, lw)..strokeJoin = StrokeJoin.round,
      );
    }

    // The wreath of roots.
    _rootRing(c, p, at, sf, beat, t);

    // Lanterns and the number.
    _lanternsAndNumber(c, f, p, times, sf, t, v);
    _cards(c, f, p, wild, t);

    turnSignal(
      c,
      SignalStyle.fireflies,
      const Offset(322, _cy - 4),
      -1,
      f.turnLeft,
      t,
      62,
    );
    turnSignal(
      c,
      SignalStyle.fireflies,
      const Offset(958, _cy - 4),
      1,
      f.turnRight,
      t,
      62,
    );
  }

  void _whale(Canvas c, Pal p, double t, double big) {
    final z = lerpD(.6, .86, big),
        bx = _cx + 760 - wrapD(t * 15 + _go.flow * 46, 1520),
        by = _cy - 96 + math.sin(t * .5) * 12;
    final dk = Color.lerp(
      Color.lerp(p.col('in2'), p.col('in3'), .5),
      const Color(0xFFFFFFFF),
      .1,
    )!;
    double wv(double u) => math.sin(t * 1.25 - u * 3.1) * lerpD(2, 24, u * u);
    final top = <Offset>[], bot = <Offset>[];
    c.globalAlpha(big * .96);
    c.translate(bx, by);
    c.scale(z);
    c.rotate(-.05 + math.sin(t * .5 + 1) * .03);
    for (var i = 0; i <= 26; i++) {
      final u = i / 26,
          x = -190 + u * 400,
          h =
              66 *
              math
                  .pow(
                    math.sin(
                      math.pi * math.pow(clampD(u * .93 + .035, 0, 1), .62),
                    ),
                    .85,
                  )
                  .toDouble();
      top.add(Offset(x, wv(u) - h * .86));
      bot.add(Offset(x, wv(u) + h * (.92 - .25 * u)));
    }
    final body = Path()..moveTo(top.first.dx, top.first.dy);
    for (final o in top.skip(1)) {
      body.lineTo(o.dx, o.dy);
    }
    for (var i = 26; i >= 0; i--) {
      body.lineTo(bot[i].dx, bot[i].dy);
    }
    body.close();
    // Tail.
    final tl = wv(1), fl = math.sin(t * 1.25 - 3.5);
    c.drawPath(
      Path()
        ..moveTo(198, tl - 8)
        ..cubicTo(
          226,
          tl - 10 + fl * 10,
          250,
          tl - 46 + fl * 22,
          292,
          tl - 56 + fl * 30,
        )
        ..quadraticBezierTo(268, tl - 14 + fl * 20, 250, tl + fl * 14)
        ..quadraticBezierTo(272, tl + 18 + fl * 20, 288, tl + 44 + fl * 30)
        ..cubicTo(250, tl + 36 + fl * 20, 226, tl + 12 + fl * 8, 198, tl + 9)
        ..close(),
      fillOf(dk),
    );
    c.drawPath(body, fillOf(dk));
    c.drawPath(body, lineOf(withA(shade(p.col('glow'), 1.3), .75), 2.6));
    c.drawCircle(const Offset(-140, 2), 5.4, fillOf(shade(p.col('in1'), .4)));
    c.drawCircle(const Offset(-141.5, .5), 2, fillOf(p.col('num')));
    c.restore();
  }

  void _rootRing(
    Canvas c,
    Pal p,
    Offset Function(double, [double]) at,
    double sf,
    double beat,
    double t,
  ) {
    for (final q in _roots) {
      const n = 34;
      final pts = <Offset>[];
      for (var i = 0; i <= n; i++) {
        final u = i / n,
            a = q.a + q.dir * u * q.l,
            lift = math.pow((u - .5).abs() * 2, 4).toDouble() * q.lift;
        pts.add(
          at(a, q.o + math.sin(u * q.freq * math.pi + q.k + t * .5) * 9 + lift),
        );
      }
      final ww = q.w * (1 + .16 * sf) * (1 + .07 * beat);
      _ribbon(
        c,
        pts,
        (u) =>
            ww *
                math
                    .pow(math.sin(math.pi * math.min(1, u + .0)), .75)
                    .toDouble() +
            3,
        shade(p.col('vine'), .85 + q.k.remainder(1) * .4),
      );
      // Light running along it.
      final light = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final o in pts.skip(1)) {
        light.lineTo(o.dx, o.dy);
      }
      c.drawPath(
        light,
        lineOf(withA(shade(p.col('glow'), 1.45), .9), math.max(1.6, ww * .13)),
      );
    }
  }

  void _ribbon(
    Canvas c,
    List<Offset> p,
    double Function(double) wf,
    Color col,
  ) {
    final n = p.length, l = <Offset>[], r = <Offset>[];
    for (var i = 0; i < n; i++) {
      final a = p[math.max(0, i - 1)], b = p[math.min(n - 1, i + 1)];
      final d = b - a,
          m = d.distance.clamp(1e-6, double.infinity),
          w = wf(i / (n - 1)) / 2;
      l.add(Offset(p[i].dx - d.dy / m * w, p[i].dy + d.dx / m * w));
      r.add(Offset(p[i].dx + d.dy / m * w, p[i].dy - d.dx / m * w));
    }
    final path = Path()..moveTo(l.first.dx, l.first.dy);
    for (final o in l.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    for (var i = n - 1; i >= 0; i--) {
      path.lineTo(r[i].dx, r[i].dy);
    }
    c.drawPath(path..close(), fillOf(col));
  }

  void _lanternsAndNumber(
    Canvas c,
    RideFrame f,
    Pal p,
    LayoutTimes times,
    double sf,
    double t,
    double v,
  ) {
    final sway = math.sin(t * .9) * 3 + clampD(_go.accel * 1.4, -16, 16);
    final turning = f.turnLeft != f.turnRight ? (f.turnLeft ? -1 : 1) : 0;
    final ph = (t * 1.5) % 1;
    // Rope.
    c.save();
    for (final s in [0, 1]) {
      final a = Offset(196 + s * 448, 82), b = Offset(644 + s * 448 - 8, 82);
      c.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo((a.dx + b.dx) / 2 + sway, 82 + 34, b.dx, b.dy),
        lineOf(p.col('vine'), 2.6),
      );
    }
    c.restore();
    for (final b in _lamps) {
      final hot = turning != 0
          ? (turning * (b.x - _cx) > -1 && ph < .62 ? 1.0 : .08)
          : f.turnLeft && f.turnRight
          ? (ph < .62 ? 1.0 : .1)
          : .5 +
                .18 * math.sin(t * 1.7 + b.k) +
                .3 * clampD(sf, 0, 1) * math.max(0, math.sin(t * 5 + b.k));
      final col = turning != 0 || f.turnLeft ? const Color(0xFF2FE070) : b.col;
      final z = b.s;
      c.save();
      c.translate(b.x + sway * .5, b.y);
      c.rotate(
        math.sin(t * 1.2 + b.k) * .05 - clampD(_go.accel / 26, -.32, .32),
      );
      glow(c, Offset(0, 28 * z), 75 * z, col, hot);
      c.scale(z);
      c.drawLine(Offset.zero, const Offset(0, 11), lineOf(p.col('vine'), 2.4));
      final bw = b.shape == 1
              ? 15.0
              : b.shape == 2
              ? 21.0
              : 18.0,
          bh = b.shape == 1
              ? 46.0
              : b.shape == 2
              ? 34.0
              : 40.0;
      c.drawPath(
        Path()
          ..moveTo(-8, 14)
          ..cubicTo(-bw - 5, 14 + bh * .2, -bw - 5, 14 + bh * .8, -7, 14 + bh)
          ..lineTo(7, 14 + bh)
          ..cubicTo(bw + 5, 14 + bh * .8, bw + 5, 14 + bh * .2, 8, 14)
          ..close(),
        Paint()
          ..shader = ui.Gradient.radial(Offset(0, 16 + bh * .5), bh * .75, [
            shade(col, lerpD(1.25, 1.9, hot)),
            shade(col, lerpD(.55, 1.05, hot)),
          ]),
      );
      c.drawRRect(rrect(-8, 13 + bh, 16, 5, 2), fillOf(p.col('vine')));
      c.restore();
    }
    // The number: wide white, glow behind.
    final s = speedOrState(f), fz = s.length > 2 ? 128.0 : 150.0;
    glow(c, const Offset(_cx, _cy), 150, p.col('glow'), .35 + .25 * sf);
    final z =
        1 +
        .07 *
            (1 - easeOut(clampD(_tenHold(f, t) / .35, 0, 1))) *
            clampD(v / 10, 0, 1);
    c.save();
    c.translate(_cx, _cy - 2);
    c.scale(z);
    _text.cap(c, s, 0, 0, size: fz, color: p.col('num'));
    c.restore();
    _text.cap(
      c,
      modeWord(f.mode),
      _cx,
      _cy - 101,
      size: 23,
      color: p.col('num'),
    );
    final u = f.reverse
        ? '${f.speed.round()} km/h'
        : int.tryParse(s) == null
        ? unitWord(f)
        : 'km/h';
    _text.cap(c, u, _cx, _cy + 97, size: 20, color: p.col('num'));
  }

  double _lastTenAt = -9;
  int _lastTen = -1;
  double _tenHold(RideFrame f, double t) {
    final tn = f.speed ~/ 10;
    if (tn != _lastTen) {
      _lastTen = tn;
      _lastTenAt = t;
    }
    return t - _lastTenAt;
  }

  void _cards(Canvas c, RideFrame f, Pal p, double wild, double t) {
    // Picture frames on the wall; near full speed they lean.
    final ct = {true: 0, false: 0};
    final fl = clampD(wild * 1.2 - .35, 0, 1);
    for (final r in readingsOf(f)) {
      final i = ct[r.left]!;
      ct[r.left] = i + 1;
      final cx = r.left ? 146.0 : 1124.0, cy = const [352.0, 482.0][i];
      final ro =
          (r.left ? -1 : 1) * (i == 1 ? -.022 : .03) +
          math.sin(t * 1.7 + i * 2 + cx) * .035 * fl;
      c.save();
      c.translate(
        cx + math.sin(t * 1.1 + i + cx) * 5 * fl,
        cy + math.sin(t * 1.4 + i * 2.4 + cx) * 8 * fl,
      );
      c.rotate(ro);
      c.drawRRect(
        rrect(-88 + 4, -52 + 8, 176, 104, 5),
        fillOf(const Color(0x5C000000)),
      );
      c.drawRRect(
        rrect(-88, -52, 176, 104, 5),
        fillOf(shade(p.col('trim'), 1.12)),
      );
      c.drawRect(const Rect.fromLTWH(-75, -39, 150, 78), fillOf(p.col('card')));
      _text.cap(
        c,
        r.value,
        0,
        r.share == null ? -9 : -16,
        size: 27,
        color: p.col('ci'),
      );
      _text.cap(
        c,
        r.label,
        0,
        r.share == null ? 21 : 10,
        size: 16,
        color: p.col('ci'),
      );
      if (r.share case final q?) {
        c.drawRRect(
          rrect(-56, 25, 112, 7, 3.5),
          fillOf(withA(p.col('ci'), .22)),
        );
        c.drawRRect(
          rrect(-56, 25, math.max(7, 112 * q), 7, 3.5),
          fillOf(r.low ? const Color(0xFFE02A1A) : p.col('glow')),
        );
      }
      c.restore();
    }
  }
}

extension on Canvas {
  // A tiny helper to fade a whole draw block.
  void globalAlpha(double a) => saveLayer(
    null,
    Paint()..color = withA(const Color(0xFFFFFFFF), clampD(a, 0, 1)),
  );
}

extension on Motion {
  /// 1 while parked, falling to 0 moving — Other Side uses it to close the tear.
  double pkFor(RideFrame f) =>
      f.parked && f.speed < .5 ? 1 : clampD(1 - v / 20, 0, 1);
}

/// The Normal colours, for the lock screen.
Pal otherPal(bool night) => (night ? _night : _day)[RideMode.normal]!;
