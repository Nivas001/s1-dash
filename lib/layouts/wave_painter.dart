import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Big Wave: an old woodblock print that moves. The sea is calm at a crawl;
/// two great waves rise and curl around the sun as the scooter speeds up,
/// and the sun carries the speed. Reverse pulls the tide back.
const _keys = 's1 s2 sun rim ray w1 w2 w3 w4 foam ink card ci';

final _day = {
  RideMode.eco: hexPal(
    _keys,
    'f6f2d0 cfe6b0 fffbe6 e8b43c ffffff 9fd0a0 4fa878 1f7f5c 0d5540 fffdf0 0f4032 0f4a3a f4f6d8',
  ),
  RideMode.normal: hexPal(
    _keys,
    'ffd9a8 ffb07a fff4d6 e0482c fff0cc f0a070 dc6a48 b23c30 74201f fff6e4 5e1a16 641c1a ffecd0',
  ),
  RideMode.sport: hexPal(
    _keys,
    'ff8a44 e23a1c ffe9a8 5c0c12 ffb050 c42a1c 951a18 660f14 3c070c ffeed8 4a0a0c 40080c ffe2c4',
  ),
  RideMode.hyper: hexPal(
    _keys,
    'ff8cc4 6a1fb4 fff0c4 32e0e8 ff9ccc 8a30d0 5a1cac 3a1084 1f0658 e8fbff 32087a 24075c e4f6ff',
  ),
  RideMode.reverse: hexPal(
    _keys,
    'ebe4d2 cfc4ae fffaf0 8a6a48 ffffff b8ab94 94866f 6c604e 453c30 fffcf4 3a3026 3c3228 f4ecdc',
  ),
};
final _night = {
  RideMode.eco: hexPal(
    _keys,
    '0c2620 163c30 f2ecc8 c89a34 2a5a48 2c6a54 1c5444 123e32 0a2a22 e4eed8 0c3024 123c30 e8f0d4',
  ),
  RideMode.normal: hexPal(
    _keys,
    '2a0f1c 5c2028 ffe6b8 c84a28 5a2430 7a3034 5c1f28 40141e 280a14 f4dcc4 4a1412 3a1218 ffe4c4',
  ),
  RideMode.sport: hexPal(
    _keys,
    '2c0608 6a1010 ffdc94 ff5a28 7a1a14 6c1214 4c0c10 32080c 1c0406 f6d4bc 4a0a0c 2c070a ffd8bc',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '0a0424 32106c ffeec0 32e0e8 3a1674 4a189c 30107a 1e0a58 100438 d0f4ff 2c0a68 170848 dcf2ff',
  ),
  RideMode.reverse: hexPal(
    _keys,
    '1e1c18 38332c f0e6d0 a8845c 45403a 5c5244 463e34 302b24 1e1a16 e0d6c4 3a3026 2a2520 ece2d0',
  ),
};

({Color card, Color ink, Color lit, Color litInk}) waveInk(
  RideMode mode,
  bool night,
) {
  final p = (night ? _night : _day)[mode]!, rim = p.col('rim');
  return (
    card: p.col('card'),
    ink: p.col('ci'),
    lit: rim,
    litInk: rim.computeLuminance() > .3
        ? const Color(0xFF1C0C08)
        : const Color(0xFFFFFFFF),
  );
}

/// A smooth line through [pts], [n] steps between each pair.
List<Offset> _through(List<Offset> pts, int n) {
  final out = <Offset>[];
  for (var s = 0; s < pts.length - 1; s++) {
    final b = pts[s],
        c = pts[s + 1],
        a = s > 0 ? pts[s - 1] : b,
        d = s + 2 < pts.length ? pts[s + 2] : c;
    for (var i = 0; i < n; i++) {
      final t = i / n;
      out.add(
        (b * 2 +
                (c - a) * t +
                (a * 2 - b * 5 + c * 4 - d) * (t * t) +
                (b * 3 - a - c * 3 + d) * (t * t * t)) *
            .5,
      );
    }
  }
  return out..add(pts.last);
}

class WaveArt extends LayoutArt {
  WaveArt() {
    final r = math.Random(63);
    for (var i = 0; i < 48; i++) {
      _spray.add((r.nextDouble(), r.nextDouble(), r.nextDouble()));
    }
  }

  final _spray = <(double, double, double)>[];
  final _go = Motion();
  final _text = TextKeep(waveFont);
  final _discs = DiscBatch(700);
  double _rise = -1;

  @override
  void dispose() => _text.dispose();

  static int _i(Color c) => c.toARGB32();

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final m = blendMode(n ? _night : _day, times), t = times.now;
    _go.step(f, t, dt);
    final sf = _go.share, dir = f.reverse ? -1 : 1;
    final want = .16 + .84 * smoothD(sf * 1.15);
    // Starting up, the sea swells once and settles.
    if (_rise < 0) _rise = want;
    _rise = lerpD(_rise, want, math.min(1, dt * 1.8));
    final boot = times.booting(1.6)
        ? math.sin(times.bootK(1.6) * math.pi) * .55
        : 0.0;
    final h = clampD(_rise + boot * (1 - _rise), 0, 1);

    c.drawRect(
      Offset.zero & layoutSize,
      Paint()..shader = linearV(0, 620, [m.col('s1'), m.col('s2')]),
    );
    _rays(c, m, sf, t);
    _clouds(c, m);
    final foam = m.col('foam');
    _roll(
      c,
      m,
      520 - 26 * h,
      22 + 26 * h,
      520,
      -_go.flow * .16 - .1,
      'w1',
      withA(foam, .55),
      9 + 5 * h,
      t,
    );
    _great(c, m, h, t * dir);
    c.save();
    c.translate(1280, 0);
    c.scale(-1, 1);
    c.translate(-70, 150);
    _great(c, m, h * .72, t * dir + 2.2);
    c.restore();
    _sun(c, f, m, times);
    _roll(
      c,
      m,
      606 - 30 * h,
      26 + 30 * h,
      440,
      -_go.flow * .3,
      'w2',
      withA(foam, .5),
      12 + 7 * h,
      t,
    );
    _roll(
      c,
      m,
      694 - 26 * h,
      24 + 26 * h,
      360,
      -_go.flow * .52 - .4,
      'w3',
      withA(m.col('w1'), .7),
      14 + 8 * h,
      t,
    );
    _roll(
      c,
      m,
      762 - 14 * h,
      20 + 18 * h,
      300,
      -_go.flow * .8 - .2,
      'w4',
      withA(m.col('w2'), .7),
      15 + 8 * h,
      t,
    );
    _seals(c, f, m);
    turnSignal(
      c,
      SignalStyle.water,
      const Offset(400, 330),
      -1,
      f.turnLeft,
      t,
      50,
    );
    turnSignal(
      c,
      SignalStyle.water,
      const Offset(880, 330),
      1,
      f.turnRight,
      t,
      50,
    );
  }

  /// The lock screen's print: rays and clouds from a sun at [sun].
  void print(Canvas c, bool n, double t, double dt, Offset sun, double rush) {
    final m = (n ? _night : _day)[RideMode.normal]!;
    _go.flow += (.05 + rush * .4) * dt;
    c.drawRect(
      Offset.zero & layoutSize,
      Paint()..shader = linearV(0, 560, [m.col('s1'), m.col('s2')]),
    );
    c.save();
    c.translate(sun.dx - 640, sun.dy - 330);
    _rays(c, m, rush, t);
    c.restore();
    _clouds(c, m, .2);
  }

  /// Its sea, three rows deep from [y] down.
  void sea(Canvas c, bool n, double t, double y, double swell) {
    final m = (n ? _night : _day)[RideMode.normal]!;
    final cut = withA(m.col('foam'), .35);
    for (final (i, (dy, amp, len, sp, key, foam)) in const [
      (0.0, 16.0, 420.0, .05, 'w1', 13.0),
      (62.0, 20.0, 520.0, -.035, 'w2', 16.0),
      (136.0, 22.0, 460.0, .045, 'w3', 19.0),
    ].indexed) {
      _roll(
        c,
        m,
        y + dy,
        amp * (1 + swell),
        len,
        t * sp + i * .37,
        key,
        cut,
        foam,
        t,
      );
    }
  }

  /// Foam along a line, for the wave that opens the lock.
  void crest(Canvas c, bool n, List<Offset> line, double size, double t) {
    final m = (n ? _night : _day)[RideMode.normal]!;
    _foam(line, size, _i(m.col('foam')), _i(m.col('w1')), t, (s) => 1);
    _discs.flush(c);
  }

  void _rays(Canvas c, Pal m, double sf, double t) {
    final p = Path();
    const o = Offset(640, 330), step = math.pi / 12;
    for (var k = 0; k < 24; k++) {
      final a = k * step + t * .03 + _go.flow * .05;
      p
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + math.cos(a) * 900, o.dy + math.sin(a) * 900)
        ..lineTo(
          o.dx + math.cos(a + step / 2) * 900,
          o.dy + math.sin(a + step / 2) * 900,
        )
        ..close();
    }
    c.drawPath(p, fillOf(withA(m.col('ray'), .16 + .12 * sf)));
  }

  void _clouds(Canvas c, Pal m, [double strong = .6]) {
    final a = Path(), b = Path();
    for (var k = 0; k < 7; k++) {
      final x = wrapD(k * 271 - _go.flow * 38 * (1 + k % 3 * .4), 1780) - 250,
          y = 112.0 + k * 37 % 190;
      a
        ..moveTo(x, y)
        ..lineTo(x + 150, y);
      b
        ..moveTo(x + 40, y + 15)
        ..lineTo(x + 230, y + 15);
    }
    final col = withA(m.col('sun'), strong);
    c.drawPath(a, lineOf(col, 9));
    c.drawPath(b, lineOf(col, 6));
  }

  /// Foam seated along a line: big rounds, then hollows where it is thick.
  void _foam(
    List<Offset> p,
    double size,
    int white,
    int hollow,
    double t,
    double Function(double) fade,
  ) {
    for (var pass = 0; pass < 3; pass++) {
      for (var i = 0; i < p.length; i++) {
        final f = fade(i / (p.length - 1));
        if (pass > 0 && size * f < 25) continue;
        final r =
            size *
            f *
            (.72 +
                .34 * math.sin(i * 2.4 + 1) +
                .12 * math.sin(t * 2 + i * 1.3)) *
            const [1, .52, .27][pass];
        if (r < 1) continue;
        _discs.add(
          p[i].dx + (pass > 0 ? math.sin(i * 4.1) * size * .16 * f : 0),
          p[i].dy + (pass > 0 ? size * .14 * f : 0),
          r,
          pass == 1 ? hollow : white,
        );
      }
    }
  }

  /// The great wave, drawn for the left side; [h] is how far it has risen.
  void _great(Canvas c, Pal m, double h, double t) {
    final cu = .55 + .45 * h, k = Offset(26 * cu, 14 * cu);
    final lip = const Offset(446, 268) + Offset(30 * cu, 26 * cu);
    final back = _through(const [
      Offset(-60, 560),
      Offset(-20, 390),
      Offset(60, 246),
      Offset(172, 158),
      Offset(292, 132),
    ], 10);
    final tip = _through([
      const Offset(292, 132),
      const Offset(372, 150),
      const Offset(430, 206) + k,
      lip,
    ], 9);
    final face = _through([
      lip,
      const Offset(400, 262),
      const Offset(350, 272),
      const Offset(312, 318),
      const Offset(306, 392),
      const Offset(338, 470),
      const Offset(402, 548),
      const Offset(500, 620),
      const Offset(640, 690),
    ], 9);
    c.save();
    c.translate(math.sin(t * .9) * 10, (1 - h) * 330 + math.cos(t * .7) * 8);
    final body = polyPath([
      const Offset(-60, 900),
      ...back,
      ...tip,
      ...face,
      const Offset(640, 900),
    ]);
    c.drawPath(
      body,
      Paint()
        ..shader = linearV(120, 640, [shade(m.col('w3'), 1.1), m.col('w4')]),
    );
    // Bands of water climb the face.
    c.save();
    c.clipPath(body);
    final run = wrapD(t * .12 + _go.flow * .35, 1);
    for (var b = 0; b < 9; b++) {
      final u = (b + run) / 9, line = b % 3 == 2;
      final p = Path();
      for (var i = 0; i < face.length; i += 2) {
        final s = i / face.length, d = 16 + u * 230 * (.35 + s * .9);
        final x = face[i].dx - d * (1 - s * .25),
            y = face[i].dy + d * (.16 + s * .42);
        i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
      }
      c.drawPath(
        p,
        lineOf(
          withA(m.col(const ['w1', 'w2', 'foam'][b % 3]), line ? .85 : .95),
          (line ? 5 : 17) * (1 - u * .35),
        ),
      );
    }
    c.restore();

    final white = _i(m.col('foam')), hollow = _i(m.col('w1'));
    final edge = [...back.skip(8), ...tip], z = .8 + .3 * h;
    _foam(edge, 27 * z, white, hollow, t, (s) => .22 + .95 * math.pow(s, 1.3));
    _foam(
      [
        for (final p in edge.skip((edge.length * .55).ceil()))
          p + const Offset(-10, 17),
      ],
      19 * z,
      white,
      hollow,
      t + 3,
      (s) => .4 + .6 * s,
    );
    // Claws of foam reach from the lip.
    final claws = Path();
    final roots = [
      for (var i = 1; i < tip.length; i += 3) tip[i],
      for (var i = 0; i < 16; i += 4) face[i],
    ];
    for (final (i, p) in roots.indexed) {
      final a = .7 + i * .12 + math.sin(t * 1.6 + i) * .12,
          l = (34 + 22 * math.sin(i * 2.7 + 1) + 18 * h) * (1 - i * .05);
      final x = p.dx + math.cos(a) * l * .86, y = p.dy + math.sin(a) * l * 1.1;
      claws
        ..moveTo(p.dx - 12, p.dy - 6)
        ..quadraticBezierTo(
          p.dx + math.cos(a - .5) * l,
          p.dy + math.sin(a - .9) * l * .7,
          x,
          y,
        )
        ..quadraticBezierTo(
          p.dx + math.cos(a + .3) * l * .4,
          p.dy + math.sin(a + .4) * l * .6,
          p.dx - 9,
          p.dy + 14,
        );
      _discs.add(x, y, 5, white);
    }
    c.drawPath(claws, fillOf(m.col('foam')));
    final show = clampD(h * 1.6 - .2, 0, 1);
    if (show > 0) {
      for (final (a, b, d) in _spray) {
        final u = wrapD(a + t * (.24 + d * .3), 1);
        _discs.add(
          300 + b * 230 + u * 70 * cu,
          120 + d * 120 + u * u * 300,
          2 + d * 5,
          _i(withA(m.col('foam'), (1 - u) * show)),
        );
      }
    }
    _discs.flush(c);
    c.restore();
  }

  /// One row of sea: a swell, the lines cut under it, and foam on its crests.
  void _roll(
    Canvas c,
    Pal m,
    double y,
    double amp,
    double len,
    double ph,
    String key,
    Color cut,
    double foam,
    double t,
  ) {
    double top(double x) {
      final a = (x / len + ph) * 2 * math.pi, b = math.sin(a * 2 + .9);
      return y - amp * (.62 * math.sin(a) + .38 * b * b);
    }

    final ys = [for (var x = -20.0; x <= 1300; x += 20) top(x)];
    final p = Path()..moveTo(-20, 790);
    for (final (i, yy) in ys.indexed) {
      p.lineTo(-20 + i * 20, yy);
    }
    c.drawPath(
      p
        ..lineTo(1300, 790)
        ..close(),
      fillOf(m.col(key)),
    );
    for (var k = 1; k < 4; k++) {
      final l = Path();
      for (final (i, yy) in ys.indexed) {
        final o = yy + k * 24 + k * k * 3;
        i == 0 ? l.moveTo(-20, o) : l.lineTo(-20 + i * 20, o);
      }
      c.drawPath(l, lineOf(withA(cut, cut.a * (.75 - k * .17)), 5));
    }
    final white = _i(m.col('foam')), hollow = _i(m.col(key));
    final first = (-ph).floor() - 1;
    for (var w = first; w < first + (1280 / len).ceil() + 3; w++) {
      final crest = [
        for (var i = 0; i < 12; i++)
          if ((w + .12 + i * .026 - ph) * len case final x)
            Offset(x, top(x) + 2),
      ];
      if (crest.first.dx > 1360 || crest.last.dx < -80) continue;
      _foam(
        crest,
        foam,
        white,
        hollow,
        t,
        (s) => .45 + .75 * math.sin(s * math.pi),
      );
    }
    _discs.flush(c);
  }

  void _sun(Canvas c, RideFrame f, Pal m, LayoutTimes times) {
    const o = Offset(640, 330);
    final rim = m.col('rim'), ink = m.col('ink'), v = _go.v;
    final beat = clampD(_go.sinceTen(times.now) / .9, 0, 1);
    if (beat < 1 && v > 5) {
      c.drawCircle(
        o,
        186 + easeOut(beat) * 90,
        lineOf(withA(m.col('sun'), .8 * (1 - beat)), 9 * (1 - beat)),
      );
    }
    c.drawCircle(o + const Offset(0, 10), 186, fillOf(withA(m.col('w4'), .28)));
    c.drawCircle(o, 184, fillOf(rim));
    c.drawCircle(o, 172, fillOf(m.col('sun')));
    final on = <(Offset, Offset)>[], off = <(Offset, Offset)>[];
    final sweep = startsUp(f, times, 1.2) ? times.bootK(1.2) * 120 : v;
    for (var i = 0; i <= 40; i++) {
      final a = math.pi * (.75 + 1.5 * i / 40),
          d = Offset(math.cos(a), math.sin(a));
      (sweep > .5 && i / 40 <= sweep / 120 ? on : off).add((
        o + d * (i % 5 == 0 ? 146 : 152),
        o + d * 161,
      ));
    }
    strokeLines(c, off, withA(ink, .16), 4.5);
    strokeLines(c, on, rim, 5);
    final s = speedOrState(f);
    _text.cap(c, s, 640, 328, size: s.length > 2 ? 164 : 196, color: ink);
    _text.cap(c, unitWord(f), 640, 432, size: 30, color: ink);
    final pop = times.changed
        ? 1 + .3 * (1 - easeOut(clampD(times.modeT / .5, 0, 1)))
        : 1.0;
    c.save();
    c.translate(640, 217);
    c.scale(pop);
    _text.cap(
      c,
      modeWord(f.mode),
      0,
      0,
      size: 33,
      // A pale rim would vanish on the sun.
      color: rim.computeLuminance() > .4 ? ink : rim,
    );
    c.restore();
  }

  void _seals(Canvas c, RideFrame f, Pal m) {
    final card = m.col('card'), ci = m.col('ci'), rim = m.col('rim');
    var left = 0, right = 0;
    for (final r in readingsOf(f)) {
      final x = r.left ? 56.0 : 1036.0,
          y = const [344.0, 470.0][r.left ? left++ : right++],
          h = r.share == null ? 84.0 : 108.0;
      c.drawRRect(
        rrect(x + 4, y + 6, 176, h, 14),
        fillOf(const Color(0x40000000)),
      );
      c.drawRRect(rrect(x, y, 176, h, 14), fillOf(card));
      c.drawRRect(
        rrect(x + 6, y + 6, 164, h - 12, 9),
        lineOf(withA(ci, .5), 2),
      );
      _text.cap(c, r.value, x + 88, y + 32, size: 30, color: ci);
      _text.cap(c, r.label, x + 88, y + 60, size: 19, color: ci);
      if (r.share case final q?) {
        c.drawRRect(
          rrect(x + 22, y + 79, 132, 11, 5.5),
          fillOf(withA(ci, .22)),
        );
        c.drawRRect(
          rrect(x + 22, y + 79, math.max(11, 132 * q), 11, 5.5),
          fillOf(
            r.low
                ? const Color(0xFFFF5A3A)
                // Sport's rim is as dark as the seal.
                : m.col(rim.computeLuminance() < .05 ? 'ray' : 'rim'),
          ),
        );
      }
    }
  }
}

/// The Normal colours, for the lock screen.
Pal wavePal(bool night) => (night ? _night : _day)[RideMode.normal]!;
