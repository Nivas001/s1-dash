import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'theme_base.dart';
import 'turn_signals.dart';

/// Black Hole: the speed sits in the dark heart of a black hole while a disc
/// of hot gas races round it, bent over the top by the hole's gravity. Stars
/// streak past and curve around it; rocks fall in. Every mode is its own set
/// of colours — green calm, a golden sunset, fire on teal, rainbow neon, and
/// a silver disc that turns back in reverse.
const _keys = 's1 s2 s3 neb star d1 d2 d3 num core card ci gd ac';

final _day = {
  RideMode.eco: hexPal(
    _keys,
    '03120c 0a2a1c 144c30 2c7c48 e4ffd8 f8ffc8 8ce04c 128a50 f2ffd4 010604 0f3020 e4f8cc 0a2016 ffd84a',
  ),
  RideMode.normal: hexPal(
    _keys,
    '120608 34101c 6c2420 a8482c ffe8c4 fff4c0 ff9c30 b0341c fff0cc 050202 361418 ffe6c0 1c0a0c ff5a78',
  ),
  RideMode.sport: hexPal(
    _keys,
    '010f12 05302f 0b5250 b0441c e8fff4 fff4b0 ff6418 d81030 fff0d4 040001 07282c ffe6c8 031618 ffe03a',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '05021c 180a56 341090 c02c9c ffffff f4ffc8 22e2ff ff2cc4 ffffff 010008 1c0c58 f0e8ff 0a0430 a4ff40',
  ),
  RideMode.reverse: hexPal(
    _keys,
    '0c0b0a 25231f 48443c 706858 fffaec fffcf0 d0bc94 5c564a fff8e8 030302 2a2722 f4ecdc 181613 8cc4b8',
  ),
};
final _night = {
  RideMode.eco: hexPal(
    _keys,
    '02100a 081e14 0f3824 1f5c38 c8f0b8 e0f0b0 6cb83c 0e6c3e d8f0c0 010402 0b2416 c8e0b0 081810 e0bc3c',
  ),
  RideMode.normal: hexPal(
    _keys,
    '0c0406 240a12 4c1814 7c321e f0d4ac e8d8a8 d87c24 882614 f0d8b4 030101 260e10 e0cca8 140608 e04a64',
  ),
  RideMode.sport: hexPal(
    _keys,
    '010a0c 042020 083838 822f14 d8f0e4 e8dc98 e04c10 b00c24 e0d4bc 020001 051c1e e0ccae 02100f e0c230',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '040216 100840 24105c 8c2070 e8e8f0 d8e8b0 1cb8d8 d81ca0 f0e8ff 010006 140a40 d8d0e8 070320 84d030',
  ),
  RideMode.reverse: hexPal(
    _keys,
    '080806 1a1814 332f28 50483c d8d0bc e0dcc8 a89470 403a30 d8ccb8 020201 1c1a14 d0c8b0 100e0a 6c9c90',
  ),
};

const _hx = 640.0, _hy = 354.0, _hr = 184.0, _th = 166.0, _tl = .25;
const _rn = 46, _ri = 201.0, _ro = 560.0, _sm = 128;

/// Where a point behind the hole appears, lensed over the top.
Offset _lens(double dx, double dy, double k) {
  final b = math.sqrt(dx * dx + dy * dy).clamp(1e-6, double.infinity);
  final b2 = (b + math.sqrt(b * b + 4 * _th * _th * k)) / 2;
  final n = b2 / b;
  return Offset(_hx + dx * n, _hy + dy * n);
}

/// Each ring of the accretion disc, already bent, worked out once.
/// The look the host's own keys take over this layout.
({Color card, Color ink, Color lit, Color litInk}) holeInk(
  RideMode mode,
  bool night,
) {
  final p = (night ? _night : _day)[mode]!;
  final lit = p.col('ac');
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

class _Ring {
  _Ring(this.r, this.q, this.p);
  final double r, q;
  final List<Offset> p;
}

final List<_Ring> _rings = () {
  final out = <_Ring>[];
  for (var i = 0; i < _rn; i++) {
    final r = _ri + (_ro - _ri) * math.pow(i / (_rn - 1), 1.12);
    final p = <Offset>[];
    for (var k = 0; k <= _sm; k++) {
      final h = k / _sm * 2 * math.pi, y = math.sin(h);
      p.add(
        _lens(
          math.cos(h) * r,
          y * r * _tl,
          math.pow(math.max(0, -y), 2.2).toDouble(),
        ),
      );
    }
    out.add(_Ring(r, i / (_rn - 1), p));
  }
  return out;
}();

/// The disc's colour at ring fraction [q] (0 inner hot, 1 outer cool), scaled.
Color _heat(Pal p, double q, double bright) {
  final a = p.col('d1'), b = p.col('d2'), d = p.col('d3');
  final base = q < .5
      ? Color.lerp(a, b, q * 2)!
      : Color.lerp(b, d, (q - .5) * 2)!;
  return shade(base, bright);
}

/// A few hot spots and rocks that ride the disc, kept between frames.
class _Spot {
  _Spot(this.q, this.a, this.s, this.v);
  final double q, a, s, v;
}

class HoleArt extends LayoutArt {
  HoleArt() {
    final r = math.Random(15);
    for (var i = 0; i < 16; i++) {
      _rocks.add(
        _Spot(
          r.nextDouble(),
          r.nextDouble() * 6.283,
          .6 + r.nextDouble(),
          .7 + r.nextDouble() * .6,
        ),
      );
    }
    final s = math.Random(64);
    for (var i = 0; i < 230; i++) {
      _stars.add((
        s.nextDouble(),
        s.nextDouble(),
        .35 + s.nextDouble() * s.nextDouble() * 1.7,
        s.nextDouble() * 6.283,
      ));
    }
  }

  final _rocks = <_Spot>[];
  final _stars = <(double, double, double, double)>[];
  final _go = Motion();
  final _text = TextKeep(boardFont);
  final _space = <(RideMode, bool), ui.Image>{};
  final _back = <(RideMode, bool), ui.Image>{};
  final _front = <(RideMode, bool), ui.Image>{};

  @override
  void dispose() {
    _text.dispose();
    for (final i in [..._space.values, ..._back.values, ..._front.values]) {
      i.dispose();
    }
  }

  Pal _palOf(RideMode m, bool night) => (night ? _night : _day)[m]!;

  /// Painted space: a wash of colour and a field of stars, baked once.
  ui.Image _spaceImg(RideMode mode, bool night) =>
      _space[(mode, night)] ??= () {
        final p = _palOf(mode, night), rec = ui.PictureRecorder();
        final c = Canvas(rec), r = math.Random(19);
        c.drawRect(
          const Rect.fromLTWH(0, 0, 1280, 768),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset.zero,
              const Offset(448, 768),
              [p.col('s1'), p.col('s2'), p.col('s3')],
              [0, .5, 1],
            ),
        );
        // Soft clouds of nebula.
        for (var i = 0; i < 40; i++) {
          final u = i / 40, x = -80 + u * 1440;
          final y =
              560 -
              u * 430 +
              math.sin(u * 9) * 70 +
              (r.nextDouble() - .5) * 210;
          c.drawOval(
            Rect.fromCenter(
              center: Offset(x, y),
              width: 2 * (80 + r.nextDouble() * 170),
              height: 2 * (24 + r.nextDouble() * 60),
            ),
            Paint()
              ..color = withA(
                r.nextDouble() > .42 ? p.col('neb') : p.col('s3'),
                .14 + r.nextDouble() * .2,
              )
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
          );
        }
        // Stars.
        for (var i = 0; i < 520; i++) {
          final x = r.nextDouble() * 1280,
              y = r.nextDouble() * 768,
              z = r.nextDouble();
          c.drawCircle(
            Offset(x, y),
            .4 + z * 1.6,
            Paint()..color = withA(p.col('star'), .3 + z * .5),
          );
        }
        _ringedPlanet(c, p, night, r);
        return rec.endRecording().toImageSync(1280, 768);
      }();

  void _ringedPlanet(Canvas c, Pal p, bool night, math.Random r) {
    const px = 236.0, py = 192.0, pr = 58.0;
    void ring(bool front) {
      c.save();
      c.translate(px, py);
      c.rotate(-.36);
      for (final (rr, w, cc) in [
        (104.0, 9.0, p.col('neb')),
        (91.0, 6.0, p.col('d2')),
        (80.0, 4.0, p.col('neb')),
      ]) {
        c.drawArc(
          Rect.fromCenter(center: Offset.zero, width: rr * 2, height: rr * .48),
          front ? 0 : math.pi,
          math.pi,
          false,
          lineOf(withA(cc, .85), w),
        );
      }
      c.restore();
    }

    ring(false);
    c.save();
    c.clipPath(
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(px, py), radius: pr)),
    );
    c.drawCircle(
      const Offset(px, py),
      pr,
      fillOf(shade(p.col('d2'), night ? .8 : 1)),
    );
    c.drawCircle(
      const Offset(px - 18, py - 16),
      pr,
      fillOf(withA(p.col('d3'), .5)),
    );
    c.drawCircle(
      const Offset(px + 24, py + 14),
      pr * .9,
      fillOf(withA(const Color(0xFF000000), .5)),
    );
    c.restore();
    ring(true);
  }

  /// The accretion disc, baked back and front halves.
  ui.Image _discImg(RideMode mode, bool night, bool front) {
    final cache = front ? _front : _back;
    return cache[(mode, night)] ??= () {
      final p = _palOf(mode, night), rec = ui.PictureRecorder();
      final c = Canvas(rec), r = math.Random(8);
      for (var i = _rn - 1; i >= 0; i--) {
        final ring = _rings[i],
            fade =
                clampD((1 - ring.q) * 2.2, 0, 1) *
                clampD(.5 + ring.q * 9, 0, 1);
        final n = .8 + r.nextDouble() * .34;
        for (var s = 0; s < 32; s++) {
          final aa = (front ? 0 : 64) + s * 2, h = (aa + 1) / _sm * 2 * math.pi;
          final dop = 1 - .4 * math.cos(h);
          c.drawPath(
            (Path()..moveTo(
                ring.p[aa % ring.p.length].dx,
                ring.p[aa % ring.p.length].dy,
              ))
              ..lineTo(
                ring.p[(aa + 1) % ring.p.length].dx,
                ring.p[(aa + 1) % ring.p.length].dy,
              )
              ..lineTo(
                ring.p[(aa + 2) % ring.p.length].dx,
                ring.p[(aa + 2) % ring.p.length].dy,
              ),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = ring.q < .1 ? 8 : 12
              ..strokeCap = StrokeCap.round
              ..color = withA(
                _heat(p, ring.q, clampD(dop * n, .55, 1.4)),
                fade * (night ? .62 : .8),
              ),
          );
        }
      }
      return rec.endRecording().toImageSync(1280, 660);
    }();
  }

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool night, double dt) {
    final p = blendMode(night ? _night : _day, times);
    _timesMode = times;
    _go.step(f, times.now, dt);
    final v = _go.v, sf = _go.share, t = times.now;
    final cur = times.mode;

    c.drawImageRect(
      _spaceImg(cur, night),
      const Rect.fromLTWH(0, 0, 1280, 768),
      const Rect.fromLTWH(0, 0, 1280, 768),
      Paint(),
    );

    _streakStars(c, p, sf, t, night);
    _waves(c, p, t);
    _glow(c, p, sf, night);

    final reach = lerpD(.42, 1, clampD(sf * 1.15, 0, 1));
    final spin = _go.flow * .62 + t * .012 * (f.reverse ? -1 : 1);
    _discPass(c, p, cur, night, false, reach, spin, sf, t);

    // The hole itself.
    c.drawCircle(
      const Offset(_hx, _hy),
      _hr,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(_hx, _hy),
          _hr,
          [p.col('core'), shade(p.col('core'), .6)],
          [.72, 1],
        ),
    );
    final pr =
        1 +
        .012 * math.sin(t * 3) +
        .03 * (1 - easeOut(clampD(_tenHold(f, t) / .4, 0, 1)));
    for (final (lw, a) in [(17.0, .22), (8.0, .5), (3.2, 1.0)]) {
      c.drawCircle(
        const Offset(_hx, _hy),
        _hr * pr,
        lineOf(withA(lw < 4 ? shade(p.col('d1'), 1.3) : p.col('d2'), a), lw),
      );
    }
    _ticks(c, p, v);
    _discPass(c, p, cur, night, true, reach, spin, sf, t);

    _number(c, f, p, times);
    _ground(c, p);
    _cards(c, f, p, night);

    turnSignal(
      c,
      SignalStyle.comet,
      const Offset(322, 246),
      -1,
      f.turnLeft,
      t,
      66,
    );
    turnSignal(
      c,
      SignalStyle.comet,
      const Offset(958, 246),
      1,
      f.turnRight,
      t,
      66,
    );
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

  void _streakStars(Canvas c, Pal p, double sf, double t, bool night) {
    final on = <(Offset, Offset)>[];
    final colA = p.col('star');
    for (final s in _stars) {
      final sx =
          wrapD(s.$1 * 1400 - _go.flow * (34 + 60 * s.$3), 1400) - 60 - _hx;
      final sy = s.$2 * 640 + 20 - _hy, l = 2 + sf * 26 * s.$3;
      final a = _lens(sx, sy, 1), b = _lens(sx + l, sy, 1);
      if ((a - const Offset(_hx, _hy)).distance < _hr + 4) continue;
      if (b.dy < 74 && !night) continue;
      on.add((a, b));
    }
    // Draw as thin lines.
    final path = Path();
    for (final (a, b) in on) {
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
    }
    c.drawPath(path, lineOf(withA(colA, .5), 1.4));
  }

  void _waves(Canvas c, Pal p, double t) {
    final wave = clampD(
      modeShare(_timesMode, RideMode.sport) * .7 +
          modeShare(_timesMode, RideMode.hyper),
      0,
      1,
    );
    if (wave <= .05) return;
    for (var k = 0; k < 3; k++) {
      final u = wrapD(t * (.22 + .2 * _go.share) + k / 3, 1),
          r = lerpD(210, 780, u);
      c.drawOval(
        Rect.fromCenter(
          center: const Offset(_hx, _hy),
          width: r * 2,
          height: r * lerpD(.95, .5, u) * 2,
        ),
        lineOf(
          withA(
            k.isOdd ? p.col('ac') : p.col('d3'),
            wave * .5 * (1 - u) * clampD(u * 8, 0, 1),
          ),
          lerpD(16, 3, u),
        ),
      );
    }
  }

  // modeShare needs the LayoutTimes; stash it each draw.
  late LayoutTimes _timesMode;

  void _glow(Canvas c, Pal p, double sf, bool night) {
    c.drawRect(
      const Rect.fromLTWH(160, 0, 960, 768),
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(_hx, _hy),
          _hr * 2.5,
          [
            withA(p.col('d2'), lerpD(.75, .62, night ? 1 : 0) * (.7 + .3 * sf)),
            withA(p.col('d2'), .2),
            withA(p.col('d2'), 0),
          ],
          [.36, .56, 1],
        ),
    );
  }

  void _discPass(
    Canvas c,
    Pal p,
    RideMode mode,
    bool night,
    bool front,
    double reach,
    double spin,
    double sf,
    double t,
  ) {
    c.drawImageRect(
      _discImg(mode, night, front),
      const Rect.fromLTWH(0, 0, 1280, 660),
      const Rect.fromLTWH(0, 0, 1280, 660),
      Paint()..color = withA(const Color(0xFFFFFFFF), lerpD(.86, 1, sf)),
    );
    // By night the lights add to what is under them. Straight onto the
    // screen: a layer for each pass meant two more full screens to draw.
    final add = night ? BlendMode.plus : BlendMode.srcOver;
    for (var k = 0; k < 7; k++) {
      final ring = _rings[4 + k * 4];
      if (ring.q > reach) continue;
      final aIdx =
          (wrapD(k * .37 + spin * math.pow(_ri / ring.r, 1.5), 1) * _sm)
              .floor();
      if ((aIdx < 64) != !front) continue;
      final pt = ring.p[aIdx % ring.p.length],
          z = (46 + 34 * sf) * (k.isOdd ? .8 : 1.15);
      glow(
        c,
        pt,
        z / 2,
        k.isOdd ? p.col('ac') : p.col('d2'),
        lerpD(.5, 1, sf),
        add,
      );
      c.drawCircle(
        pt,
        3 + sf * 2,
        fillOf(shade(p.col('d1'), 1.4))..blendMode = add,
      );
    }
    // Rocks fall in.
    for (final o in _rocks) {
      final u = wrapD(o.q + _go.flow * .055 * o.v + t * .004, 1),
          r0 = lerpD(610, 196, math.pow(u, 1.5).toDouble());
      Offset pt(double kk) {
        final r1 = r0 + kk * 30 * (1 + u),
            h = o.a + u * u * 11 - kk * .16 * (1 + u * 2.4),
            y = math.sin(h);
        return _lens(
          math.cos(h) * r1,
          y * r1 * _tl,
          math.pow(math.max(0, -y), 2.2).toDouble(),
        );
      }

      final h0 = o.a + u * u * 11, y0 = math.sin(h0);
      final frontRock = y0 < 0;
      if (frontRock != front) continue;
      final al = clampD(u * 7, 0, 1) * clampD((1 - u) * 9, 0, 1);
      for (var kk = 0; kk < 9; kk++) {
        c.drawLine(
          pt(kk * .2),
          pt((kk + 1) * .2),
          lineOf(
            withA(p.col('d1'), al * (1 - kk / 9) * .9),
            o.s * lerpD(5, 2.4, u) * (1 - kk * .09),
          )..blendMode = add,
        );
      }
    }
  }

  /// The lock screen's space, without the hole.
  void space(Canvas c, bool night) => c.drawImageRect(
    _spaceImg(RideMode.normal, night),
    const Rect.fromLTWH(0, 0, 1280, 768),
    const Rect.fromLTWH(0, 0, 1280, 768),
    Paint(),
  );

  /// The hole itself, [scale] of its usual size, its dark heart at [at].
  void heart(
    Canvas c,
    bool night,
    double t,
    double dt, {
    required Offset at,
    required double scale,
    required double rush,
  }) {
    final p = _palOf(RideMode.normal, night);
    _go.flow += (.25 + rush * 1.6) * dt;
    final glare = clampD(rush, 0, .7);
    final spin = _go.flow * .62 + t * .012;
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(scale);
    c.translate(-_hx, -_hy);
    _glow(c, p, glare, night);
    _discPass(c, p, RideMode.normal, night, false, 1, spin, glare, t);
    c.drawCircle(
      const Offset(_hx, _hy),
      _hr,
      fillOf(const Color(0xFF050204)),
    );
    c.drawCircle(
      const Offset(_hx, _hy),
      _hr,
      lineOf(withA(shade(p.col('d1'), 1.3), .9), 4),
    );
    _discPass(c, p, RideMode.normal, night, true, 1, spin, glare, t);
    c.restore();
  }

  void _ticks(Canvas c, Pal p, double v) {
    for (var i = 0; i <= 44; i++) {
      final a = math.pi + i / 44 * math.pi,
          on = i / 44 <= clampD(v / 112, 0, 1) && v > .5,
          l = i % 4 == 0 ? 12 : 7;
      c.drawLine(
        Offset(_hx + math.cos(a) * (_hr - 14), _hy + math.sin(a) * (_hr - 14)),
        Offset(
          _hx + math.cos(a) * (_hr - 14 - l),
          _hy + math.sin(a) * (_hr - 14 - l),
        ),
        lineOf(
          on ? _heat(p, .1 + .34 * i / 44, 1) : withA(p.col('num'), .24),
          on ? 4.2 : 2.4,
        )..strokeCap = StrokeCap.butt,
      );
    }
  }

  void _number(Canvas c, RideFrame f, Pal p, LayoutTimes times) {
    final s = speedOrState(f), num = p.col('num');
    _text.cap(
      c,
      modeWord(f.mode),
      _hx,
      _hy - 128,
      size: 27,
      color: _heat(p, .16, 1.1),
    );
    final u = f.reverse
        ? '${f.speed.round()} km/h'
        : int.tryParse(s) == null
        ? unitWord(f)
        : 'km/h';
    _text.cap(c, u, _hx, _hy + 141, size: 26, color: num);
    final z =
        1 +
        .06 *
            (1 - easeOut(clampD(_tenHold(f, times.now) / .35, 0, 1))) *
            clampD(f.speed / 10, 0, 1);
    c.save();
    c.translate(_hx, _hy - 43);
    c.scale(z);
    _text.cap(c, s, 0, 0, size: s.length > 2 ? 150 : 172, color: num);
    c.restore();
  }

  void _ground(Canvas c, Pal p) {
    for (final (y, amp, sp, col, k) in [
      (640.0, 16.0, 90.0, Color.lerp(p.col('gd'), p.col('s3'), .45)!, 1),
      (676.0, 20.0, 300.0, p.col('gd'), 2),
    ]) {
      final o = _go.flow * sp;
      double hy(double i) {
        final q = (i + o) * .0062 * k;
        return y -
            amp * (.6 * math.sin(q) + .4 * math.sin(q * 2.7 + 1)) -
            5 * math.sin(q * 7).abs();
      }

      final path = Path()..moveTo(0, 768);
      for (var i = 0.0; i <= 1290; i += 10) {
        path.lineTo(i, hy(i));
      }
      c.drawPath(
        path
          ..lineTo(1280, 768)
          ..close(),
        fillOf(col),
      );
    }
  }

  void _cards(Canvas c, RideFrame f, Pal p, bool night) {
    final card = p.col('card'),
        ci = p.col('ci'),
        hot = _heat(p, .42, night ? 1.1 : .92);
    var left = 0, right = 0;
    for (final r in readingsOf(f)) {
      final x = r.left ? 52.0 : 1052.0,
          y = const [336.0, 456.0][r.left ? left++ : right++],
          h = r.share == null ? 84.0 : 104.0;
      c.drawRRect(
        rrect(x + 2, y + 6, 176, h, 16),
        fillOf(const Color(0x42000000)),
      );
      c.drawRRect(rrect(x, y, 176, h, 16), fillOf(card));
      c.drawRRect(rrect(x + 1, y + 1, 174, h - 2, 15), lineOf(hot, 2.5));
      _text.cap(c, r.value, x + 88, y + 32, size: 31, color: ci);
      _text.cap(c, r.label, x + 88, y + 61, size: 18, color: ci);
      if (r.share case final q?) {
        for (var k = 0; k < 12; k++) {
          c.drawRRect(
            rrect(x + 22 + k * 11.2, y + 80, 8.4, 9, 2),
            fillOf(
              k / 12 < q
                  ? (r.low ? const Color(0xFFFF4A2A) : hot)
                  : withA(ci, .22),
            ),
          );
        }
      }
    }
  }
}

/// The Normal colours, for the lock screen.
Pal holePal(bool night) => (night ? _night : _day)[RideMode.normal]!;
