import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'theme_base.dart';
import 'turn_signals.dart';

/// Duck Dash: an original jump-and-run game in a world sewn from felt. Pim the
/// duck, in a scooter helmet, runs as fast as you ride, hops over soft toys
/// and gathers buttons. The speed is stitched on in big stuffed numbers, and
/// every mode is a new land.
const _keys = 's1 s2 sun h1 h2 h3 g1 g2 so sp dig de card ci ac';

final _day = {
  RideMode.eco: hexPal(
    _keys,
    'dcf2cc a4dcb4 ffd34a 98d08c 60b078 348460 7ccc48 3c9438 b8783c 94582c fffbea 1c5a3a fffbe8 1c4a32 ff7a3a',
  ),
  RideMode.normal: hexPal(
    _keys,
    'ffe2a0 ffae68 fff6c8 f6b070 dc7c4c a64c40 f2bc3c b8802a a4523a 80382a fffaf0 8c2a1c fff6e2 6c2416 1f9a78',
  ),
  RideMode.sport: hexPal(
    _keys,
    'ffa07c e2483c ffdc4c c83c3c 942a38 5a182c ff9430 c44c1c 52202c 3c141f fff6e2 5a0c1a fff2e4 5a1020 ffd22c',
  ),
  RideMode.hyper: hexPal(
    _keys,
    'f4b0f4 8c58e4 fff48c bc78f4 844cd8 5028a8 3ce4c0 1ca09c e0509c ac3480 ffffff 3c1078 fdf2ff 3c1078 ffe234',
  ),
  RideMode.reverse: hexPal(
    _keys,
    'f0eadc d0c8b4 fff8e4 c4baa4 a0967f 787060 b4ac88 888060 8c7c64 6e604c fffdf4 4a4030 fffcf2 443a2c c86a34',
  ),
};
final _night = {
  RideMode.eco: hexPal(
    _keys,
    '16382c 0a2420 f4e4a0 22584a 184438 0e2e28 3c8c3c 1c5c30 5c3a20 44280f f8f4dc 0a2c1c 0f2619 0a2016 ff8a4a',
  ),
  RideMode.normal: hexPal(
    _keys,
    '542420 2c1018 ffd890 7c3a2c 5c2824 3a161a a87824 6c4818 4c2018 38140f fff2dc 3a0c0c 2a1410 401810 1fb490',
  ),
  RideMode.sport: hexPal(
    _keys,
    '4c0f18 20060e ffb43c 6c1420 480e1a 2a0812 c45c1c 7c2c10 2c0c14 1c060c fff0d8 28040c 240810 340a14 ffc42c',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '2c1060 100430 fff08c 48208c 341470 1e0a4c 24a890 107068 84245c 5c1444 ffffff 180440 24104c 24104c ffe234',
  ),
  RideMode.reverse: hexPal(
    _keys,
    '3a352c 201d18 d8d0bc 504a3e 3e392f 2b2720 6c6650 4a4638 40382c 2e281f f8f4e6 1c1812 211d16 2e2a22 d87a40',
  ),
};

const _dx = 340.0, _dy = 592.0, _obg = 640.0, _lw = 1600.0;

void _stitch(Canvas c, Path p, Color col, [double w = 2.4, double a = .75]) {
  c.drawPath(
    _dashed(p, 11, 8),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..color = withA(col, a),
  );
}

Path _dashed(Path src, double on, double off) {
  final out = Path();
  for (final m in src.computeMetrics()) {
    var d = 0.0;
    while (d < m.length) {
      out.addPath(m.extractPath(d, math.min(d + on, m.length)), Offset.zero);
      d += on + off;
    }
  }
  return out;
}

/// The look the host's own keys take over this layout.
({Color card, Color ink, Color lit, Color litInk}) duckInk(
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

class DuckArt extends LayoutArt {
  final _go = Motion();
  final _text = TextKeep(waveFont);
  final _world = <(RideMode, bool), _World>{};
  final _leaves = () {
    final r = math.Random(12);
    return List.generate(
      26,
      (_) => (
        r.nextDouble(),
        r.nextDouble(),
        .6 + r.nextDouble(),
        r.nextDouble() * 6.283,
      ),
    );
  }();

  @override
  void dispose() {
    _text.dispose();
    for (final w in _world.values) {
      w.dispose();
    }
  }

  Pal _palOf(RideMode m, bool night) => (night ? _night : _day)[m]!;

  _World _worldOf(RideMode mode, bool night) =>
      _world[(mode, night)] ??= _bakeWorld(mode, night);

  _World _bakeWorld(RideMode mode, bool night) {
    final p = _palOf(mode, night), r = math.Random(23);
    // Sky.
    final bg = () {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(
        const Rect.fromLTWH(0, 0, 1280, 768),
        Paint()
          ..shader = linearV(
            0,
            600,
            [p.col('s1'), p.col('s1'), p.col('s2')],
            [0, .2, 1],
          ),
      );
      return rec.endRecording().toImageSync(1280, 768);
    }();
    // Three hill strips with stitched edges and landmarks.
    ui.Image hill(
      double h,
      double base,
      List<(double, double, double)> amps,
      Color col,
      void Function(Canvas, double Function(double)) marks,
    ) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      double y(double x) =>
          base -
          amps.fold(
            0.0,
            (s, a) => s + a.$1 * math.sin(x * 2 * math.pi / _lw * a.$2 + a.$3),
          );
      Path edge(double d) {
        final path = Path()..moveTo(-20, y(-20) + d);
        for (var x = -20.0; x <= _lw + 20; x += 10) {
          path.lineTo(x, y(x) + d);
        }
        return path;
      }

      c.drawPath(
        edge(-5)
          ..lineTo(_lw + 20, h)
          ..lineTo(-20, h)
          ..close(),
        fillOf(shade(col, .8)),
      );
      c.drawPath(
        edge(0)
          ..lineTo(_lw + 20, h)
          ..lineTo(-20, h)
          ..close(),
        fillOf(col),
      );
      _stitch(c, edge(13), p.col('de'), 2.6, .6);
      marks(c, y);
      return rec.endRecording().toImageSync(_lw.toInt(), h.toInt());
    }

    final h1 = hill(330, 150, [(46, 2, 0), (20, 5, 1)], p.col('h1'), (c, y) {});
    final h2 = hill(390, 210, [(34, 3, 2), (16, 7, .4)], p.col('h2'), (c, y) {
      for (var i = 0; i < 6; i++) {
        final x = 120 + i * 262.0, yy = y(x);
        if (mode == RideMode.sport) {
          // Volcano peaks.
          c.drawPath(
            polyPath([
              Offset(x - 96, yy + 34),
              Offset(x - 24, yy - 86),
              Offset(x + 26, yy - 86),
              Offset(x + 104, yy + 34),
            ]),
            fillOf(p.col('h3')),
          );
          c.drawPath(
            polyPath([
              Offset(x - 24, yy - 86),
              Offset(x + 26, yy - 86),
              Offset(x + 4, yy - 70),
              Offset(x - 14, yy - 48),
              Offset(x - 34, yy - 68),
            ]),
            fillOf(p.col('g1')),
          );
        } else if (mode == RideMode.hyper || i.isOdd) {
          // Candy / windmill trees.
          final hh = 74 + (i * 37 % 30);
          c.drawRRect(
            rrect(x - 6, yy - hh, 12, hh + 16, 5),
            fillOf(p.col('so')),
          );
          for (final (rr, cc) in [
            (36.0, p.col('h3')),
            (27.0, mode == RideMode.hyper ? p.col('so') : p.col('g2')),
            (17.0, p.col('h3')),
            (8.0, p.col('g1')),
          ]) {
            c.drawCircle(Offset(x, yy - hh - 12), rr, fillOf(cc));
          }
        } else {
          // Windmill houses.
          c.drawPath(
            polyPath([
              Offset(x - 28, yy + 14),
              Offset(x - 20, yy - 66),
              Offset(x + 20, yy - 66),
              Offset(x + 28, yy + 14),
            ]),
            fillOf(p.col('so')),
          );
          c.drawPath(
            polyPath([
              Offset(x - 30, yy - 62),
              Offset(x, yy - 98),
              Offset(x + 30, yy - 62),
            ]),
            fillOf(p.col('ac')),
          );
          for (var k = 0; k < 4; k++) {
            c.save();
            c.translate(x, yy - 68);
            c.rotate(k * math.pi / 2 + .5 + i);
            c.drawRRect(rrect(4, -6, 46, 12, 4), fillOf(p.col('sun')));
            c.restore();
          }
          c.drawCircle(Offset(x, yy - 68), 6, fillOf(p.col('de')));
        }
      }
    });
    final h3 = hill(220, 96, [(18, 4, 1), (10, 9, 2)], p.col('h3'), (c, y) {
      for (var i = 0; i < 22; i++) {
        final x = r.nextDouble() * _lw,
            yy = y(x) + 10,
            s = 20 + r.nextDouble() * 22;
        c.drawPath(
          Path()
            ..moveTo(x - s, yy)
            ..quadraticBezierTo(x - s * .9, yy - s * 1.5, x, yy - s * 1.6)
            ..quadraticBezierTo(x + s * .9, yy - s * 1.5, x + s, yy),
          fillOf(shade(p.col('h3'), .72 + r.nextDouble() * .1)),
        );
      }
    });
    // Ground: a patchwork quilt under a grass scallop.
    final gr = () {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      for (var j = 0; j < 3; j++) {
        for (var i = 0; i < 20; i++) {
          final x = i * 80.0, y = 20 + j * 58.0;
          final col = [
            p.col('so'),
            p.col('sp'),
            shade(p.col('so'), 1.25),
            p.col('h3'),
            shade(p.col('sp'), 1.3),
          ][(i * 3 + j * 7 + (i * j) % 3) % 5];
          c.drawRect(Rect.fromLTWH(x, y, 81, 59), fillOf(col));
          _stitch(
            c,
            Path()..addRect(Rect.fromLTWH(x + 6, y + 6, 68, 46)),
            p.col('de'),
            2,
            .5,
          );
        }
      }
      // Grass scallop edge.
      c.drawRect(const Rect.fromLTWH(0, 4, _lw, 22), fillOf(p.col('g1')));
      for (var i = 0; i <= 40; i++) {
        c.drawCircle(
          Offset(i * 40, 24),
          17,
          fillOf(i.isOdd ? p.col('g1') : shade(p.col('g1'), .92)),
        );
      }
      for (var i = 0; i <= 40; i++) {
        _stitch(
          c,
          Path()..addArc(
            Rect.fromCircle(center: Offset(i * 40, 24), radius: 17),
            .3,
            math.pi - .6,
          ),
          p.col('de'),
          2.2,
          .7,
        );
      }
      return rec.endRecording().toImageSync(_lw.toInt(), 190);
    }();
    // A cloud sprite.
    final cloud = () {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      for (final (x, y, z) in [
        (60.0, 80.0, 38.0),
        (110.0, 58.0, 50.0),
        (165.0, 70.0, 44.0),
        (205.0, 88.0, 30.0),
      ]) {
        c.drawCircle(
          Offset(x, y),
          z,
          fillOf(Color.lerp(p.col('de'), p.col('s1'), night ? .62 : .1)!),
        );
      }
      return rec.endRecording().toImageSync(260, 130);
    }();
    // Toys to jump over, per land.
    final toys = <ui.Image>[];
    for (var k = 0; k < 3; k++) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      _toy(c, p, mode, k, r);
      toys.add(rec.endRecording().toImageSync(143, 143));
    }
    return _World(bg, h1, h2, h3, gr, cloud, toys);
  }

  /// A soft toy, by land and index.
  void _toy(Canvas c, Pal p, RideMode mode, int k, math.Random r) {
    final kinds = {
      RideMode.eco: ['cactus', 'snail', 'stump'],
      RideMode.normal: ['basket', 'cactus', 'yarn'],
      RideMode.sport: ['fire', 'stump', 'fire'],
      RideMode.hyper: ['gem', 'yarn', 'gem'],
      RideMode.reverse: ['yarn', 'stump', 'basket'],
    }[mode]![k];
    switch (kinds) {
      case 'cactus':
        c.drawRRect(rrect(38, 24, 54, 98, 18), fillOf(p.col('h3')));
        _stitch(
          c,
          Path()..addRRect(rrect(42, 28, 46, 90, 16)),
          p.col('g2'),
          1.8,
        );
      case 'fire':
        for (final (z, col) in [(1.0, p.col('ac')), (.68, p.col('g1'))]) {
          c.save();
          c.translate(65, 92);
          c.scale(z);
          c.drawPath(
            Path()
              ..moveTo(-32, 20)
              ..cubicTo(-46, -18, -20, -26, -20, -58)
              ..cubicTo(-4, -46, 0, -36, 4, -74)
              ..cubicTo(24, -48, 20, -34, 28, -46)
              ..cubicTo(46, -10, 40, 8, 32, 20)
              ..close(),
            fillOf(col),
          );
          c.restore();
        }
      case 'gem':
        for (final (x, h, w, col) in [
          (40.0, 58.0, 28.0, p.col('ac')),
          (92.0, 52.0, 26.0, p.col('so')),
          (65.0, 92.0, 36.0, p.col('g1')),
        ]) {
          c.drawPath(
            polyPath([
              Offset(x - w / 2, 122),
              Offset(x - w / 2, 122 - h * .7),
              Offset(x, 122 - h),
              Offset(x + w / 2, 122 - h * .7),
              Offset(x + w / 2, 122),
            ]),
            fillOf(col),
          );
        }
      case 'yarn':
        c.drawCircle(const Offset(64, 82), 40, fillOf(p.col('ac')));
        for (var kk = 0; kk < 4; kk++) {
          c.drawOval(
            Rect.fromCenter(
              center: const Offset(64, 82),
              width: 76,
              height: 22 + kk * 16.0,
            ),
            lineOf(shade(p.col('ac'), kk.isOdd ? .72 : 1.4), 3),
          );
        }
      case 'basket':
        c.drawPath(
          polyPath([
            const Offset(22, 66),
            const Offset(110, 66),
            const Offset(98, 122),
            const Offset(34, 122),
          ]),
          fillOf(p.col('so')),
        );
        for (final (x, y) in [(46.0, 58.0), (70.0, 50.0), (90.0, 60.0)]) {
          c.drawCircle(Offset(x, y), 18, fillOf(p.col('g1')));
        }
      default: // stump, snail
        c.drawPath(
          polyPath([
            const Offset(30, 122),
            const Offset(36, 66),
            const Offset(94, 66),
            const Offset(102, 122),
          ]),
          fillOf(p.col('so')),
        );
        c.drawOval(
          Rect.fromCenter(center: const Offset(65, 66), width: 60, height: 22),
          fillOf(shade(p.col('so'), 1.6)),
        );
        _stitch(
          c,
          Path()..addOval(
            Rect.fromCenter(
              center: const Offset(65, 66),
              width: 40,
              height: 15,
            ),
          ),
          p.col('sp'),
          1.8,
        );
    }
  }

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool night, double dt) {
    final p = blendMode(night ? _night : _day, times);
    _go.step(f, times.now, dt);
    final v = _go.v,
        sf = _go.share,
        t = times.now,
        dir = f.reverse ? -1 : 1,
        d = _go.dist * 36;
    final W = _worldOf(times.mode, night);

    c.drawImageRect(
      W.bg,
      const Rect.fromLTWH(0, 0, 1280, 768),
      const Rect.fromLTWH(0, 0, 1280, 768),
      Paint(),
    );
    // The sun, a sewn flower.
    c.save();
    c.translate(1000, 212);
    c.rotate(d * .0011 + t * .03);
    for (var i = 0; i < 14; i++) {
      c.rotate(2 * math.pi / 14);
      c.drawOval(
        Rect.fromCenter(center: const Offset(0, -76), width: 26, height: 50),
        fillOf(withA(p.col('sun'), .6)),
      );
    }
    c.drawCircle(Offset.zero, 58, fillOf(p.col('sun')));
    c.restore();
    // Clouds.
    for (var i = 0; i < 5; i++) {
      final cx = wrapD(i * 340 + 90 - d * .06 - t * 5, 1700) - 260,
          cy = const [150.0, 100.0, 210.0, 118.0, 176.0][i],
          z = const [.8, .62, .7, .95, .55][i];
      c.drawImageRect(
        W.cloud,
        const Rect.fromLTWH(0, 0, 260, 130),
        Rect.fromLTWH(cx, cy, 260 * z, 130 * z),
        Paint(),
      );
    }
    _layer(c, W.h1, d * .1, 336);
    _layer(c, W.h2, d * .24, 302);
    _layer(c, W.h3, d * .48, 470);

    // Air of each land.
    for (final q in _leaves) {
      final u = wrapD(q.$1 - d * .00052 * q.$3 - t * .012, 1),
          px = u * 1420 - 70,
          py = 120 + q.$2 * 420 + math.sin(t * 1.6 * q.$3 + q.$4) * 26,
          z = 6 + q.$3 * 4;
      if (times.mode == RideMode.sport) {
        c.drawCircle(
          Offset(px, wrapD(py - t * 70 * q.$3, 500) + 90),
          2 + q.$3 * 2.4,
          fillOf(withA(q.$3 > 1.1 ? p.col('sun') : p.col('g1'), .85)),
        );
      } else if (times.mode == RideMode.hyper) {
        final s = .5 + .5 * math.sin(t * 4 + q.$4);
        c.drawPath(
          star(Offset(px, py), z * (.7 + .6 * s), t + q.$4),
          fillOf(withA(q.$3 > 1.1 ? p.col('sun') : p.col('de'), .5 + .5 * s)),
        );
      } else {
        // Butterflies.
        c.save();
        c.translate(px, py);
        c.rotate(math.sin(t + q.$4) * .6);
        final fl = math
            .sin(t * (times.mode == RideMode.eco ? 9 : 2.4) + q.$4)
            .abs();
        for (final dd in [-1.0, 1.0]) {
          c.drawOval(
            Rect.fromCenter(
              center: Offset(dd * z * .6 * fl, 0),
              width: (z * .7 * fl + .6) * 2,
              height: z * 1.24,
            ),
            fillOf(withA(q.$3 > 1.1 ? p.col('ac') : p.col('sun'), .9)),
          );
        }
        c.drawRRect(
          rrect(-1.6, -z * .6, 3.2, z * 1.3, 1.6),
          fillOf(p.col('de')),
        );
        c.restore();
      }
    }

    // Dark cloud behind the number.
    c.save();
    c.translate(640, 286);
    c.scale(1, .56);
    c.drawCircle(
      Offset.zero,
      330,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          330,
          [withA(p.col('de'), .34), withA(p.col('de'), 0)],
          [.12, 1],
        ),
    );
    c.restore();

    // Ground, toys and buttons.
    _layer(c, W.gr, d, _dy - 10);
    final first = ((d - _dx) / _obg).floor() - 1, rr = lerpD(118, 236, sf);
    var nearH = 0.0;
    double arc(double dd, double h) =>
        dd.abs() < rr ? h * (1 - math.pow(dd / rr, 2)) : 0;
    for (var i = first; i < first + 5; i++) {
      final sx = i * _obg + 420 - d,
          kk = wrapD(i.toDouble(), 3).toInt(),
          high = wrapD(i.toDouble(), 4).toInt() == 2,
          h1 = high ? 150.0 : 112.0;
      if (sx > -160 && sx < 1440) {
        c.drawOval(
          Rect.fromCenter(center: Offset(sx, _dy + 2), width: 108, height: 16),
          fillOf(const Color(0x3D000000)),
        );
        final im = W.toys[kk];
        c.drawImageRect(
          im,
          const Rect.fromLTWH(0, 0, 143, 143),
          Rect.fromLTWH(
            sx - 72,
            _dy - 134 + math.sin(t * 3 + i) * 1.5,
            143,
            143,
          ),
          Paint(),
        );
      }
      nearH = math.max(nearH, arc(sx - _dx, h1));
      for (var b = 0; b < 5; b++) {
        final off = (b - 2) * rr * .42,
            bx = sx + off,
            by = _dy - 62 - arc(off, h1) - 26;
        final past = f.reverse ? bx > _dx + 4 : bx < _dx + 4;
        if (bx < -40 || bx > 1320) continue;
        if (!past) {
          _button(
            c,
            Offset(bx, by + math.sin(t * 3 + b) * 3),
            15,
            [p.col('ac'), p.col('sun'), p.col('so')][wrapD(
              (i + b).toDouble(),
              3,
            ).toInt()],
          );
        }
      }
    }

    // Pim.
    c.save();
    c.translate(_dx, _dy - nearH + (f.parked ? 10 * _pk(f) : 0));
    c.scale(1.16);
    _pim(
      c,
      p,
      d * .052,
      nearH > 6 ? 1 : 0,
      v,
      f.reverse,
      t,
      f.parked && _pk(f) > .9,
    );
    c.restore();

    // Front tufts.
    for (var i = 0; i < 9; i++) {
      final px = wrapD(i * 210 - d * 1.55, 1890) - 140, s = 30 + (i * 17 % 22);
      for (var k = -2; k <= 2; k++) {
        c.drawPath(
          Path()
            ..moveTo(px + k * 13 - 9, 774)
            ..quadraticBezierTo(
              px + k * 18 - 3,
              768 - s * .5,
              px + k * 22 + clampD(v / 90, 0, 1) * -10,
              768 - s - (2 - k.abs()).abs() * 7,
            )
            ..quadraticBezierTo(
              px + k * 18 + 9,
              768 - s * .4,
              px + k * 13 + 11,
              774,
            ),
          fillOf(shade(p.col('g2'), .72)),
        );
      }
    }

    _number(c, f, p, times, sf, t, dir.toDouble());
    _tags(c, f, p);
    _cards(c, f, p);

    turnSignal(
      c,
      SignalStyle.needle,
      const Offset(306, 238),
      -1,
      f.turnLeft,
      t,
      66,
    );
    turnSignal(
      c,
      SignalStyle.needle,
      const Offset(974, 238),
      1,
      f.turnRight,
      t,
      66,
    );
  }

  double _pk(RideFrame f) => f.parked && f.speed < .5 ? 1 : 0;

  void _layer(Canvas c, ui.Image img, double o, double y) {
    final s = wrapD(o, _lw);
    c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, _lw, img.height.toDouble()),
      Rect.fromLTWH(-s, y, _lw, img.height.toDouble()),
      Paint(),
    );
    if (s > _lw - 1280) {
      c.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, _lw, img.height.toDouble()),
        Rect.fromLTWH(_lw - s, y, _lw, img.height.toDouble()),
        Paint(),
      );
    }
  }

  /// The lock screen's land: sky, sewn sun, clouds and three rows of hills.
  void land(Canvas c, bool night, double t, Offset sun, double roll) {
    final w = _worldOf(RideMode.normal, night),
        p = _palOf(RideMode.normal, night);
    c.drawImageRect(
      w.bg,
      const Rect.fromLTWH(0, 0, 1280, 768),
      const Rect.fromLTWH(0, 0, 1280, 768),
      Paint(),
    );
    c.save();
    c.translate(sun.dx, sun.dy);
    c.rotate(t * .06);
    for (var i = 0; i < 14; i++) {
      c.rotate(2 * math.pi / 14);
      c.drawOval(
        Rect.fromCenter(center: const Offset(0, -76), width: 26, height: 50),
        fillOf(withA(p.col('sun'), .6)),
      );
    }
    c.drawCircle(Offset.zero, 58, fillOf(p.col('sun')));
    c.restore();
    for (var i = 0; i < 4; i++) {
      final x = wrapD(i * 420 + 60 - t * 9, 1700) - 260,
          z = const [.7, .5, .62, .85][i];
      c.drawImageRect(
        w.cloud,
        const Rect.fromLTWH(0, 0, 260, 130),
        Rect.fromLTWH(x, const [-6.0, 2.0, 20.0, -24.0][i], 260 * z, 130 * z),
        Paint(),
      );
    }
    _layer(c, w.h1, roll * .1, 356);
    _layer(c, w.h2, roll * .24, 330);
    _layer(c, w.h3, roll * .5, 468);
    c.drawRect(
      const Rect.fromLTWH(0, 640, 1280, 128),
      fillOf(p.col('h3')),
    );
  }

  /// Pim with his feet at the origin: asleep, standing, running at [v] or
  /// in the [air].
  void pim(
    Canvas c,
    bool night,
    double t, {
    double v = 0,
    double air = 0,
    bool sleep = false,
  }) => _pim(
    c,
    _palOf(RideMode.normal, night),
    t * 16,
    air,
    v,
    false,
    t,
    sleep,
  );

  /// A sewn button.
  void button(Canvas c, Offset o, double r, Color col) => _button(c, o, r, col);

  /// Stitches along [p].
  void sew(Canvas c, Path p, Color col, double w) => _stitch(c, p, col, w, .9);

  void _button(Canvas c, Offset o, double r, Color col) {
    c.drawCircle(o + Offset(0, r * .16), r, fillOf(shade(col, .72)));
    c.drawCircle(o, r * .9, fillOf(col));
    c.drawCircle(o, r * .68, lineOf(shade(col, 1.4), r * .13));
    for (final (u, v) in [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      c.drawCircle(
        o + Offset(u * r * .24, v * r * .24),
        r * .12,
        fillOf(shade(col, .4)),
      );
    }
  }

  /// Pim, facing right, feet at the origin.
  void _pim(
    Canvas c,
    Pal p,
    double run,
    double air,
    double v,
    bool back,
    double t,
    bool sleep,
  ) {
    final bob = air > .02
        ? 0.0
        : math.sin(run).abs() * 5 * clampD(v / 12, 0, 1);
    final lean =
        clampD(v / 108, 0, 1) * .24 +
        (air > .02 ? -.1 : 0) -
        clampD(_go.accel / 60, -.2, .2);
    const ye = Color(0xFFFFCE34),
        or = Color(0xFFFF8022),
        wh = Color(0xFFFFFCF0),
        ink = Color(0xFF2C1C22);
    final y1 = -54 - bob;
    // Legs and boots.
    for (final s in [1, 0]) {
      final a = run + s * math.pi;
      final sw = air > .02
          ? (s == 1 ? .7 : -.5)
          : math.sin(a) * clampD(v / 10, 0, 1) * .95;
      final fx = (s == 1 ? 7.0 : -7.0) + math.sin(sw) * 25,
          fy =
              -math.max(0, math.cos(a)) *
                  15 *
                  clampD(v / 12, 0, 1) *
                  (air > .02 ? 0 : 1) -
              (air > .02 ? 8 + s * 9 : 0);
      c.drawLine(
        Offset(s == 1 ? 6 : -7, y1 + 24),
        Offset(fx, fy - 9),
        lineOf(or, 7),
      );
      c.save();
      c.translate(fx, fy);
      c.rotate(air > .02 ? .45 : -sw * .32);
      c.drawRRect(
        rrect(-9, -15, 17, 15, 5),
        fillOf(shade(p.col('ac'), s == 1 ? .72 : 1)),
      );
      c.drawRRect(
        rrect(-9, -7, 26, 9, 4.5),
        fillOf(shade(p.col('ac'), s == 1 ? .72 : 1)),
      );
      c.restore();
    }
    c.save();
    c.translate(0, y1);
    c.rotate(lean);
    // Scarf streaming.
    final l = 34 + clampD(v / 108, 0, 1) * 74, pt = <Offset>[];
    for (var i = 0; i <= 10; i++) {
      final u = i / 10;
      pt.add(
        Offset(
          -10 - u * l,
          -26 +
              math.sin(t * (6 + v * .13) - u * 5) *
                  (3 + 13 * u * clampD(v / 40 + .15, 0, 1)) +
              u * (1 - clampD(v / 30, 0, 1)) * 30,
        ),
      );
    }
    _scarf(c, pt, shade(p.col('ac'), .8));
    // Tail, body, tummy.
    c.drawPath(
      Path()
        ..moveTo(-26, 2)
        ..quadraticBezierTo(-52, -12, -50, -24)
        ..quadraticBezierTo(-36, -20, -22, -12)
        ..close(),
      fillOf(shade(ye, .84)),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(0, 4), width: 68, height: 56),
      fillOf(ye),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(10, 12), width: 40, height: 32),
      fillOf(shade(ye, 1.55)),
    );
    // Parcel bag.
    c.drawLine(
      const Offset(14, -20),
      const Offset(-20, 10),
      lineOf(const Color(0xFF7A4426), 4.5),
    );
    c.drawRRect(rrect(-38, 2, 30, 23, 5), fillOf(const Color(0xFF96562E)));
    c.drawRRect(rrect(-38, 2, 30, 10, 5), fillOf(const Color(0xFFB87040)));
    // Wing.
    final flap = air > .02
        ? math.sin(t * 30) * .8 - .6
        : math.sin(run * 2) * .16 * clampD(v / 20, 0, 1) + .1;
    c.save();
    c.translate(-2, -4);
    c.rotate(flap);
    c.drawPath(
      Path()
        ..moveTo(8, -7)
        ..quadraticBezierTo(-14, -14, -32, 4)
        ..quadraticBezierTo(-14, 18, 6, 9)
        ..close(),
      fillOf(shade(ye, .8)),
    );
    c.restore();
    // Head with scooter helmet.
    c.save();
    c.translate(14, -42);
    if (back) c.scale(-1, 1);
    c.rotate(-lean * .8);
    c.drawCircle(Offset.zero, 25, fillOf(ye));
    // Beak.
    c.drawPath(
      Path()
        ..moveTo(17, -5)
        ..quadraticBezierTo(38, -8, 47, 2)
        ..quadraticBezierTo(38, 8, 18, 8)
        ..close(),
      fillOf(or),
    );
    // Helmet.
    c.drawpath2(p.col('de'));
    // Eye.
    final blink = (t % 3.7) < .12 || sleep;
    c.drawCircle(const Offset(10, -3), 7.6, fillOf(wh));
    if (blink) {
      c.drawLine(const Offset(4, -2), const Offset(16, -2), lineOf(ink, 2.6));
    } else {
      c.drawCircle(const Offset(12, -3), 4.4, fillOf(ink));
      c.drawCircle(const Offset(13.6, -4.8), 1.5, fillOf(wh));
    }
    c.restore();
    c.restore();
  }

  void _scarf(Canvas c, List<Offset> pt, Color col) {
    final path = Path()..moveTo(pt.first.dx, pt.first.dy - 7);
    for (final o in pt) {
      path.lineTo(o.dx, o.dy - 7);
    }
    for (var i = pt.length - 1; i >= 0; i--) {
      path.lineTo(pt[i].dx, pt[i].dy + 7);
    }
    c.drawPath(path..close(), fillOf(col));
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

  void _number(
    Canvas c,
    RideFrame f,
    Pal p,
    LayoutTimes times,
    double sf,
    double t,
    double dir,
  ) {
    final s = speedOrState(f), fz = s.length > 2 ? 150.0 : 180.0;
    // Stuffed felt: shadow, dark edge, bright face, dashed stitch.
    final z =
        1 +
        .07 *
            (1 - easeOut(clampD(_tenHold(f, t) / .35, 0, 1))) *
            clampD(f.speed / 10, 0, 1);
    c.save();
    c.translate(640, 276);
    c.scale(1 / z, z);
    _text.cap(c, s, 4, 13, size: fz, color: const Color(0x42000000));
    _text.cap(c, s, 0, 7, size: fz, color: shade(p.col('de'), .72));
    _text.cap(c, s, 0, 0, size: fz, color: p.col('de'));
    _text.cap(c, s, 0, 0, size: fz, color: const Color(0xFFFFFFFF));
    c.restore();
  }

  void _tags(Canvas c, RideFrame f, Pal p) {
    void patch(Offset o, double w, double h, Color col, Color s, double r) {
      c.drawRRect(
        rrect(o.dx - w / 2 + 2, o.dy - h / 2 + 5, w, h, r),
        fillOf(const Color(0x42000000)),
      );
      c.drawRRect(rrect(o.dx - w / 2, o.dy - h / 2, w, h, r), fillOf(col));
      _stitch(
        c,
        Path()..addRRect(
          rrect(
            o.dx - w / 2 + 6,
            o.dy - h / 2 + 6,
            w - 12,
            h - 12,
            math.max(2, r - 5),
          ),
        ),
        s,
        2.2,
        .8,
      );
    }

    final nm = modeWord(f.mode);
    final nw = _text.width(nm, 25) + 46;
    patch(
      const Offset(640, 120),
      nw,
      44,
      p.col('ac'),
      p.col('de').computeLuminance() > .6 ? p.col('de') : p.col('s1'),
      18,
    );
    _text.cap(
      c,
      nm,
      640,
      120,
      size: 25,
      color: p.col('ac').computeLuminance() > .6
          ? p.col('de')
          : const Color(0xFFFFFFFF),
    );
    final s = speedOrState(f);
    final u = f.reverse
        ? '${f.speed.round()} km/h'
        : int.tryParse(s) == null
        ? unitWord(f)
        : 'km/h';
    _text.cap(c, u, 640, 418, size: 27, color: p.col('de'));
  }

  void _cards(Canvas c, RideFrame f, Pal p) {
    var left = 0, right = 0;
    for (final r in readingsOf(f)) {
      final i = r.left ? left++ : right++;
      final cx = r.left ? 128.0 : 1144.0,
          cy = const [332.0, 446.0][i],
          h = r.share == null ? 92.0 : 106.0;
      c.drawRRect(
        rrect(cx - 90 + 2, cy - h / 2 + 5, 180, h, 14),
        fillOf(const Color(0x42000000)),
      );
      c.drawRRect(
        rrect(cx - 90, cy - h / 2, 180, h, 14),
        fillOf(p.col('card')),
      );
      _stitch(
        c,
        Path()..addRRect(rrect(cx - 84, cy - h / 2 + 6, 168, h - 12, 9)),
        p.col('ac'),
        2.2,
        .8,
      );
      _text.cap(
        c,
        r.value,
        cx,
        cy + (r.share == null ? -13 : -24),
        size: 28,
        color: p.col('ci'),
      );
      _text.cap(
        c,
        r.label,
        cx,
        cy + (r.share == null ? 18 : 6),
        size: 17,
        color: p.col('ci'),
      );
      if (r.share case final q?) {
        for (var k = 0; k < 8; k++) {
          _button(
            c,
            Offset(cx - 63 + k * 18, cy + 33),
            7.4,
            k < (q * 8).round()
                ? (r.low ? const Color(0xFFE62820) : p.col('ac'))
                : Color.lerp(p.col('card'), p.col('ci'), .28)!,
          );
        }
      }
    }
  }
}

extension on Canvas {
  // Helmet cap for Pim, a filled arc shell.
  void drawpath2(Color col) {
    drawPath(
      Path()
        ..moveTo(-1, -4)
        ..arcTo(
          Rect.fromCircle(center: const Offset(-1, -4), radius: 28),
          math.pi * .93,
          math.pi,
          false,
        )
        ..quadraticBezierTo(10, -11, -4, -8)
        ..quadraticBezierTo(-14, -2, -17, 14)
        ..quadraticBezierTo(-27, 10, -29, 1)
        ..close(),
      Paint()..color = col,
    );
  }
}

class _World {
  _World(this.bg, this.h1, this.h2, this.h3, this.gr, this.cloud, this.toys);
  final ui.Image bg, h1, h2, h3, gr, cloud;
  final List<ui.Image> toys;

  void dispose() {
    for (final i in [bg, h1, h2, h3, gr, cloud, ...toys]) {
      i.dispose();
    }
  }
}

/// The Normal colours, for the lock screen.
Pal duckPal(bool night) => (night ? _night : _day)[RideMode.normal]!;
