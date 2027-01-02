import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Dragon Gate: a koi circles the speed. The faster the ride, the longer it
/// grows and the harder the water swirls; Sport turns it black and gold, and
/// Hyper turns it into a dragon in a storm, as in the legend of the koi that
/// leaps the Dragon Gate.
///
/// Everything is flat fills and strokes: no blurs and no layers, because the
/// head unit draws this sixty times a second.
Pal _pal(
  int bg,
  int deep,
  int line,
  int disc,
  int tx,
  int out,
  int body,
  int patch,
  int fin,
  int seal,
  int sealTx,
  Map<String, double> n,
) => Pal({
  'bg': Color(0xFF000000 | bg),
  'deep': Color(0xFF000000 | deep),
  'line': Color(0xFF000000 | line),
  'disc': Color(0xFF000000 | disc),
  'tx': Color(0xFF000000 | tx),
  'out': Color(0xFF000000 | out),
  'body': Color(0xFF000000 | body),
  'patch': Color(0xFF000000 | patch),
  'fin': Color(0xFF000000 | fin),
  'seal': Color(0xFF000000 | seal),
  'sealTx': Color(0xFF000000 | sealTx),
}, n);

/// What surrounds the fish in each mode, and how it grows: `len` is its
/// length at rest, `grow` how much each km/h adds, `dragon` how far it has
/// turned.
Map<String, double> _look({
  double lily = 0,
  double wave = 0,
  double leaf = 0,
  double storm = 0,
  double gold = 0,
  double dragon = 0,
  double len = 230,
  required double grow,
}) => {
  'lily': lily,
  'wave': wave,
  'leaf': leaf,
  'storm': storm,
  'gold': gold,
  'dragon': dragon,
  'len': len,
  'grow': grow,
};

final _eco = _look(lily: 1, grow: 4.2),
    _normal = _look(wave: 1, grow: 5.2),
    _sport = _look(leaf: 1, gold: 1, grow: 7),
    _hyper = _look(storm: 1, dragon: 1, len: 300, grow: 11.2),
    _reverse = _look(grow: 4);

final _day = {
  RideMode.eco: _pal(
    0x7CC9AE,
    0x63B597,
    0xD3F2E4,
    0xFFF8E6,
    0x14342B,
    0x14342B, //
    0xFFFDF6,
    0xF0642A,
    0xFFD2AE,
    0xD8431F,
    0xFFF6E2,
    _eco,
  ),
  RideMode.normal: _pal(
    0x86B6EA,
    0x6CA1DC,
    0xDCEBFC,
    0xFFF6E0,
    0x122445,
    0x122445, //
    0xFFFDF8,
    0xDC2B2B,
    0xFFD9D2,
    0xC92424,
    0xFFF6E2,
    _normal,
  ),
  RideMode.sport: _pal(
    0xF58A68,
    0xE8714E,
    0xFFD3BD,
    0xFFF1DA,
    0x3A110B,
    0x3A110B, //
    0x2B2430,
    0xF5B22E,
    0x8B3A44,
    0x3A110B,
    0xFFE9C4,
    _sport,
  ),
  RideMode.hyper: _pal(
    0xA9BCC6,
    0x92A8B4,
    0xE3ECF0,
    0xFFD766,
    0x1B1208,
    0x1B1208, //
    0xE8AA24,
    0xD42A1C,
    0xB81F16,
    0xB81F16,
    0xFFF6E2,
    _hyper,
  ),
  RideMode.reverse: _pal(
    0xE8BD62,
    0xD8A747,
    0xFFF0C8,
    0xFFF6E0,
    0x3A2400,
    0x3A2400, //
    0xFFFAF0,
    0x3B3F46,
    0xFFE5BD,
    0x8A4B00,
    0xFFF6E2,
    _reverse,
  ),
};

final _night = {
  RideMode.eco: _pal(
    0x0D332B,
    0x09261F,
    0x3F8F77,
    0x081A16,
    0xFFF3D8,
    0x04120E, //
    0xFFF3DF,
    0xF0642A,
    0xF2B98C,
    0xD8431F,
    0xFFF6E2,
    _eco,
  ),
  RideMode.normal: _pal(
    0x10264D,
    0x0B1C3B,
    0x4A78BD,
    0x08132A,
    0xF6EFDC,
    0x050C1A, //
    0xF6F0E4,
    0xDC2B2B,
    0xF0BDB4,
    0xC92424,
    0xFFF6E2,
    _normal,
  ),
  RideMode.sport: _pal(
    0x4A130D,
    0x370C08,
    0xB5482F,
    0x240605,
    0xFFE6C2,
    0x150302, //
    0x1D181F,
    0xF5B22E,
    0x9C4030,
    0xF5B22E,
    0x2A0806,
    _sport,
  ),
  RideMode.hyper: _pal(
    0x18222A,
    0x10181E,
    0x536672,
    0x0B1013,
    0xFFD15C,
    0x05080A, //
    0xE0A021,
    0xD42A1C,
    0xB81F16,
    0xB81F16,
    0xFFF0CF,
    _hyper,
  ),
  RideMode.reverse: _pal(
    0x3A2808,
    0x2B1D05,
    0xA07A30,
    0x1B1202,
    0xFFE6AE,
    0x120C02, //
    0xF3EAD8,
    0x6B7078,
    0xE0C08A,
    0xB8690C,
    0xFFF6E2,
    _reverse,
  ),
};

/// The trunk and Android Auto keys take the same paper and ink.
({Color paper, Color ink, Color seal, Color sealInk}) dragonInk(
  RideMode mode,
  bool night,
) {
  final p = (night ? _night : _day)[mode]!;
  return (
    paper: p.col('disc'),
    ink: p.col('tx'),
    seal: p.col('seal'),
    sealInk: p.col('sealTx'),
  );
}

class _Swirl {
  const _Swirl(this.r, this.a, this.l, this.s, this.bucket);
  final double r, a, l, s;
  final int bucket;
}

class _Leaf {
  const _Leaf(this.r, this.a, this.s, this.size, this.p);
  final double r, a, s, size, p;
}

/// One point along the creature: where it is, which way it heads, and its
/// outward side.
class _Joint {
  _Joint(this.x, this.y, this.u);
  final double x, y, u;
  double tx = 1, ty = 0, half = 0;
  double get nx => ty;
  double get ny => -tx;
  Offset at(double k) => Offset(x + nx * half * k, y + ny * half * k);
}

class DragonArt extends LayoutArt {
  DragonArt() {
    final r = math.Random(7);
    for (var i = 0; i < 66; i++) {
      _swirls.add(
        _Swirl(
          200 + math.pow(r.nextDouble(), .8) * 560,
          r.nextDouble() * 2 * math.pi,
          .05 + r.nextDouble() * .16,
          .7 + r.nextDouble() * .6,
          i % 3,
        ),
      );
    }
    for (var i = 0; i < 24; i++) {
      _leaves.add(
        _Leaf(
          320 + r.nextDouble() * 330,
          r.nextDouble() * 2 * math.pi,
          .6 + r.nextDouble() * .8,
          12 + r.nextDouble() * 16,
          r.nextDouble() * 2 * math.pi,
        ),
      );
    }
  }

  static const _cx = 640.0,
      _cy = 392.0,
      _rx = 348.0,
      _ry = 230.0,
      _disc = 167.0;
  static const _pads = [
    (128.0, 262.0, 64.0),
    (70.0, 700.0, 70.0),
    (270.0, 668.0, 46.0),
    (1010.0, 690.0, 60.0),
    (1176.0, 372.0, 40.0),
    (318.0, 140.0, 32.0),
    (960.0, 150.0, 34.0),
  ];

  final _swirls = <_Swirl>[];
  final _leaves = <_Leaf>[];
  double _v = -1, _ang = -1.2, _swim = 0, _flow = 0;
  int _tens = 0;
  double _tensAt = -9;

  static final _maple = () {
    const h = [
      (0.0, -1.0), (.17, -.62), (.42, -.74), (.36, -.3), (.78, -.48), //
      (.72, -.26), (.96, -.1), (.5, .18), (.56, .38), (.07, .3), (.05, .9),
    ];
    return polyPath([
      for (final (x, y) in h) Offset(x, y),
      for (final (x, y) in h.skip(1).toList().reversed) Offset(-x, y),
    ]);
  }();

  static final _puffs = () {
    final p = Path();
    for (final (x, y, r) in _cloud) {
      p.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    }
    return p;
  }();
  static final _curls = () {
    final p = Path();
    for (final (x, y, r) in _cloud) {
      for (var k = 0; k < 22; k++) {
        final q = k * .42, rr = r * .74 * (1 - k / 25);
        final o = Offset(x + math.cos(q) * rr, y + math.sin(q) * rr);
        k == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
    }
    return p;
  }();
  static const _cloud = [
    (-70.0, 10.0, 40.0),
    (-20.0, -18.0, 54.0),
    (44.0, -6.0, 46.0),
    (96.0, 16.0, 32.0),
  ];

  static Paint _fill(Color c) => Paint()..color = c;
  static Paint _line(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = w
    ..color = c;

  void _seg(Canvas c, List<Offset> pts, Paint p) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final o in pts.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    c.drawPath(path, p);
  }

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final m = blendMode(n ? _night : _day, times);
    if (_v < 0) _v = f.speed;
    _v = lerpD(_v, f.speed, math.min(1, dt * 5));
    final v = _v, t = times.now, dir = f.reverse ? -1 : 1;
    final sf = clampD(v / 100, 0, 1);
    final boot = easeOut(times.bootK(1.8));
    _flow += dir * (.12 + v * .016) * dt;
    _ang += (f.reverse ? -(.05 + v * .05) : .14 + v * .0165) * dt;
    _swim += (2.2 + v * .085) * dt;
    if (f.speed ~/ 10 != _tens) {
      _tens = f.speed ~/ 10;
      _tensAt = t;
    }

    _water(c, m, v, sf, t);
    _scenery(c, m, v, t, n);
    _moon(c, f, times, m, t, boot, n);
    _creature(c, m, v, boot);
    _slips(c, f, m, boot);
    turnSignal(
      c,
      SignalStyle.fish,
      const Offset(206, 392),
      -1,
      f.turnLeft,
      t,
      46,
    );
    turnSignal(
      c,
      SignalStyle.fish,
      const Offset(1074, 392),
      1,
      f.turnRight,
      t,
      46,
    );
  }

  void _water(Canvas c, Pal m, double v, double sf, double t) {
    c.drawRect(Offset.zero & layoutSize, _fill(m.col('bg')));
    c.save();
    c.translate(_cx, _cy);
    c.scale(1.28, 1);
    // The whirlpool's arms wind tighter and wider with speed.
    final arms = Path();
    for (var k = 0; k < 4; k++) {
      final o = _flow * 1.3 + k * math.pi / 2, wide = .22 + .5 * sf;
      final a = <Offset>[], b = <Offset>[];
      for (var i = 0; i <= 26; i++) {
        final u = i / 26, r = 160 * math.exp(u * 1.8);
        final th = o - u * lerpD(1.1, 2.7, sf), w = wide * (.5 + u * .6);
        a.add(Offset(math.cos(th) * r, math.sin(th) * r));
        b.add(Offset(math.cos(th - w) * r, math.sin(th - w) * r));
      }
      arms.addPolygon([...a, ...b.reversed], true);
    }
    c.drawPath(arms, _fill(m.col('deep')));
    final buckets = [Path(), Path(), Path()];
    for (final s in _swirls) {
      final l = s.l * (1 + sf * 5), a = s.a + _flow * s.s * 430 / s.r;
      buckets[s.bucket].addArc(
        Rect.fromCircle(center: Offset.zero, radius: s.r),
        a - l,
        l,
      );
    }
    const widths = [2.4, 4.0, 6.0], alphas = [.55, .7, .85];
    for (var i = 0; i < 3; i++) {
      c.drawPath(
        buckets[i],
        _line(withA(m.col('line'), alphas[i]), widths[i] * (1 - .35 * sf)),
      );
    }
    c.restore();
  }

  /// The lock screen's pond: the whirlpool around [at], a fish (or, by
  /// [gold], a dragon) circling in it. [rush] is how fast all of it turns.
  void pond(
    Canvas c,
    bool n,
    double t,
    double dt, {
    required Offset at,
    required double scale,
    required double rush,
    double gold = 0,
    bool water = true,
    bool fish = true,
  }) {
    final pals = n ? _night : _day;
    final m = Pal.blend(
      pals[RideMode.normal]!,
      pals[RideMode.hyper]!,
      gold,
    );
    _v = rush * 30;
    _flow += (.1 + rush * .5) * dt;
    _ang += (.32 + rush * 1.5) * dt;
    _swim += (2.6 + rush * 4) * dt;
    if (water) c.drawRect(Offset.zero & layoutSize, _fill(m.col('bg')));
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(scale);
    c.translate(-_cx, -_cy);
    if (water) {
      _water(c, m, _v, clampD(rush * .4, 0, 1), t);
      // Still water in the middle, so the arms rise out of it.
      const o = Offset(_cx, _cy);
      c.drawCircle(
        o,
        330,
        Paint()
          ..shader = ui.Gradient.radial(
            o,
            330,
            [m.col('bg'), m.col('bg'), withA(m.col('bg'), 0)],
            const [0, .56, 1],
          ),
      );
    }
    if (fish) _creature(c, m, _v, 1);
    c.restore();
  }

  void _scenery(Canvas c, Pal m, double v, double t, bool n) {
    final lily = m.num('lily'),
        wave = m.num('wave'),
        leaf = m.num('leaf'),
        storm = m.num('storm');
    if (lily > .02) _lilies(c, easeBack(lily), t, n);
    if (wave > .02) {
      // Rows of scalloped waves rise from the bottom edge.
      final foam = n ? const Color(0xFFB9CBE6) : const Color(0xFFFFFFFF),
          blue = n ? const Color(0xFF1B3C74) : const Color(0xFF2F6BC4),
          pale = n ? const Color(0xFF35609F) : const Color(0xFF7FB2EE);
      for (var row = 0; row < 3; row++) {
        final sizes = [58.0, 48.0, 37.0, 27.0, 15.0],
            cols = [foam, blue, foam, pale, foam];
        for (var i = -1; i < 13; i++) {
          final slide = (_flow * 46 * (1 + row * .4)) % 112;
          final o = Offset(
            i * 112 + (row.isOdd ? 56 : 0) + slide,
            702 +
                (1 - wave) * 150 +
                row * 36 +
                math.sin(t * 1.2 + i * .7 + row) * 6,
          );
          for (var k = 0; k < 5; k++) {
            c.drawCircle(o, sizes[k], _fill(cols[k]));
          }
        }
      }
    }
    if (leaf > .03) {
      final a = Path(), b = Path();
      for (var i = 0; i < _leaves.length; i++) {
        final q = _leaves[i], th = q.a + _flow * q.s * 1.5;
        final z = q.size * leaf, r = t * q.s * 1.4 + q.p;
        final cs = math.cos(r) * z, sn = math.sin(r) * z;
        (i % 3 == 0 ? b : a).addPath(
          _maple,
          Offset.zero,
          matrix4:
              (Matrix4.identity()
                    ..setEntry(0, 0, cs)
                    ..setEntry(0, 1, -sn)
                    ..setEntry(1, 0, sn)
                    ..setEntry(1, 1, cs)
                    ..setEntry(0, 3, _cx + math.cos(th) * q.r * 1.28)
                    ..setEntry(1, 3, _cy + math.sin(th) * q.r))
                  .storage,
        );
      }
      c.drawPath(
        a,
        _fill(n ? const Color(0xFFE09A2C) : const Color(0xFFFFD25E)),
      );
      c.drawPath(
        b,
        _fill(n ? const Color(0xFFB23A22) : const Color(0xFF7A1D14)),
      );
    }
    if (storm > .02) {
      final rain = <(Offset, Offset)>[];
      for (var i = 0; i < 44; i++) {
        final x = (i * 173 - t * 260) % 1400,
            y = (i * 331 + t * 1150) % 820 - 20;
        rain.add((Offset(x, y), Offset(x - 14, y + 44)));
      }
      strokeLines(c, rain, withA(m.col('line'), .7 * storm), 2);
      for (final (i, x) in const [(0, 330.0), (1, 960.0)]) {
        // A bolt every few seconds. The sky itself never flashes.
        if ((t * .3 + i * .5) % 1 < .07) {
          c.drawPath(
            polyPath([
              for (final (a, b) in const [
                (0.0, 0.0), (34.0, 0.0), (14.0, 120.0), (44.0, 112.0), //
                (-6.0, 300.0), (4.0, 170.0), (-26.0, 180.0),
              ])
                Offset(x + a, 90 + b),
            ]),
            _fill(n ? const Color(0xFFFFE9A8) : const Color(0xFFFFF8DC)),
          );
        }
      }
      final away = (1 - storm) * 260, bob = math.sin(t * .6) * 10;
      final puff = n ? const Color(0xFF5B6E7A) : const Color(0xFFF7FAFA),
          curl = n ? const Color(0xFF26343E) : const Color(0xFF7D95A1);
      for (final (x, y, z) in [
        (110 - away, 300 + bob, 1.1),
        (1170 + away, 384 - bob, -1.0),
        (90 - away, 722 - bob, 1.2),
        (1190 + away, 722 + bob, -1.15),
      ]) {
        c.save();
        c.translate(x, y);
        c.scale(z, z.abs());
        c.drawPath(_puffs, _fill(puff));
        c.drawPath(_curls, _line(curl, 5));
        c.restore();
      }
    }
  }

  void _lilies(Canvas c, double grow, double t, bool n) {
    final a = n ? const Color(0xFF2B6B3C) : const Color(0xFF6BBF5A),
        b = n ? const Color(0xFF235A33) : const Color(0xFF55A849),
        rib = _line(n ? const Color(0xFF123A1E) : const Color(0xFF2F7A3A), 2.4);
    for (var i = 0; i < _pads.length; i++) {
      final (x, y, r) = _pads[i];
      final z = r * grow;
      c.save();
      c.translate(
        x + math.sin(t * .5 + i) * 9,
        y + math.cos(t * .4 + i * 2) * 7,
      );
      c.rotate(i * 1.3 + math.sin(t * .3 + i) * .12 + _flow * .12);
      c.drawCircle(const Offset(7, 10), z, _fill(const Color(0x38062A20)));
      final pad = Path()
        ..moveTo(0, 0)
        ..arcTo(
          Rect.fromCircle(center: Offset.zero, radius: z),
          .28,
          2 * math.pi - .38,
          false,
        )
        ..close();
      c.drawPath(pad, _fill(i.isOdd ? a : b));
      for (var k = 1; k < 8; k++) {
        pad.moveTo(0, 0);
        pad.lineTo(math.cos(k * .8) * z * .82, math.sin(k * .8) * z * .82);
      }
      c.drawPath(pad, rib);
      if (i % 3 == 0) {
        final edge = _line(const Color(0xFFD6698A), 1.5);
        for (var k = 0; k < 8; k++) {
          c.save();
          c.rotate(k * math.pi / 4);
          final petal = Rect.fromCenter(
            center: Offset(z * .3, 0),
            width: z * .64,
            height: z * .28,
          );
          c.drawOval(
            petal,
            _fill(
              k.isOdd
                  ? (n ? const Color(0xFFE9A3B8) : const Color(0xFFFFD0DC))
                  : (n ? const Color(0xFFF3CBD6) : const Color(0xFFFFF0F3)),
            ),
          );
          c.drawOval(petal, edge);
          c.restore();
        }
        c.drawCircle(Offset.zero, z * .15, _fill(const Color(0xFFF7C33C)));
      }
      c.restore();
    }
  }

  /// The calm disc that holds the number, with the speed ticking round it.
  void _moon(
    Canvas c,
    RideFrame f,
    LayoutTimes times,
    Pal m,
    double t,
    double boot,
    bool n,
  ) {
    final tx = m.col('tx'), seal = m.col('seal'), disc = m.col('disc');
    const ctr = Offset(_cx, _cy);
    // A ripple leaves the disc at every ten, and at a mode change.
    for (final (at, reach) in [(_tensAt, 70.0), (times.modeAt, 130.0)]) {
      final k = clampD((t - at) / .9, 0, 1);
      if (k > 0 && k < 1 && at > 0) {
        c.drawCircle(
          ctr,
          _disc + easeOut(k) * reach,
          _line(withA(n ? m.col('line') : disc, .85 * (1 - k)), 8 * (1 - k)),
        );
      }
    }
    c.save();
    c.translate(_cx, _cy);
    c.scale(lerpD(.6, 1, boot));
    c.drawCircle(
      const Offset(6, 10),
      _disc + 2,
      _fill(withA(m.col('out'), .28)),
    );
    c.drawCircle(Offset.zero, _disc, _fill(disc));
    c.drawCircle(Offset.zero, _disc - 3, _line(n ? m.col('line') : tx, 3));
    final on = <(Offset, Offset)>[], off = <(Offset, Offset)>[];
    for (var i = 0; i <= 60; i++) {
      final a = .75 * math.pi + 1.5 * math.pi * i / 60,
          r0 = i % 5 == 0 ? 137 : 143;
      final d = Offset(math.cos(a), math.sin(a));
      (i * 2 <= _v + .01 && _v > .5 ? on : off).add((
        d * r0.toDouble(),
        d * 152,
      ));
    }
    strokeLines(c, off, withA(tx, .2), 2.6);
    strokeLines(
      c,
      on,
      n && seal.computeLuminance() < .2 ? m.col('patch') : seal,
      5,
    );
    final s = speedOrState(f);
    capText(
      c,
      s,
      0,
      4,
      size: s.length > 2 ? 176 : 210,
      color: tx,
      family: headingFont,
      narrow: true,
    );
    capText(
      c,
      f.reverse
          ? '${f.speed.round()} km/h'
          : f.hillHold
          ? 'Hill hold'
          : f.parked && f.speed == 0
          ? 'Parked'
          : 'km/h',
      0,
      107,
      size: 25,
      color: withA(tx, .82),
      family: labelFont,
      weight: FontWeight.w600,
    );
    final pop = 1 + .3 * (1 - easeOut(clampD(times.modeT / .5, 0, 1)));
    c.translate(0, -108);
    c.scale(pop);
    final w =
        textWidth(f.modeLabel, size: 25, family: headingFont, spacing: .5) + 34;
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: 38),
        const Radius.circular(6),
      ),
      _fill(seal),
    );
    capText(
      c,
      f.modeLabel,
      1,
      0,
      size: 25,
      color: m.col('sealTx'),
      family: headingFont,
      spacing: .5,
    );
    c.restore();
  }

  void _slips(Canvas c, RideFrame f, Pal m, double boot) {
    final tx = m.col('tx'), paper = m.col('disc');
    final cells = [
      (56.0, 452.0, f.batteryKnown ? '${f.battery}%' : '--', 'Battery'),
      (56.0, 544.0, f.rangeKnown ? '${f.range} km' : '--', 'Range'),
      (
        1060.0,
        452.0,
        '${f.powerKw < -.05 ? '−' : ''}${f.powerKw.abs().toStringAsFixed(1)} kW',
        f.regen ? 'Regen' : 'Power',
      ),
      (1060.0, 544.0, '${f.tripKm.toStringAsFixed(1)} km', 'Trip'),
    ];
    for (final (x, y, big, small) in cells) {
      final dx = (x < 640 ? -1 : 1) * (1 - boot) * 240;
      final r = Rect.fromLTWH(x + dx, y, 164, 78);
      c.drawRect(r.shift(const Offset(4, 5)), _fill(withA(m.col('out'), .3)));
      c.drawRect(r, _fill(paper));
      c.drawRect(r.deflate(5), _line(withA(tx, .75), 2));
      capText(
        c,
        big,
        r.center.dx,
        y + 30,
        size: 28,
        color: tx,
        family: headingFont,
      );
      drawText(
        c,
        small,
        r.center.dx,
        y + 58,
        size: 18,
        family: labelFont,
        weight: FontWeight.w600,
        color: withA(tx, .8),
        align: TextAlign.center,
        middle: true,
      );
    }
  }

  List<_Joint> _spine(double len) {
    const count = 56;
    final ds = len / count, out = <_Joint>[];
    var th = _ang;
    for (var i = 0; i <= count; i++) {
      final u = i / count, sway = (5 + 22 * u) * (1 + _v * .002);
      final w =
          sway * math.sin(u * len / 74 - _swim * 1.6) +
          9 * math.sin(th * 3 + _swim * .1);
      final cs = math.cos(th), sn = math.sin(th);
      out.add(_Joint(_cx + (_rx + w) * cs, _cy + (_ry + w) * sn, u));
      th -= ds / math.sqrt(_rx * _rx * sn * sn + _ry * _ry * cs * cs);
    }
    for (var i = 0; i <= count; i++) {
      final a = out[math.max(0, i - 1)], b = out[math.min(count, i + 1)];
      final dx = a.x - b.x, dy = a.y - b.y, d = math.sqrt(dx * dx + dy * dy);
      if (d > 0) {
        out[i]
          ..tx = dx / d
          ..ty = dy / d;
      }
    }
    return out;
  }

  /// Draws [paint] in [j]'s own frame: x forward, y to its right.
  void _at(Canvas c, _Joint j, void Function() paint) {
    c.save();
    c.transform(
      (Matrix4.identity()
            ..setEntry(0, 0, j.tx)
            ..setEntry(1, 0, j.ty)
            ..setEntry(0, 1, -j.ty)
            ..setEntry(1, 1, j.tx)
            ..setEntry(0, 3, j.x)
            ..setEntry(1, 3, j.y))
          .storage,
    );
    paint();
    c.restore();
  }

  void _creature(Canvas c, Pal m, double v, double boot) {
    final dw = m.num('dragon'), gold = m.num('gold');
    final len = (m.num('len') + v * m.num('grow')) * lerpD(.35, 1, boot);
    final p = _spine(len), last = p.length - 1;
    final thick = lerpD(lerpD(44, 40, gold), 35, dw) * lerpD(.6, 1, boot);
    for (final j in p) {
      final u = j.u;
      final koi = math.max(
        math
            .pow(math.max(0, math.sin(math.pi * math.pow(u, .58))), .8)
            .toDouble(),
        u > .5 ? .17 : 0.0,
      );
      final dragon = u < .22
          ? lerpD(.62, 1, u / .22)
          : lerpD(1, .14, math.pow((u - .22) / .78, 1.3).toDouble());
      j.half = thick * lerpD(koi, dragon, dw);
    }
    List<Offset> band(
      int i0,
      int i1,
      double Function(int) a,
      double Function(int) b,
    ) => [
      for (var i = i0; i <= i1; i++) p[i].at(a(i)),
      for (var i = i1; i >= i0; i--) p[i].at(b(i)),
    ];
    int ix(double u) => (u * last).round();

    final out = m.col('out'),
        body = m.col('body'),
        patch = m.col('patch'),
        fin = m.col('fin');
    final edge = _line(out, 2.5);
    final shape = polyPath(band(0, last, (_) => 1, (_) => -1));
    c.drawPath(shape.shift(const Offset(14, 22)), _fill(withA(out, .28)));

    // Tail.
    _at(c, p[last], () {
      final sw = math.sin(_swim * 1.6 - len / 74 - 1) * 18;
      final l = lerpD(96, 120, dw) + v * .35;
      final rays = Path();
      for (final s in const [-1.0, 1.0]) {
        final lobe = Path()
          ..moveTo(8, 0)
          ..cubicTo(
            -l * .3,
            s * 6,
            -l * .55,
            s * 52 + sw,
            -l,
            s * lerpD(44, 22, dw) + sw * 1.5,
          )
          ..cubicTo(
            -l * .72,
            s * 22 + sw,
            -l * .6,
            s * 8 + sw,
            -l * .42,
            sw * .4,
          )
          ..close();
        c.drawPath(lobe, _fill(fin));
        c.drawPath(lobe, edge);
        for (final k in const [.35, .7]) {
          rays
            ..moveTo(-8, 0)
            ..quadraticBezierTo(
              -l * .4,
              s * 28 * k + sw * .6,
              -l * .82,
              s * 38 * k + sw * 1.3,
            );
        }
      }
      c.drawPath(rays, _line(withA(out, .35), 1.6));
    });

    // Fins, which give way to legs as it turns into a dragon.
    for (final (u, z) in const [(.2, 1.0), (.56, .62)]) {
      final j = p[ix(u)];
      _at(c, j, () {
        for (final s in const [-1.0, 1.0]) {
          final flap = math.sin(_swim * 1.1 + (s > 0 ? .5 : 0) + u * 6) * .28;
          if (dw < .97) {
            c.save();
            c.translate(0, s * j.half * .72);
            c.scale(1 - dw, s * (1 - dw));
            c.rotate(.45 + flap);
            final q = 88 * z;
            final wing = Path()
              ..moveTo(16 * z, 0)
              ..cubicTo(14 * z, q * .6, -q * .3, q * 1.05, -q * .72, q * .86)
              ..cubicTo(-q * .5, q * .5, -q * .35, q * .2, -20 * z, 0)
              ..close();
            c.drawPath(wing, _fill(fin));
            c.drawPath(wing, edge);
            final rays = <(Offset, Offset)>[
              for (final k in const [.3, .6, .85])
                (
                  const Offset(0, 4),
                  Offset(lerpD(6, -q * .6, k), q * lerpD(.62, .84, k)),
                ),
            ];
            strokeLines(c, rays, withA(out, .35), 1.6);
            c.restore();
          }
          if (dw > .03) {
            c.save();
            c.translate(0, s * j.half * .7);
            c.scale(dw, s * dw);
            c.rotate(flap * 1.2);
            const leg = [Offset.zero, Offset(18, 26), Offset(-4, 50)];
            _seg(c, leg, _line(out, 21));
            _seg(c, leg, _line(body, 15));
            final claws = [
              for (final a in const [-.5, .15, .8, 1.5])
                (
                  const Offset(-4, 50),
                  Offset(-4 + math.cos(a) * 24, 50 + math.sin(a) * 22),
                ),
            ];
            strokeLines(c, claws, out, 6);
            strokeLines(c, claws, const Color(0xFFFFF3CF), 2.5);
            c.restore();
          }
        }
      });
    }

    // The dragon's ridge.
    if (dw > .03) {
      final ridge = Path();
      for (var i = 5; i < last; i++) {
        final j = p[i], a = j.at(.75), b = p[i - 1].at(.75);
        final h = (24 - 13 * j.u) * dw + j.half * .3,
            back = 15 + math.sin(_swim * 2 - i * .7) * 4;
        ridge.addPolygon([
          b,
          Offset(
            (a.dx + b.dx) / 2 + j.nx * h - j.tx * back,
            (a.dy + b.dy) / 2 + j.ny * h - j.ty * back,
          ),
          a,
        ], true);
      }
      c.drawPath(ridge, _fill(patch));
      c.drawPath(ridge, _line(out, 2));
    }

    c.drawPath(shape, _fill(body));
    if (dw > .03) {
      // Belly plates.
      c.drawPath(
        polyPath(band(3, last, (_) => -1, (_) => -.42)),
        _fill(withA(const Color(0xFFFFF0C8), dw * .95)),
      );
      strokeLines(
        c,
        [for (var i = 4; i < last; i++) (p[i].at(-1), p[i].at(-.42))],
        withA(out, .5 * dw),
        2,
      );
    }
    if (dw < .97) {
      final spots = Path();
      for (final (a, b, o, z) in const [
        (.05, .24, .1, .86),
        (.33, .55, -.3, .72),
        (.64, .86, .25, .7),
      ]) {
        final i0 = ix(a), i1 = ix(b);
        double r(int i) {
          final q = (i - (i0 + i1) / 2) / ((i1 - i0) / 2);
          return math.sqrt(math.max(0, 1 - q * q)) * z;
        }

        spots.addPolygon(
          band(
            i0,
            i1,
            (i) => clampD(o + r(i) * (1 + .16 * math.sin(i * 1.9)), -1, 1),
            (i) => clampD(o - r(i) * (1 + .16 * math.cos(i * 1.4)), -1, 1),
          ),
          true,
        );
      }
      c.drawPath(spots, _fill(withA(patch, 1 - dw)));
    }
    final scales = Path();
    for (var i = ix(.16); i < last - 3; i++) {
      for (final k in i.isOdd ? const [-.25, .25, .7] : const [0.0, .48]) {
        if (dw > .5 && k < -.2) continue;
        final j = p[i];
        scales.addArc(
          Rect.fromCircle(center: j.at(k), radius: math.max(3, j.half * .27)),
          math.atan2(j.ty, j.tx) + math.pi * .6,
          math.pi * .8,
        );
      }
    }
    c.drawPath(
      scales,
      _line(gold > .5 ? withA(patch, .55) : withA(out, .2 + .25 * dw), 1.8)
        ..strokeCap = StrokeCap.butt,
    );
    c.drawPath(shape, _line(out, 3.2));
    if (dw < .97) {
      final i0 = ix(.3), i1 = ix(.6);
      final dorsal = polyPath(
        band(
          i0,
          i1,
          (i) =>
              .34 * math.sin(math.pi * (i - i0) / (i1 - i0)) +
              .12 * math.sin(_swim * 1.5 - i * .5),
          (_) => -.08,
        ),
      );
      c.drawPath(dorsal, _fill(withA(fin, 1 - dw)));
      c.drawPath(dorsal, _line(withA(out, 1 - dw), 2.2));
    }
    _at(c, p[1], () {
      if (dw < .97) _koiFace(c, out, gold, 1 - dw);
      if (dw > .03) _dragonHead(c, m, v, dw);
    });
  }

  Path _whisker(double len, double s, double x, double y) {
    final p = Path();
    for (var k = 0; k <= 14; k++) {
      final q = k / 14;
      final o = Offset(
        x - len * q + math.sin(q * math.pi) * 34,
        s *
            (y +
                q * 34 +
                math.sin(q * 7 - _swim * 1.7) * 13 * q +
                math.sin(q * math.pi) * 26),
      );
      k == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p;
  }

  void _koiFace(Canvas c, Color out, double gold, double a) {
    for (final s in const [-1.0, 1.0]) {
      c.drawCircle(
        Offset(-14, s * 21),
        7,
        _fill(withA(const Color(0xFFFFFFFF), a)),
      );
      c.drawCircle(
        Offset(-13, s * 22),
        5,
        _fill(withA(const Color(0xFF14100C), a)),
      );
      c.drawPath(
        gold > .05
            ? _whisker(40 + 110 * gold, s, 6, 8)
            : (Path()
                ..moveTo(5, s * 9)
                ..quadraticBezierTo(20, s * 17, 12, s * 27)),
        _line(withA(out, a), 3),
      );
    }
  }

  void _dragonHead(Canvas c, Pal m, double v, double dw) {
    final out = m.col('out'),
        body = m.col('body'),
        patch = m.col('patch'),
        fin = m.col('fin');
    const bone = Color(0xFFFFF3CF);
    final edge = _line(out, 2.6);
    c.save();
    c.scale(1.22 * dw);
    for (final s in const [-1.0, 1.0]) {
      for (var k = 0; k < 6; k++) {
        final l = 62 + k * 7 + math.sin(_swim * 2 + k) * 7, y = s * (6 + k * 7);
        final lock = Path()
          ..moveTo(10, y * .7)
          ..quadraticBezierTo(
            -l * .5,
            y * 1.7,
            -l,
            y * 1.55 + math.sin(_swim * 1.8 + k) * 6,
          )
          ..quadraticBezierTo(-l * .45, y * .7, 0, y * .3)
          ..close();
        c.drawPath(lock, _fill(k.isOdd ? fin : patch));
        c.drawPath(lock, edge);
      }
    }
    final horns = Path(), whiskers = Path();
    for (final s in const [-1.0, 1.0]) {
      horns
        ..moveTo(6, s * 17)
        ..quadraticBezierTo(-26, s * 30, -64, s * 46)
        ..moveTo(-28, s * 31)
        ..quadraticBezierTo(-36, s * 46, -34, s * 58);
      whiskers.addPath(_whisker(210 + v * .6, s, 72, 13), Offset.zero);
    }
    c.drawPath(horns, _line(out, 13));
    c.drawPath(horns, _line(bone, 7.5));
    c.drawPath(whiskers, _line(out, 5));
    c.drawPath(whiskers, _line(bone, 2.4));
    final head = Path()
      ..moveTo(-10, -22)
      ..cubicTo(4, -38, 26, -32, 34, -20)
      ..cubicTo(48, -15, 54, -22, 70, -19)
      ..cubicTo(88, -14, 88, 14, 70, 19)
      ..cubicTo(54, 22, 48, 15, 34, 20)
      ..cubicTo(26, 32, 4, 38, -10, 22)
      ..close();
    c.drawPath(head, _fill(body));
    c.drawPath(head, _line(out, 3));
    for (final s in const [-1.0, 1.0]) {
      c.drawCircle(Offset(74, s * 9), 3.6, _fill(out));
      final eye = Rect.fromCenter(
        center: Offset(24, s * 19),
        width: 18,
        height: 13,
      );
      c.drawOval(eye, _fill(const Color(0xFFFFFBE8)));
      c.drawOval(eye, _line(out, 3));
      c.drawCircle(Offset(27, s * 19.5), 3.6, _fill(const Color(0xFF14100C)));
      final brow = Path()
        ..moveTo(36, s * 12)
        ..quadraticBezierTo(18, s * 8, 2, s * 20)
        ..quadraticBezierTo(16, s * 16, 36, s * 12);
      c.drawPath(brow, _fill(patch));
      c.drawPath(brow, _line(out, 3));
    }
    c.drawLine(const Offset(64, 0), const Offset(38, 0), _line(out, 3));
    c.restore();
  }
}

/// The Normal colours, for the lock screen.
Pal dragonPal(bool night) => (night ? _night : _day)[RideMode.normal]!;
