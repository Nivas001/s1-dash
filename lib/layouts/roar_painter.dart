import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Roar: a tiger holds the speed in its jaws. The faster the ride, the wider
/// it opens and the fiercer it looks; its eyes follow the turn signal. Its
/// coat is a painting for each mode; eyes, mouth and whiskers are live.
const _keys =
    'bg top leaf leaf2 fur furD pale stripe eye pink mouth num card ci';

final _day = {
  RideMode.eco: hexPal(
    _keys,
    'd4e69a eef6cc b4d06c 8fb84a f0a848 b8661c fff3da 36190a 8fc92e d98274 4a1418 fff6e2 2c4a1c f6fadc',
  ),
  RideMode.normal: hexPal(
    _keys,
    '17694d c4e6cf 0f5340 2f9468 f28a24 a84c0c fff2de 26120a ffc62e e08478 4a1218 fff6e6 26140a ffe6c0',
  ),
  RideMode.sport: hexPal(
    _keys,
    'ffb92e ffe7a8 f29416 ffe08a e2481a 941f08 ffe9d6 200806 ffe23c e07a6c 3c070c fff4e4 3c0c08 ffe6cc',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '45209c d9c6ff 351580 7a3ce0 eef0fa a4aede ffffff 17163c 35e6ff f08aa8 180c38 ffffff 1a1040 f0ecff',
  ),
  RideMode.reverse: hexPal(
    _keys,
    'd8d2c4 f4efe4 bcb4a2 f0ebe0 b8ab9c 74685c fffaf2 362d26 8fd0c0 cc8e84 382024 fffaf0 38322a f6f0e4',
  ),
};
final _night = {
  RideMode.eco: hexPal(
    _keys,
    '14281a 0d1d12 0d1d12 24472a d08a34 854812 ecd6b0 1c0d05 c9f25a b86558 280a0e fff0d0 1d3a22 f0f4d8',
  ),
  RideMode.normal: hexPal(
    _keys,
    '07261d 041a14 041a14 124a38 cc6e18 7c3808 ecd6bc 160a05 ffd84a b05c54 260810 ffefd8 1a0e08 f4dcb8',
  ),
  RideMode.sport: hexPal(
    _keys,
    '3a0f06 280803 280803 6a220c b83810 6a1604 ecc8ae 120403 ffe64a ac4c42 20040a ffeedd 2a0806 ffdcc0',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '0e0628 08031a 08031a 2a1266 c4cdea 6c78b4 eef2ff 0a0a26 4df2ff b85c80 0a0522 ffffff 140a34 e8e4ff',
  ),
  RideMode.reverse: hexPal(
    _keys,
    '24221f 191715 191715 3a3632 8a7e72 4c443c dcd2c4 181411 a6ecd8 985c54 1c0f12 fff4e4 302b26 ece4d6',
  ),
};

({Color card, Color ink, Color lit, Color litInk}) roarInk(
  RideMode mode,
  bool night,
) {
  final p = (night ? _night : _day)[mode]!;
  return (
    card: p.col('card'),
    ink: p.col('ci'),
    lit: p.col('eye'),
    litInk: const Color(0xFF17100A),
  );
}

/// A card torn by claws: the shape of the readings and the keys.
Path clawPath(double x, double y, double w, double h) => polyPath([
  Offset(x + 16, y),
  Offset(x + w, y + 4),
  Offset(x + w - 4, y + h - 14),
  Offset(x + w - 20, y + h),
  Offset(x, y + h - 3),
  Offset(x + 3, y + 14),
]);

class _Blade {
  const _Blade(this.a, this.p, this.s, this.l, this.light);
  final double a, p, s, l;
  final bool light;
}

class RoarArt extends LayoutArt {
  RoarArt() {
    final r = math.Random(12);
    for (var i = 0; i < 48; i++) {
      _blades.add(
        _Blade(
          i * 2.39996 + r.nextDouble() * .4,
          r.nextDouble(),
          .7 + r.nextDouble() * .6,
          .7 + r.nextDouble() * .8,
          r.nextDouble() > .6,
        ),
      );
    }
  }

  final _blades = <_Blade>[];
  final _go = Motion();
  final _text = TextKeep(roarFont);
  final _pics = PictureKeep();
  double _look = 0;

  /// The night coats are the day paintings with the light turned down.
  static const _dim = ColorFilter.mode(Color(0xFFD9CDC6), BlendMode.modulate);

  /// [outer, bend, inner, width]: where a charge runs in Hyper.
  static const _stripes = [
    (Offset(338, 226), Offset(286, 222), Offset(250, 206), 24.0),
    (Offset(362, 286), Offset(306, 284), Offset(254, 268), 27.0),
    (Offset(372, 352), Offset(312, 346), Offset(270, 322), 26.0),
    (Offset(374, 424), Offset(316, 406), Offset(280, 372), 26.0),
    (Offset(360, 498), Offset(312, 472), Offset(286, 428), 24.0),
    (Offset(126, 100), Offset(176, 132), Offset(176, 176), 24.0),
    (Offset(26, 92), Offset(44, 132), Offset(24, 184), 19.0),
  ];

  @override
  void dispose() {
    _pics.dispose();
    _text.dispose();
  }

  void _both(Canvas c, void Function(int side) draw) {
    for (final s in const [1, -1]) {
      c.save();
      c.scale(s.toDouble(), 1);
      draw(s);
      c.restore();
    }
  }

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final m = blendMode(n ? _night : _day, times), t = times.now;
    _go.step(f, t, dt);
    final v = _go.v, sf = _go.share;
    final sport = modeShare(times, RideMode.sport),
        hyper = modeShare(times, RideMode.hyper);
    final mean = clampD(
      sf * 1.1 +
          sport * .25 +
          hyper * .3 -
          modeShare(times, RideMode.eco) * .15,
      0,
      1,
    );
    _undergrowth(c, m, n, sf, t);

    final wild = f.mode == RideMode.sport || f.mode == RideMode.hyper;
    final loud = wild && times.changed
        ? clampD(1 - times.modeT / 1.1, 0, 1)
        : 0.0;
    if (loud > 0) {
      for (var k = 0; k < 4; k++) {
        final q = clampD(times.modeT * 1.3 - k * .16, 0, 1);
        if (q <= 0 || q >= 1) continue;
        c.drawOval(
          Rect.fromCenter(
            center: const Offset(640, 500),
            width: 600 + q * 1040,
            height: 480 + q * 840,
          ),
          lineOf(withA(m.col('pale'), (1 - q) * .8), 16 * (1 - q)),
        );
      }
    }

    // It lifts its head as the layout starts up, then opens its eyes.
    final wake = easeOut(times.bootK(.9));
    final open = clampD((times.bootT() - .5) / .4, 0, 1);
    final bob = math.sin(_go.swim * 1.5) * (1.5 + 6 * sf);
    c.save();
    c.translate(
      640 + math.sin(t * 61) * 5 * loud,
      bob + 8 + math.cos(t * 53) * 4 * loud + (1 - wake) * 90,
    );
    c.translate(0, 420);
    c.scale(.93 * (1 + .006 * math.sin(t * 1.7)) * lerpD(.86, 1, wake));
    c.translate(0, -420);
    _coat(c, times, 'head', const Rect.fromLTWH(-440, 20, 880, 700), n);
    if (hyper > .05) _charge(c, m, hyper, t);
    _eyes(c, f, m, n, mean, hyper, open, loud > 0, t, dt);
    _mouth(c, m, mean);
    _coat(c, times, 'nose', const Rect.fromLTWH(-240, 180, 480, 270), n);
    _whiskers(c, m, sf, mean);
    c.restore();

    final s = speedOrState(f), since = _go.sinceTen(t);
    final beat = v > 5 ? .08 * (1 - easeOut(clampD(since / .35, 0, 1))) : 0.0;
    c.save();
    c.translate(640, 520);
    c.scale(1 + beat);
    final size = s.length > 2 ? 122.0 : 150.0;
    _text.cap(c, s, 0, 5, size: size, color: const Color(0x80000000));
    _text.cap(c, s, 0, 0, size: size, color: m.col('num'));
    c.restore();
    _text.cap(
      c,
      unitWord(f),
      640,
      607,
      size: 22,
      color: shade(m.col('mouth'), .8),
    );
    _cards(c, f, m);
    turnSignal(
      c,
      SignalStyle.claws,
      const Offset(144, 612),
      -1,
      f.turnLeft,
      t,
      44,
    );
    turnSignal(
      c,
      SignalStyle.claws,
      const Offset(1124, 612),
      1,
      f.turnRight,
      t,
      44,
    );
  }

  /// The lock screen's jungle.
  void jungle(Canvas c, bool n, double t, double dt, double rush) {
    _go.flow += (.05 + rush) * dt;
    _go.swim += 2.2 * dt;
    _undergrowth(c, (n ? _night : _day)[RideMode.normal]!, n, rush * .5, t);
  }

  /// Only its eyes, in the dark: [open] 0 to 1, [side] where they look.
  void eyes(Canvas c, bool n, double open, double side, double t, double dt) {
    final m = (n ? _night : _day)[RideMode.normal]!;
    _look = lerpD(_look, side, math.min(1, dt * 4));
    _eyes(
      c,
      const RideFrame(),
      m,
      true,
      open * .5,
      0,
      open,
      false,
      t,
      0,
    );
  }

  /// The whole face around (0, 400), [mean] 0 to 1.
  void face(Canvas c, bool n, double mean, double t) {
    final m = (n ? _night : _day)[RideMode.normal]!;
    final times = LayoutTimes(
      now: t,
      mode: RideMode.normal,
      prevMode: RideMode.normal,
      modeAt: -99,
      bootAt: -99,
    );
    _coat(c, times, 'head', const Rect.fromLTWH(-440, 20, 880, 700), n);
    _eyes(c, const RideFrame(), m, n, mean, 0, 1, true, t, 0);
    _mouth(c, m, mean);
    _coat(c, times, 'nose', const Rect.fromLTWH(-240, 180, 480, 270), n);
    _whiskers(c, m, mean, mean);
  }

  /// Fetches the paintings ahead of the unlock.
  void warm() {
    _pics['roar_normal_head.webp'];
    _pics['roar_normal_nose.webp'];
  }

  void _undergrowth(Canvas c, Pal m, bool n, double sf, double t) {
    final bg = m.col('bg');
    c.drawRect(
      Offset.zero & layoutSize,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(640, 380), 760, [
          shade(bg, 1.12),
          shade(bg, .82),
        ]),
    );
    // Four paths, one for each colour: a lit and a shaded side to each blade.
    final paths = List.generate(4, (_) => Path());
    for (final b in _blades) {
      final q = wrapD(b.p + _go.flow * .42 * b.s, 1);
      final r = 270 + math.pow(q, 1.6).toDouble() * 640,
          l = (80 + q * 210) * b.l * (1 + sf * .8),
          w = (14 + q * 52) * (1 - sf * .35) * clampD(q * 5, 0, 1);
      final a = b.a + math.sin(t * .8 + b.p * 9) * .05,
          ca = math.cos(a),
          sa = math.sin(a);
      Offset at(double x, double y) =>
          Offset(640 + x * ca - y * sa, 390 + x * sa + y * ca);
      final root = at(r, 0),
          tip = at(r + l, w * .25),
          rib = at(r + l * .5, w * .1);
      final k = b.light ? 2 : 0;
      for (final (side, i) in [(-w, k), (w * .75, k + 1)]) {
        final edge = at(r + l * .45, side);
        paths[i]
          ..moveTo(root.dx, root.dy)
          ..quadraticBezierTo(edge.dx, edge.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(rib.dx, rib.dy, root.dx, root.dy);
      }
    }
    final leaf = m.col('leaf'), leaf2 = m.col('leaf2');
    for (final (i, col) in [
      (0, leaf),
      (1, shade(leaf, .8)),
      (2, leaf2),
      (3, shade(leaf2, .8)),
    ]) {
      c.drawPath(paths[i], fillOf(col));
    }
    // Light from above, so the status bar's own icons always read.
    final top = m.col('top');
    c.drawRect(
      const Rect.fromLTWH(0, 0, 1280, 150),
      Paint()
        ..shader = linearV(
          0,
          150,
          [top, withA(top, .9), withA(top, 0)],
          [0, .42, 1],
        ),
    );
  }

  /// The painting for the mode, fading over from the last one.
  void _coat(Canvas c, LayoutTimes times, String part, Rect to, bool n) {
    void put(RideMode mode, double a) {
      final im = _pics['roar_${mode.name}_$part.webp'];
      if (im == null || a <= 0) return;
      c.drawImageRect(
        im,
        Offset.zero & Size(im.width.toDouble(), im.height.toDouble()),
        to,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(0, 0, 0, a)
          ..colorFilter = n ? _dim : null,
      );
    }

    final k = times.changed ? smoothD(times.modeT / .5) : 1.0;
    if (k < 1) put(times.prevMode, 1);
    put(times.mode, k);
  }

  void _charge(Canvas c, Pal m, double hyper, double t) {
    _both(c, (_) {
      for (final (i, (a, b, e, w)) in _stripes.indexed) {
        final z =
            hyper *
            math.pow(math.max(0, math.sin(t * 7 - i * .8)), 3).toDouble();
        if (z < .03) continue;
        c.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..quadraticBezierTo(b.dx, b.dy, e.dx, e.dy),
          lineOf(withA(m.col('eye'), .7 * z), w * .4),
        );
      }
    });
  }

  void _eyes(
    Canvas c,
    RideFrame f,
    Pal m,
    bool n,
    double mean,
    double hyper,
    double open,
    bool roaring,
    double t,
    double dt,
  ) {
    final want = f.turnLeft && !f.turnRight
        ? -1.0
        : f.turnRight && !f.turnLeft
        ? 1.0
        : f.reverse
        ? math.sin(t * .9)
        : 0.0;
    _look = lerpD(_look, want, math.min(1, dt * 7));
    final blink = t % 4.3 < .16 && !roaring ? .06 : 1.0;
    final normal = f.mode == RideMode.normal ? .16 : 0.0;
    final op = (.6 + normal + .4 * mean) * blink * lerpD(.06, 1, open);
    final eye = m.col('eye'), stripe = m.col('stripe');
    final glow = (n ? .7 : 0) + hyper * .6;

    Path lids(double z) => Path()
      ..moveTo(-64 * z, 18)
      ..cubicTo(
        -40 * z,
        (-30 * op - 2) * z,
        20 * z,
        (-52 * op - 6) * z,
        62 * z,
        -10,
      )
      ..cubicTo(
        44 * z,
        (26 * op + 4) * z,
        -10 * z,
        (40 * op + 8) * z,
        -64 * z,
        18,
      )
      ..close();

    _both(c, (side) {
      c.translate(152, 266);
      c.rotate(-.2 - .14 * mean);
      radialGlow(
        c,
        const Rect.fromLTWH(-120, -120, 240, 240),
        Offset.zero,
        110,
        eye,
        .5 * glow,
      );
      c.drawPath(lids(1.16), fillOf(shade(stripe, .7)));
      final ball = lids(1);
      c.drawPath(
        ball,
        Paint()
          ..shader = linearV(-40, 0, const [
            Color(0xFFB8AD96),
            Color(0xFFFFFDF2),
          ]),
      );
      c.save();
      c.clipPath(ball);
      final x = _look * side * 17, iris = Offset(x, -4);
      const r = 36.0;
      c.drawCircle(
        iris,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            iris,
            r,
            [shade(eye, 1.45), eye, shade(eye, .42)],
            [0, .6, 1],
          ),
      );
      strokeLines(
        c,
        [
          for (var k = 0; k < 26; k++)
            (
              iris + Offset(math.cos(k * .24166), math.sin(k * .24166)) * 14,
              iris + Offset(math.cos(k * .24166), math.sin(k * .24166)) * 33,
            ),
        ],
        withA(shade(eye, .6), .5),
        1.6,
      );
      c.drawCircle(iris, r - 1, lineOf(const Color(0xBF140A05), 4.5));
      c.save();
      c.translate(iris.dx, iris.dy);
      c.rotate(.2 + .14 * mean);
      c.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: lerpD(34, 16, mean),
          height: lerpD(36, 50, mean),
        ),
        fillOf(const Color(0xFF0A0706)),
      );
      c.restore();
      c.drawRect(
        const Rect.fromLTWH(-90, -80, 190, 84),
        Paint()
          ..shader = linearV(-50, 4, const [
            Color(0xB3000000),
            Color(0x00000000),
          ]),
      );
      c.drawCircle(
        iris + const Offset(-11, -11),
        7.5,
        fillOf(const Color(0xFFFFFFFF)),
      );
      c.drawCircle(
        iris + const Offset(12, 12),
        3.4,
        fillOf(const Color(0xB3FFFFFF)),
      );
      c.restore();
      c.drawPath(
        Path()
          ..moveTo(-70, 20)
          ..cubicTo(-42, -32 * op - 4, 20, -56 * op - 9, 72, -14),
        lineOf(shade(stripe, .75), 9),
      );
    });
  }

  void _mouth(Canvas c, Pal m, double mean) {
    final mw = lerpD(196, 240, mean), mb = lerpD(626, 646, mean);
    Path cave(double z) => Path()
      ..moveTo(-mw - z, 398)
      ..cubicTo(-mw - z - 14, 556 + z, -mw * .68 - z, mb + z, 0, mb + z)
      ..cubicTo(mw * .68 + z, mb + z, mw + z + 14, 556 + z, mw + z, 398)
      ..close();
    final pink = m.col('pink'), mouth = m.col('mouth');
    c.drawPath(cave(9), fillOf(shade(m.col('stripe'), .8)));
    c.drawPath(cave(2), fillOf(shade(pink, .62)));
    final hole = cave(-8);
    c.drawPath(
      hole,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(0, 500), 250, [
          shade(mouth, .45),
          mouth,
        ]),
    );
    c.save();
    c.clipPath(hole);
    final th = lerpD(72, 84, mean);
    c.drawOval(
      Rect.fromCenter(
        center: Offset(0, mb + 14),
        width: mw * 1.48,
        height: th * 2,
      ),
      Paint()..shader = linearV(560, 650, [shade(pink, 1.16), shade(pink, .6)]),
    );

    void tooth(double x, double y, double w, double l) => c.drawPath(
      Path()
        ..moveTo(x - w, y)
        ..cubicTo(
          x - w,
          y + l * .5,
          x - w * .3,
          y + l * .85,
          x + w * .12,
          y + l,
        )
        ..cubicTo(x + w * .7, y + l * .75, x + w * 1.02, y + l * .4, x + w, y)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(x - w, 0),
          Offset(x + w, 0),
          const [Color(0xFFFFFEF6), Color(0xFFF6EEDA), Color(0xFFBFAE8C)],
          const [0, .55, 1],
        ),
    );
    _both(c, (_) {
      tooth(mw * .8, 414, 24, lerpD(64, 124, mean));
      tooth(mw * .56, 424, 11, 24);
      for (var k = 0; k < 3; k++) {
        tooth(16 + k * 28, 424, 12, 20);
      }
      tooth(mw * .68, mb - 14, 17, -lerpD(40, 80, mean));
    });
    c.restore();
  }

  void _whiskers(Canvas c, Pal m, double sf, double mean) {
    final wind = math.sin(_go.swim * 3) * (2 + 9 * sf);
    if (mean > .3) {
      final p = lineOf(
        withA(shade(m.col('furD'), .8), clampD(mean * 1.5 - .5, 0, 1) * .7),
        5,
      );
      for (var k = 0; k < 3; k++) {
        c.drawPath(
          Path()
            ..moveTo(-40.0 - k * 5, 262.0 + k * 20)
            ..quadraticBezierTo(
              0,
              250 + k * 20 - 8 * mean,
              40.0 + k * 5,
              262.0 + k * 20,
            ),
          p,
        );
      }
    }
    final p = Path();
    for (final s in const [-1.0, 1.0]) {
      for (var k = 0; k < 5; k++) {
        p
          ..moveTo(s * (130 + k * 9), 364.0 + k * 11)
          ..quadraticBezierTo(
            s * 256,
            338.0 + k * 20,
            s * (372 - k * 7),
            322 + k * 34 + wind * (1 + k * .3) - 16 * sf,
          );
      }
    }
    c.drawPath(p, lineOf(const Color(0xF2FFFCF0), 3));
  }

  void _cards(Canvas c, RideFrame f, Pal m) {
    final card = m.col('card'), ci = m.col('ci');
    final accent = f.mode == RideMode.hyper ? m.col('eye') : m.col('fur');
    c.drawPath(clawPath(56, 300, 176, 58), fillOf(accent));
    _text.cap(c, modeWord(f.mode), 144, 329, size: 27, color: m.col('stripe'));
    var left = 0, right = 0;
    for (final r in readingsOf(f)) {
      final x = r.left ? 56.0 : 1036.0,
          y = const [372.0, 488.0][r.left ? left++ : right++],
          h = r.share == null ? 84.0 : 104.0;
      c.drawPath(
        clawPath(x + 4, y + 6, 176, h),
        fillOf(const Color(0x40000000)),
      );
      c.drawPath(clawPath(x, y, 176, h), fillOf(card));
      _text.cap(c, r.value, x + 88, y + 30, size: 27, color: ci);
      _text.cap(c, r.label, x + 88, y + 58, size: 16, color: ci);
      if (r.share case final q?) {
        final on = Path(), off = Path();
        for (var k = 0; k < 10; k++) {
          final a = x + 20 + k * 14;
          (k < (q * 10).round() ? on : off).addPolygon([
            Offset(a + 7, y + 74),
            Offset(a + 12, y + 75),
            Offset(a + 5, y + 94),
            Offset(a, y + 93),
          ], true);
        }
        c.drawPath(off, fillOf(withA(ci, .2)));
        c.drawPath(on, fillOf(r.low ? const Color(0xFFFF4A30) : accent));
      }
    }
  }
}

/// Kept for tests: every picture the layout can ask for.
Iterable<String> get roarPictures => [
  for (final m in RideMode.values)
    for (final part in const ['head', 'nose']) 'roar_${m.name}_$part.webp',
];

/// The Normal colours, for the lock screen.
Pal roarPal(bool night) => (night ? _night : _day)[RideMode.normal]!;
