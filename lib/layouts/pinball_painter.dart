import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'theme_base.dart';
import 'turn_signals.dart';

/// Multiball: a pinball table. The faster you ride, the faster the balls race
/// round the chrome ramp over the display, and the more of them there are.
/// Pop bumpers flash when struck, the lamps spell the drive mode, and the
/// speed shows big on the dot display.
const _keys = 'f1 f2 st sr rail bump cap ring dot off num2 card ci';

final _day = {
  RideMode.eco: hexPal(
    _keys,
    '1f6a3c 06241a 3c8c48 0f4a2c 2a180a d08818 ece8c4 ffe868 c4ff50 101c0e 145a34 0a2416 e8f0c8',
  ),
  RideMode.normal: hexPal(
    _keys,
    'a83c18 48080e d0801c 84181a 30140a 0f7048 f4dcc0 ffe24a ffa824 200e0a 8a1c1a 300c0c fce0bc',
  ),
  RideMode.sport: hexPal(
    _keys,
    '7c0e12 100205 b8440e 40060c 0c0404 e0a418 f4e4cc ffeca0 ff4224 1a0608 120608 1c0508 fcd4b4',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '34109c 060218 b41c80 105c98 070416 e0308c f0e8ff 3cf4ff 34ecff 0a0520 a81c70 0e0630 d4ecff',
  ),
  RideMode.reverse: hexPal(
    _keys,
    '544a3a 1c1814 6c604c 3a3228 1c1712 7c5024 ece2d0 ffe0a0 ffb850 1c1814 4c4034 26211c ece2d0',
  ),
};
final _night = _day;

const _bumps = [
  Offset(352, 176),
  Offset(928, 176),
  Offset(640, 128),
  Offset(330, 470),
  Offset(950, 470),
  Offset(392, 612),
  Offset(888, 612),
];
const _dm = Rect.fromLTWH(404, 216, 472, 232);
const _balls = {
  RideMode.eco: 1,
  RideMode.normal: 2,
  RideMode.sport: 3,
  RideMode.hyper: 5,
  RideMode.reverse: 1,
};

/// A ball bouncing in the playfield.
/// The look the host's own keys take over this layout.
({Color card, Color ink, Color lit, Color litInk}) pinballInk(
  RideMode mode,
  bool night,
) {
  final p = (night ? _night : _day)[mode]!;
  final lit = p.col('ring');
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

class _Ball {
  _Ball(this.x, this.y, this.a);
  double x, y, a;
  final tr = <Offset>[];
}

/// The chrome ramp: up the left, over the top, down the right.
final List<Offset> _ramp = () {
  final p = <Offset>[];
  for (var i = 0; i <= 20; i++) {
    p.add(Offset(278, 640 - i * 20));
  }
  for (var i = 1; i <= 16; i++) {
    final a = math.pi - i / 16 * math.pi / 2;
    p.add(Offset(400 + math.cos(a) * 122, 240 - math.sin(a) * 142));
  }
  for (var i = 1; i <= 20; i++) {
    p.add(Offset(400 + i * 24, 98));
  }
  for (var i = 1; i <= 16; i++) {
    final a = math.pi / 2 - i / 16 * math.pi / 2;
    p.add(Offset(880 + math.cos(a) * 122, 240 - math.sin(a) * 142));
  }
  for (var i = 1; i <= 20; i++) {
    p.add(Offset(1002, 240 + i * 20));
  }
  return p;
}();
final Path _rampPath = () {
  final p = Path()..moveTo(_ramp.first.dx, _ramp.first.dy);
  for (final o in _ramp.skip(1)) {
    p.lineTo(o.dx, o.dy);
  }
  return p;
}();
final List<double> _rampL = () {
  final l = [0.0];
  for (var i = 1; i < _ramp.length; i++) {
    l.add(l[i - 1] + (_ramp[i] - _ramp[i - 1]).distance);
  }
  return l;
}();

Offset _rampAt(double u) {
  final d = u.clamp(0, 1) * _rampL.last;
  var i = 1;
  while (i < _rampL.length - 1 && _rampL[i] < d) {
    i++;
  }
  final k = (d - _rampL[i - 1]) / (_rampL[i] - _rampL[i - 1]);
  return Offset.lerp(_ramp[i - 1], _ramp[i], k)!;
}

class PinballArt extends LayoutArt {
  PinballArt() {
    final r = math.Random(5);
    for (var i = 0; i < 5; i++) {
      _ballList.add(_Ball(300 + i * 150, 560 + i * 18, r.nextDouble() * 6.283));
    }
  }

  final _ballList = <_Ball>[];
  final _hit = List.filled(7, -9.0);
  final _fl = [-9.0, -9.0];
  final _fx = <(Offset, double, double)>[];
  final _sparks = <(Offset, Offset, double)>[];
  double _hot = 0, _lastT = -1;
  final _go = Motion();
  final _text = TextKeep(roarFont);
  final _dmd = TextKeep(pixelFont);
  final _field = <(RideMode, bool), ui.Image>{};
  final _frames = <(RideMode, bool), ui.Image>{};
  late final ui.Image _ballImg = _makeBall();

  @override
  void dispose() {
    _text.dispose();
    _dmd.dispose();
    for (final i in [..._field.values, ..._frames.values]) {
      i.dispose();
    }
    _ballImg.dispose();
  }

  Pal _palOf(RideMode m, bool night) => (night ? _night : _day)[m]!;

  ui.Image _makeBall() {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawCircle(
      const Offset(32, 32),
      30,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(22, 18),
          31,
          [
            const Color(0xFFFFFFFF),
            const Color(0xFFEEF2F7),
            const Color(0xFF98A2B2),
            const Color(0xFF4A515E),
            const Color(0xFF2C313B),
            const Color(0xFFB4BDCB),
          ],
          [0, .24, .5, .72, .86, 1],
        ),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(23, 18), width: 16, height: 10),
      fillOf(withA(const Color(0xFFFFFFFF), .95)),
    );
    return rec.endRecording().toImageSync(64, 64);
  }

  ui.Image _fieldImg(RideMode mode, bool night) =>
      _field[(mode, night)] ??= () {
        final p = _palOf(mode, night), rec = ui.PictureRecorder();
        final c = Canvas(rec), r = math.Random(12);
        c.drawRect(
          const Rect.fromLTWH(0, 0, 1280, 768),
          Paint()
            ..shader = ui.Gradient.radial(const Offset(640, 400), 640, [
              p.col('f1'),
              p.col('f2'),
            ]),
        );
        c.save();
        c.clipRect(const Rect.fromLTWH(228, 66, 824, 702));
        // Swirling flame panels from the centre.
        c.translate(640, 332);
        for (final (n, r0, r1, col, al) in [
          (18, 150.0, 760.0, p.col('sr'), .8),
          (18, 150.0, 620.0, p.col('st'), .9),
          (18, 150.0, 430.0, shade(p.col('st'), 1.4), .55),
        ]) {
          for (var i = 0; i < n; i++) {
            final a = i / n * 2 * math.pi + (col == p.col('sr') ? 0 : .17),
                w = 2 * math.pi / n * .36;
            c.drawPath(
              Path()
                ..moveTo(math.cos(a - w) * r0 * 1.5, math.sin(a - w) * r0)
                ..cubicTo(
                  math.cos(a + .18) * r1 * .6,
                  math.sin(a + .18) * r1 * .55,
                  math.cos(a + .36) * r1 * .85,
                  math.sin(a + .36) * r1 * .75,
                  math.cos(a + .5) * r1,
                  math.sin(a + .5) * r1,
                )
                ..cubicTo(
                  math.cos(a + w + .33) * r1 * .7,
                  math.sin(a + w + .33) * r1 * .62,
                  math.cos(a + w + .12) * r1 * .5,
                  math.sin(a + w + .12) * r1 * .44,
                  math.cos(a + w) * r0 * 1.5,
                  math.sin(a + w) * r0,
                )
                ..close(),
              fillOf(withA(col, al)),
            );
          }
        }
        c.translate(-640, -332);
        // Stars scattered.
        for (var i = 0; i < 26; i++) {
          final x = 244 + r.nextDouble() * 792, y = 90 + r.nextDouble() * 640;
          if (x > 350 && x < 930 && y > 130 && y < 520) continue;
          c.drawPath(
            star(Offset(x, y), 6 + r.nextDouble() * 9, r.nextDouble() * 2),
            fillOf(
              withA(r.nextDouble() > .5 ? p.col('cap') : p.col('ring'), .9),
            ),
          );
        }
        final v = Paint()
          ..shader = ui.Gradient.radial(const Offset(640, 360), 620, [
            const Color(0x00000000),
            const Color(0x76000000),
          ]);
        c.drawRect(const Rect.fromLTWH(228, 66, 824, 702), v);
        c.restore();
        // Wooden cabinet sides with a painted lightning stripe.
        for (final s in [0, 1]) {
          final x = s == 1 ? 1052.0 : 0.0;
          c.drawRect(
            Rect.fromLTWH(x, 0, 228, 768),
            Paint()
              ..shader = ui.Gradient.linear(
                Offset(x, 0),
                Offset(x + 228, 0),
                [
                  shade(p.col('rail'), .62),
                  shade(p.col('rail'), 1.02),
                  shade(p.col('rail'), .96),
                  shade(p.col('rail'), .5),
                ],
                [0, .2, .8, 1],
              ),
          );
          c.save();
          c.clipRect(Rect.fromLTWH(x, 68, 228, 700));
          for (var i = 0; i < 150; i++) {
            final X = x + r.nextDouble() * 228, b = (r.nextDouble() - .5) * 16;
            c.drawPath(
              Path()
                ..moveTo(X, 60)
                ..cubicTo(X + b, 260, X - b, 520, X + b * .4, 768),
              lineOf(
                r.nextDouble() > .5
                    ? const Color(0x14FFDCA0)
                    : const Color(0x29000000),
                .8 + r.nextDouble() * 2,
              ),
            );
          }
          final d = s == 1 ? -1 : 1, o = s == 1 ? 1280.0 : 0.0;
          c.drawPath(
            polyPath([
              for (final (a, bb) in [
                (118, 60),
                (176, 60),
                (132, 230),
                (178, 230),
                (96, 420),
                (140, 420),
                (60, 620),
                (104, 620),
                (30, 790),
                (-40, 790),
                (52, 580),
                (10, 580),
                (72, 392),
                (32, 392),
                (96, 196),
                (54, 196),
              ])
                Offset(o + d * a, bb.toDouble()),
            ]),
            fillOf(p.col('st')),
          );
          c.restore();
        }
        return rec.endRecording().toImageSync(1280, 768);
      }();

  static const _frameW = 540.0, _frameH = 300.0;

  /// The chrome frame and dark dot panel, baked once: over 900 dots.
  ui.Image _frameImg(RideMode mode, bool night) =>
      _frames[(mode, night)] ??= () {
        final p = _palOf(mode, night), rec = ui.PictureRecorder();
        final c = Canvas(rec);
        const d = _dm;
        c.translate(30 - d.left, 30 - d.top);
        // Chrome frame.
        c.drawRRect(
          rrect(d.left - 22 + 6, d.top - 22 + 12, d.width + 44, d.height + 44, 26),
          fillOf(const Color(0x66000000)),
        );
        c.drawRRect(
          rrect(d.left - 22, d.top - 22, d.width + 44, d.height + 44, 26),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, d.top - 22),
              Offset(0, d.bottom + 22),
              [
                const Color(0xFFFFFFFF),
                const Color(0xFFAAB2BE),
                const Color(0xFFF2F5F9),
                const Color(0xFF79818E),
                const Color(0xFFC8CED8),
                const Color(0xFF5A606C),
              ],
              [0, .12, .45, .52, .9, 1],
            ),
        );
        c.drawRRect(
          rrect(d.left - 15, d.top - 15, d.width + 30, d.height + 30, 20),
          fillOf(p.col('rail')),
        );
        // The dark DMD panel.
        c.drawRRect(
          rrect(d.left, d.top, d.width, d.height, 8),
          fillOf(shade(p.col('off'), .5)),
        );
        // A faint dot grid so it reads as a matrix.
        final dot = Paint()..color = withA(p.col('dot'), .08);
        for (var yy = d.top + 8; yy < d.bottom - 4; yy += 11) {
          for (var xx = d.left + 8; xx < d.right - 4; xx += 11) {
            c.drawCircle(Offset(xx, yy), 2.4, dot);
          }
        }
        return rec.endRecording().toImageSync(
          _frameW.toInt(),
          _frameH.toInt(),
        );
      }();

  void _step(RideFrame f, double now) {
    if (_lastT < 0 || now < _lastT) _lastT = now;
    var dt = math.min(.12, now - _lastT);
    if (dt <= 0) return;
    _lastT = now;
    final v = _go.v, sp = v < .5 ? 0 : 170 + v * 9;
    final n = (dt * sp / 7).ceil();
    const lx = 252.0, rx = 1028.0, ty = 92.0, by = 722.0, rb = 15.0;
    final count = _balls[f.mode]!;
    for (var bi = 0; bi < _ballList.length; bi++) {
      final b = _ballList[bi];
      if (bi >= count) {
        b.tr.clear();
        continue;
      }
      for (var s = 0; s < n; s++) {
        final d = sp * dt / n;
        b.a = math.atan2(math.sin(b.a) + d * .0021, math.cos(b.a));
        b.x += math.cos(b.a) * d;
        b.y += math.sin(b.a) * d;
        void refl(double nx, double ny, double kick) {
          final vx = math.cos(b.a), vy = math.sin(b.a), q = vx * nx + vy * ny;
          if (q < 0) {
            b.a =
                math.atan2(vy - 2 * q * ny, vx - 2 * q * nx) +
                math.sin(now * 917 + bi * 31 + b.x) * kick;
          }
        }

        if (b.x < lx + rb) {
          b.x = lx + rb;
          refl(1, 0, .1);
        }
        if (b.x > rx - rb) {
          b.x = rx - rb;
          refl(-1, 0, .1);
        }
        if (b.y < ty + rb) {
          b.y = ty + rb;
          refl(0, 1, .1);
        }
        if (b.y > by - rb) {
          b.y = by - rb;
          final l = b.x < 640 ? 0 : 1;
          _fl[l] = now;
          b.a =
              -math.pi / 2 + (640 - b.x) / 900 + math.sin(now * 571 + bi) * .5;
        }
        for (var i = 0; i < _bumps.length; i++) {
          final bb = _bumps[i];
          final dx = b.x - bb.dx,
              dy = b.y - bb.dy,
              q = math.sqrt(dx * dx + dy * dy);
          final rr = i < 3
              ? (i == 2 ? 34.0 : 48.0)
              : i < 5
              ? 42.0
              : 40.0;
          if (q < rr + rb) {
            b.x = bb.dx + dx / q * (rr + rb);
            b.y = bb.dy + dy / q * (rr + rb);
            refl(dx / q, dy / q, .45);
            if (now - _hit[i] > .05) {
              _hit[i] = now;
              _hot = 1;
              _fx.add((bb, rr, now));
              for (var e = 0; e < 9; e++) {
                final h =
                    math.atan2(-dy, -dx) +
                    math.pi +
                    math.sin(now * 400 + e * 7) * 1.1;
                _sparks.add((
                  Offset(b.x, b.y),
                  Offset(
                    math.cos(h) * (120 + e * 32),
                    math.sin(h) * (120 + e * 32),
                  ),
                  now,
                ));
              }
            }
          }
        }
      }
      if (n > 0) {
        b.tr.insert(0, Offset(b.x, b.y));
        if (b.tr.length > 14) b.tr.removeLast();
      }
    }
    _hot *= math.exp(-dt * 5);
    _fx.removeWhere((e) => now - e.$3 > .6);
    _sparks.removeWhere((e) => now - e.$3 > .5);
    if (_sparks.length > 90) _sparks.removeRange(0, _sparks.length - 90);
  }

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool night, double dt) {
    _go.step(f, times.now, dt);
    _step(f, times.now);
    final p = blendMode(night ? _night : _day, times);
    final sf = _go.share, t = times.now;

    c.drawImageRect(
      _fieldImg(times.mode, night),
      const Rect.fromLTWH(0, 0, 1280, 768),
      const Rect.fromLTWH(0, 0, 1280, 768),
      Paint(),
    );

    glow(c, const Offset(640, 380), 650, p.col('ring'), .1 + .34 * _hot);

    _modeLamps(c, f, p, t);
    _fxRings(c, p, t);
    _bumpers(c, p, sf, t);
    _flippers(c, f, p, t);
    _ballsDraw(c, f, p, sf);
    _sparksDraw(c, p, t);
    _rampDraw(c, f, p, sf, t);
    _display(c, f, p, times, night);
    _cards(c, f, p);

    turnSignal(
      c,
      SignalStyle.lane,
      const Offset(122, 604),
      -1,
      f.turnLeft,
      t,
      52,
    );
    turnSignal(
      c,
      SignalStyle.lane,
      const Offset(1158, 604),
      1,
      f.turnRight,
      t,
      52,
    );
  }

  void _modeLamps(Canvas c, RideFrame f, Pal p, double t) {
    final nm = modeWord(f.mode).toUpperCase(), n = nm.length;
    const gap = 58.0;
    for (var i = 0; i < n; i++) {
      final lx = 640 + (i - (n - 1) / 2) * gap,
          ly = 598 - (i - (n - 1) / 2).abs() * 5;
      final on = _go.v < .5
          ? math.sin(t * 2 - i * .6) > .2
          : wrapD(_go.flow * 1.6 - i / n, 1) < .62;
      if (on) glow(c, Offset(lx, ly), 52, p.col('ring'), .85);
      c.drawCircle(Offset(lx, ly + 2), 25, fillOf(const Color(0x73000000)));
      c.drawCircle(Offset(lx, ly), 24, fillOf(p.col('cap')));
      c.drawCircle(
        Offset(lx, ly),
        20.5,
        fillOf(on ? p.col('ring') : shade(p.col('num2'), .62)),
      );
      _text.cap(
        c,
        nm[i],
        lx,
        ly,
        size: 23,
        color: on ? shade(p.col('rail'), .5) : withA(p.col('cap'), .6),
      );
    }
  }

  void _fxRings(Canvas c, Pal p, double t) {
    for (final (o, r, at) in _fx) {
      final q = (t - at) / .6;
      c.drawCircle(
        o,
        r + easeOut(q) * 66,
        lineOf(withA(p.col('ring'), 1 - q), 10 * (1 - q)),
      );
    }
  }

  void _bumpers(Canvas c, Pal p, double sf, double t) {
    for (var i = 0; i < 5; i++) {
      final b = _bumps[i],
          r = i < 3 ? (i == 2 ? 34.0 : 48.0) : 42.0,
          h = math.exp(-(t - _hit[i]) * 7);
      c.drawOval(
        Rect.fromCenter(
          center: b + const Offset(13, 20),
          width: r * 2.2,
          height: r * 2.1,
        ),
        fillOf(const Color(0x6B000000)),
      );
      glow(c, b, r * (1.5 + 1.2 * h), p.col('ring'), .5 + .5 * h);
      // Base and cap.
      c.drawCircle(
        b + const Offset(0, 3),
        r * 1.1,
        fillOf(shade(p.col('ring'), .42)),
      );
      c.drawCircle(
        b,
        r * 1.1,
        fillOf(
          Color.lerp(shade(p.col('ring'), .9), const Color(0xFFFFFFFF), h)!,
        ),
      );
      final up = lerpD(24, 11, h), cy = b.dy - up;
      c.drawCircle(
        Offset(b.dx, cy + 6),
        r * .99,
        fillOf(shade(p.col('bump'), .36)),
      );
      c.drawCircle(
        Offset(b.dx, cy),
        r * .97,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(b.dx - r * .35, cy - r * .45),
            r,
            [
              shade(p.col('bump'), 1.75),
              p.col('bump'),
              shade(p.col('bump'), .52),
            ],
            [0, .42, 1],
          ),
      );
      c.drawCircle(
        Offset(b.dx, cy),
        r * .8,
        lineOf(withA(p.col('cap'), .95), 3.4),
      );
      c.drawPath(
        star(Offset(b.dx, cy), r * .62, t * (.3 + sf * 2) * (i.isOdd ? -1 : 1)),
        fillOf(p.col('cap')),
      );
      c.drawCircle(Offset(b.dx, cy), r * .17, fillOf(p.col('ring')));
    }
  }

  /// The lock screen's table, cabinet and all.
  void table(Canvas c, bool night) => c.drawImageRect(
    _fieldImg(RideMode.normal, night),
    const Rect.fromLTWH(0, 0, 1280, 768),
    const Rect.fromLTWH(0, 0, 1280, 768),
    Paint(),
  );

  /// A ball, [z] its radius.
  void ball(Canvas c, Offset o, double z) => _drawBall(c, o, z);

  void _flippers(Canvas c, RideFrame f, Pal p, double t) {
    for (final s in [0, 1]) {
      final d = s == 1 ? -1.0 : 1.0;
      final sig = (s == 1 ? f.turnRight : f.turnLeft) && (t * 3) % 1 < .4
          ? 1.0
          : 0.0;
      final h = math.max(math.exp(-(t - _fl[s]) * 9), sig),
          a = lerpD(.42, -.5, h);
      c.save();
      c.translate(640 - d * 146, 694);
      c.scale(d, 1);
      c.rotate(a);
      final path = Path()
        ..arcTo(
          Rect.fromCircle(center: Offset.zero, radius: 20),
          math.pi / 2,
          math.pi,
          false,
        )
        ..lineTo(108, -10)
        ..arcTo(
          Rect.fromCircle(center: const Offset(108, 0), radius: 10),
          -math.pi / 2,
          math.pi,
          false,
        )
        ..close();
      c.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, -18),
            const Offset(0, 18),
            [shade(p.col('bump'), 1.45), shade(p.col('bump'), .7)],
          ),
      );
      c.drawCircle(Offset.zero, 7, fillOf(const Color(0xFFDFE3EA)));
      c.restore();
    }
  }

  void _ballsDraw(Canvas c, RideFrame f, Pal p, double sf) {
    final count = _balls[f.mode]!;
    for (var bi = 0; bi < count; bi++) {
      final b = _ballList[bi];
      // Added straight onto the table: a layer per ball meant up to five
      // more full screens to draw.
      for (var i = b.tr.length - 1; i > 0; i--) {
        final z = (34 + 20 * sf) * (1 - i / 16);
        glow(
          c,
          b.tr[i],
          z,
          p.col('ring'),
          .22 * (1 - i / 14) * clampD(.3 + sf, 0, 1),
          BlendMode.plus,
        );
      }
      _drawBall(c, Offset(b.x, b.y), 16);
    }
  }

  void _drawBall(Canvas c, Offset o, double z) {
    c.drawOval(
      Rect.fromCenter(
        center: o + Offset(z * .4, z * .7),
        width: z * 2,
        height: z * 1.7,
      ),
      fillOf(const Color(0x66000000)),
    );
    c.drawImageRect(
      _ballImg,
      const Rect.fromLTWH(0, 0, 64, 64),
      Rect.fromCircle(center: o, radius: z),
      Paint(),
    );
  }

  void _sparksDraw(Canvas c, Pal p, double t) {
    for (final (o, vel, at) in _sparks) {
      final e = (t - at) / .5,
          x = o.dx + vel.dx * e * .6,
          y = o.dy + vel.dy * e * .6 + e * e * 46;
      c.drawLine(
        Offset(x, y),
        Offset(x - vel.dx * .05 * (1 - e), y - vel.dy * .05 * (1 - e)),
        lineOf(withA(shade(p.col('ring'), 1.4), 1 - e), 3.4 * (1 - e)),
      );
    }
  }

  void _rampDraw(Canvas c, RideFrame f, Pal p, double sf, double t) {
    final path = _rampPath;
    c.drawPath(
      path,
      lineOf(const Color(0xFF31353D), 32)..strokeCap = StrokeCap.round,
    );
    c.drawPath(
      path,
      lineOf(const Color(0xFFA9B1BD), 24)..strokeCap = StrokeCap.round,
    );
    c.drawPath(
      path,
      lineOf(const Color(0xFFFFFFFF), 4)..strokeCap = StrokeCap.round,
    );
    // Balls racing round it.
    final n = _balls[f.mode]!;
    for (var k = 0; k < n; k++) {
      final u = _go.v < .5 ? .02 + k * .034 : wrapD(_go.flow * .86 + k / n, 1);
      if (_go.v < .5) {
        continue;
      }
      for (var e = 8; e > 0; e--) {
        final q = u - e * .006 * (1 + sf * 1.6);
        if (q < 0) continue;
        glow(
          c,
          _rampAt(q),
          29 * (1 - e / 10),
          p.col('ring'),
          .5 * (1 - e / 9) * (.4 + sf),
        );
      }
      _drawBall(c, _rampAt(u), 14.5);
    }
  }

  void _display(
    Canvas c,
    RideFrame f,
    Pal p,
    LayoutTimes times,
    bool night,
  ) {
    final d = _dm;
    c.drawImageRect(
      _frameImg(times.mode, night),
      const Rect.fromLTWH(0, 0, _frameW, _frameH),
      Rect.fromLTWH(d.left - 30, d.top - 30, _frameW, _frameH),
      Paint(),
    );
    // The number in the pixel font.
    final s = speedOrState(f);
    c.save();
    c.translate(d.center.dx, d.center.dy + 6);
    final big = s.length > 2 ? 108.0 : 150.0;
    _dmd.cap(c, s, 0, 0, size: big, color: p.col('dot'));
    c.restore();
    // Mode and unit on little plates.
    void plate(Offset o, String str, double z) {
      final w = _text.width(str, z) + 38;
      c.drawRRect(
        rrect(o.dx - w / 2, o.dy - 20, w, 40, 20),
        fillOf(p.col('cap')),
      );
      c.drawRRect(
        rrect(o.dx - w / 2 + 4, o.dy - 16, w - 8, 32, 16),
        fillOf(p.col('num2')),
      );
      _text.cap(c, str, o.dx, o.dy, size: z, color: const Color(0xFFFFFBE8));
    }

    plate(Offset(640, d.top - 22), modeWord(f.mode).toUpperCase(), 21);
    final u = f.reverse
        ? '${f.speed.round()} KM/H'
        : int.tryParse(s) == null
        ? unitWord(f).toUpperCase()
        : 'KM/H';
    plate(Offset(640, d.bottom + 24), u, 19);
  }

  void _cards(Canvas c, RideFrame f, Pal p) {
    final ci = p.col('ci'), card = p.col('card'), ring = p.col('ring');
    var left = 0, right = 0;
    for (final r in readingsOf(f)) {
      final x = r.left ? 34.0 : 1070.0,
          y = const [338.0, 470.0][r.left ? left++ : right++],
          h = r.share == null ? 90.0 : 112.0;
      c.drawRRect(
        rrect(x + 3, y + 6, 176, h, 16),
        fillOf(const Color(0x66000000)),
      );
      c.drawRRect(rrect(x, y, 176, h, 16), fillOf(ci));
      c.drawRRect(rrect(x + 4, y + 4, 168, h - 8, 13), fillOf(card));
      _text.cap(c, r.value, x + 88, y + 32, size: 24, color: ci);
      _text.cap(c, r.label, x + 88, y + 62, size: 16, color: ci);
      if (r.share case final q?) {
        for (var k = 0; k < 10; k++) {
          c.drawCircle(
            Offset(x + 25 + k * 14, y + 90),
            5.2,
            fillOf(
              k < (q * 10).round()
                  ? (r.low ? const Color(0xFFFF3A2A) : ring)
                  : withA(ci, .2),
            ),
          );
        }
      }
    }
  }
}

/// The Normal colours, for the lock screen.
Pal pinballPal(bool night) => (night ? _night : _day)[RideMode.normal]!;
