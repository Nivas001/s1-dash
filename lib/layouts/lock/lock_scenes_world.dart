import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../duck_painter.dart';
import '../hole_painter.dart';
import '../layout_batch.dart';
import '../layout_kit.dart';
import '../other_painter.dart';
import '../pinball_painter.dart';
import '../theme_base.dart';
import '../truck_painter.dart';
import 'lock_scene.dart';

/// The lock screens of Black Hole, Horn OK, Multiball, Other Side and
/// Duck Dash.

const _white = Color(0xFFFFFFFF);

/// Black Hole: it turns, and waits, faster with every digit. The unlock
/// swallows the lock screen whole, keypad and clock and all.
class HoleLock extends LockScene {
  final _art = HoleArt();

  @override
  LockLook look(bool night) {
    return const LockLook(
      ink: Color(0xFFFFEBD0),
      accent: Color(0xFFFF8A3C),
      plate: Color(0xFF1C0A08),
      keyInk: Color(0xFFFFE6C4),
      dark: true,
      family: boardFont,
      clock: 156,
      keySize: 54,
    );
  }

  void _space(Canvas c, bool n) {
    // Mirrored, so its planet hangs clear of the clock.
    c.save();
    c.translate(1280, 0);
    c.scale(-1, 1);
    _art.space(c, n);
    c.restore();
    for (var i = 0; i < 36; i++) {
      final a = .5 + .5 * math.sin(t * (1 + hash1(i) * 2) + i * 3);
      fillCircle(c, Offset(hash1(i + 50) * 1280, hash1(i + 90) * 768), .8 + 1.8 * a, withA(_white, .75 * a));
    }
  }

  @override
  void draw(Canvas c, bool night) {
    _space(c, night);
    _art.heart(c, night, t, dt, at: lockStage, scale: .56 + .02 * beat, rush: .1 + .5 * share + .5 * beat);
  }

  static const _nx = 32, _ny = 20;
  final _bits = PieceBatch(_nx * _ny);

  @override
  double get opensAt => 1.0;

  @override
  void open(Canvas c, bool night, double u) {
    final img = still(night);
    final o = Offset.lerp(lockStage, lockMid, easeIO(part(u, .2, 1.3)))!;
    // Every point of the screen winds in, the near ones first.
    final grid = <Offset>[], light = <double>[];
    for (var j = 0; j <= _ny; j++) {
      for (var i = 0; i <= _nx; i++) {
        final p = Offset(i * 1280 / _nx, j * 768 / _ny), d = p - lockStage;
        final r = d.distance, k = part(u - r / 1150, .3, 1.55);
        // It only follows the hole once the hole has hold of it.
        final to = Offset.lerp(lockStage, o, smoothD(k * 2.2))!;
        final e = k * k * (3 - 2 * k), q = r * math.pow(1 - e, 1.5), a = d.direction + 2.9 * e * e;
        grid.add(to + Offset(math.cos(a), math.sin(a)) * q.toDouble());
        light.add(1 - .55 * e);
      }
    }
    for (var j = 0; j < _ny; j++) {
      for (var i = 0; i < _nx; i++) {
        final n = j * (_nx + 1) + i;
        final a = grid[n], b = grid[n + 1], d = grid[n + _nx + 2], e = grid[n + _nx + 1];
        if ((a - o).distance < 2 && (d - o).distance < 2) continue;
        _bits.add(Rect.fromLTWH(i * 1280 / _nx, j * 768 / _ny, 1280 / _nx, 768 / _ny), a, b, d, e, light[n]);
      }
    }
    _bits.flush(c, img);
    final gone = easeIO(part(u, 2.25, 2.7));
    if (gone < 1) {
      _art.heart(c, night, t, dt, at: o, scale: (.56 + .34 * part(u, .2, 1.4)) * (1 - gone) + .001, rush: 1 + u);
    }
    // It closes with a ring of light.
    final ring = part(u, 2.45, 2.95);
    if (ring > 0 && ring < 1) {
      c.drawCircle(o, 30 + easeOut(ring) * 720, lineOf(withA(const Color(0xFFFFE2B0), 1 - ring), 26 * (1 - ring) + 1));
      glow(c, o, 160 * (1 - ring), _white, 1 - ring);
    }
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = holePal(night), o = Offset(s / 2, s / 2);
    c.drawCircle(
      o,
      s / 2 - 1,
      Paint()
        ..shader = ui.Gradient.radial(o, s / 2, [
          const Color(0xFF060203),
          const Color(0xFF140604),
          down ? p.col('d1') : withA(p.col('d2'), .8),
        ], [0, down ? .5 : .76, 1]),
    );
    strokeArc(c, o, s / 2 - 4, math.pi * .9, math.pi * .9, 2.5, withA(p.col('d1'), down ? 1 : .8));
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}

/// Horn OK: the painted back doors of a lorry, shut. The flower turns and
/// opens with the digits; the unlock drops the padlock and swings the doors.
class TruckLock extends LockScene {
  final _art = TruckArt();

  @override
  LockLook look(bool night) {
    final p = truckPal(night);
    return LockLook(
      ink: night ? const Color(0xFFFFEFB8) : const Color(0xFF5A0F10),
      accent: night ? p.col('ye') : p.col('re'),
      plate: night ? const Color(0xFF2A0A04) : const Color(0xFFFFFAE4),
      keyInk: p.col('ci'),
      dark: night,
      family: truckFont,
      clock: 112,
    );
  }

  ui.Image _doors(bool n) => bake('doors$n', 1280, 768, (c) {
    final p = truckPal(n), dk = p.col('dk');
    c.drawRect(lockRect, fillOf(dk));
    for (final x in const [0.0, 640.0]) {
      c.save();
      c.clipRect(Rect.fromLTWH(x + 3, 0, 634, 768));
      c.drawRect(
        Rect.fromLTWH(x, 0, 640, 768),
        Paint()..shader = linearV(0, 768, [p.col('b1'), p.col('b2')]),
      );
      // Sun rays from the flower, and from behind the keypad.
      final o = x == 0 ? lockStage : lockPad, rays = Path();
      for (var i = 0; i < 20; i++) {
        final a = i * math.pi / 10;
        rays
          ..moveTo(o.dx, o.dy)
          ..lineTo(o.dx + math.cos(a) * 900, o.dy + math.sin(a) * 900)
          ..lineTo(o.dx + math.cos(a + .15) * 900, o.dy + math.sin(a + .15) * 900)
          ..close();
      }
      c.drawPath(rays, fillOf(withA(p.col('ray'), n ? .13 : .5)));
      // A border of painted triangles and lines.
      final m = Rect.fromLTWH(x + 14, 62, 612, 692);
      c.drawRRect(RRect.fromRectAndRadius(m, const Radius.circular(22)), lineOf(p.col('re'), 16));
      c.drawRRect(RRect.fromRectAndRadius(m, const Radius.circular(22)), lineOf(p.col('ye'), 5));
      c.drawRRect(RRect.fromRectAndRadius(m.deflate(14), const Radius.circular(14)), lineOf(p.col('gr'), 4));
      c.restore();
    }
    // The board over the doors.
    c.drawRect(const Rect.fromLTWH(0, 0, 1280, 52), fillOf(p.col('re')));
    for (var i = 0; i < 40; i++) {
      c.drawPath(
        polyPath([Offset(i * 32, 52), Offset(i * 32 + 32, 52), Offset(i * 32 + 16, 38)]),
        fillOf([p.col('ye'), p.col('gr'), p.col('wh'), p.col('pk')][i % 4]),
      );
    }
    capText(c, n ? 'Use Dipper At Night' : 'Horn OK Please', 640, 21, size: 30, color: n ? p.col('ye') : p.col('wh'), family: truckFont);
    for (final x in const [52.0, 588.0, 692.0, 1228.0]) {
      for (final y in const [106.0, 712.0]) {
        // Roses in the corners that no words or keys reach.
        if (x == 52.0 && y == 712.0) continue;
        for (final a in const [.7, 2.3, 3.9, 5.4]) {
          _art.leaf(c, n, Offset(x, y), a, .8);
        }
        _art.rose(c, n, Offset(x, y), .72, y < 400 ? 'pk' : 'ye');
      }
    }
    // Hinges.
    for (final y in const [180.0, 590.0]) {
      for (final x in const [0.0, 1252.0]) {
        c.drawRRect(rrect(x, y, 28, 74, 6), fillOf(shade(dk, .7)));
        for (final dy in const [14.0, 37.0, 60.0]) {
          fillCircle(c, Offset(x + 14, y + dy), 5, p.col('ye'));
        }
      }
    }
  });

  void _flower(Canvas c, bool n, double grow) {
    final p = truckPal(n);
    _art.wheel(c, n, lockStage, 128 + 10 * share + 8 * beat + grow, t * .22 + digits * .26);
    final r = 46.0 + grow * .3;
    fillCircle(c, lockStage, r + 5, p.col('ye'));
    fillCircle(c, lockStage, r, p.col('ct'));
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6, on = (i + (t * 5).floor()) % 3 == 0;
      final o = lockStage + Offset(math.cos(a), math.sin(a)) * (r - 7);
      fillCircle(c, o, 3.4, on ? const Color(0xFFFFFBE0) : p.col('re'));
    }
    c.save();
    c.translate(lockStage.dx, lockStage.dy);
    c.rotate(math.sin(t * 1.7) * .06);
    capText(c, 'OK', 0, 0, size: 36, color: p.col('num'), family: truckFont);
    c.restore();
  }

  void _marigolds(Canvas c, bool n) {
    for (var s = 0; s < 8; s++) {
      for (var k = 0; k <= 9; k++) {
        final u = k / 9, sway = math.sin(t * 1.3 + s) * 5 * math.sin(u * math.pi);
        final o = Offset(s * 160 + u * 160 + sway, 58 + math.sin(u * math.pi) * 24);
        final col = (k + s).isOdd ? const Color(0xFFFF8E14) : const Color(0xFFFFCE2C);
        fillCircle(c, o + const Offset(0, 2), 8, shade(col, n ? .6 : .76));
        fillCircle(c, o, 5.4, shade(col, n ? .95 : 1.2));
      }
    }
  }

  void _hasp(Canvas c, bool n, double spring, double drop) {
    if (drop >= 1) return;
    final p = truckPal(n), dk = p.col('dk');
    c.save();
    c.translate(0, drop * drop * 520);
    c.translate(640, 384);
    c.rotate(math.sin(t * 2.1) * .05 * (1 - spring) + drop * 1.1);
    c.translate(-640, -384);
    padlock(c, const Offset(640, 392), 92, spring, dk, p.col('ye'));
    padlock(c, const Offset(640, 392), 82, spring, n ? const Color(0xFFD8A030) : const Color(0xFFE8B030), dk);
    c.restore();
  }

  void _front(Canvas c, bool n, double grow) {
    c.drawImage(_doors(n), Offset.zero, Paint());
    _flower(c, n, grow);
    _marigolds(c, n);
    for (final (x, w) in const [(588.0, 52.0), (640.0, 52.0)]) {
      c.drawRRect(rrect(x, 352, w, 22, 5), fillOf(shade(truckPal(n).col('dk'), .8)));
    }
  }

  @override
  void draw(Canvas c, bool night) {
    _front(c, night, 0);
    _hasp(c, night, 0, 0);
  }

  /// The lock screen as it stood, but for the padlock, which falls by itself.
  void _unhasped(Canvas c, bool n) {
    _front(c, n, 0);
    if (shot == null) return;
    fadeKeys(c, 0);
    c.save();
    c.clipRect(const Rect.fromLTRB(586, 330, 694, 450));
    _front(c, n, 0);
    c.restore();
  }

  @override
  double get opensAt => .95;

  @override
  void open(Canvas c, bool night, double u) {
    final p = truckPal(night), swing = easeIO(part(u, .85, 2.7));
    if (swing <= 0) {
      _unhasped(c, night);
    } else if (swing < 1) {
      final img = bake('open', 1280, 768, (k) => _unhasped(k, night));
      for (final left in const [true, false]) {
        c.save();
        // Both seen from the middle, so they swing clear of each other.
        final m = Matrix4.translationValues(640, 384, 0)
          ..multiply(Matrix4.identity()..setEntry(3, 2, .0009))
          ..translateByDouble(left ? -640 : 640, 0, 0, 1)
          ..rotateY((left ? 1 : -1) * swing * 1.56)
          ..translateByDouble(left ? 0 : -1280, -384, 0, 1);
        c.transform(m.storage);
        final half = Rect.fromLTWH(left ? 0 : 640, 0, 640, 768);
        c.drawImageRect(
          img,
          Rect.fromLTWH(half.left * img.width / 1280, 0, img.width / 2, img.height.toDouble()),
          half,
          Paint()..filterQuality = FilterQuality.medium,
        );
        c.drawRect(half, fillOf(withA(const Color(0xFF000000), .5 * swing)));
        // The door's own thickness, at its free edge.
        c.drawRect(Rect.fromLTWH(left ? 628 : 640, 0, 12, 768), fillOf(withA(p.col('ye'), part(swing, 0, .12))));
        c.restore();
      }
    }
    _hasp(c, night, easeBack(part(u, .12, .4)), part(u, .5, 1.0));
    // Petals blow out of the gap.
    for (var i = 0; i < 54; i++) {
      final k = part(u - hash1(i) * .5, .85, 2.6);
      if (k <= 0 || k >= 1) continue;
      final a = hash1(i + 200) * 2 * math.pi, r = easeOut(k) * (240 + 620 * hash1(i + 300));
      c.save();
      c.translate(640 + math.cos(a) * r, 380 + math.sin(a) * r * .7 + k * k * 170);
      c.rotate(a + u * 5 * (hash1(i + 7) - .5));
      final z = 8 + 10 * hash1(i + 400);
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: z * 2, height: z * (.3 + .7 * math.sin(u * 7 + i).abs())),
        fillOf(withA([const Color(0xFFFF8E14), const Color(0xFFFFCE2C), p.col('pk'), p.col('re')][i % 4], (1 - k) * 2)),
      );
      c.restore();
    }
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = truckPal(night), o = Offset(s / 2, s / 2);
    final rim = Path();
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8;
      rim.addOval(Rect.fromCircle(center: o + Offset(math.cos(a), math.sin(a)) * (s / 2 - 10), radius: 10));
    }
    c.drawPath(rim, fillOf(down ? p.col('ye') : p.col('re')));
    fillCircle(c, o, s / 2 - 9, p.col('ye'));
    fillCircle(c, o, s / 2 - 13, down ? shade(p.col('ye'), .9) : (night ? const Color(0xFF541408) : const Color(0xFFFFFAE4)));
    c.drawCircle(o, s / 2 - 18, lineOf(p.col('gr'), 2));
  }

  @override
  Path get dot => _dot;
  static final _dot = star(const Offset(12, 12), 13, 0, 6);

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}

/// Multiball: the table in attract mode, a ball kept up between three
/// bumpers. The unlock fires three balls, and they smash the screen.
class PinballLock extends LockScene {
  final _art = PinballArt();

  static const _bumps = [Offset(250, 408), Offset(400, 356), Offset(550, 408)];

  @override
  LockLook look(bool night) => const LockLook(
    ink: Color(0xFFFFB63C),
    accent: Color(0xFFFFE24A),
    plate: Color(0xFF200A08),
    keyInk: Color(0xFFFFF0D0),
    low: Color(0xFFFFF0D0),
    dark: true,
    family: roarFont,
    clock: 120,
    keySize: 42,
  );

  void _table(Canvas c, bool n) {
    final p = pinballPal(n);
    _art.table(c, n);
    c.drawRect(lockRect, fillOf(const Color(0x80100204)));
    // The dot display behind the clock.
    c.drawRRect(rrect(62, 76, 660, 208, 20), fillOf(const Color(0xFFE8E4DC)));
    c.drawRRect(rrect(68, 82, 648, 196, 15), fillOf(const Color(0xFF1A0808)));
    final dots = bake('dots', 648, 196, (k) {
      final path = Path();
      for (var y = 6.0; y < 192; y += 8) {
        for (var x = 6.0; x < 644; x += 8) {
          path.addRect(Rect.fromLTWH(x, y, 4, 4));
        }
      }
      k.drawPath(path, fillOf(const Color(0x2EFFA824)));
    });
    c.drawImage(dots, const Offset(68, 82), Paint());
    c.drawRRect(rrect(72, 502, 560, 192, 18), fillOf(const Color(0xB3180604)));
    c.drawRRect(rrect(740, 76, 440, 612, 26), fillOf(const Color(0x99180604)));
    // A chaser of lamps round the keys.
    for (var i = 0; i < 46; i++) {
      final m = (Path()..addRRect(rrect(740, 76, 440, 612, 26))).computeMetrics().first;
      final o = m.getTangentForOffset(m.length * i / 46)!.position;
      final on = (i + (t * 7).floor()) % 4 == 0;
      if (on) glow(c, o, 13, p.col('ring'), .8);
      fillCircle(c, o, 5, on ? const Color(0xFFFFFBE0) : const Color(0xFF7A3A18));
    }
  }

  /// A hop's place between two bumpers.
  (Offset, int, double) _hop() {
    final s = t * (1.15 + .5 * share), i = s.floor(), q = s - i;
    const way = [0, 1, 2, 1];
    final a = _bumps[way[i % 4]], b = _bumps[way[(i + 1) % 4]];
    return (Offset.lerp(a, b, q)! - Offset(0, 62 + 74 * math.sin(q * math.pi)), way[i % 4], q);
  }

  void _play(Canvas c, bool n) {
    final p = pinballPal(n);
    final (ball, hit, q) = _hop();
    for (final (i, b) in _bumps.indexed) {
      final h = math.max(i == hit ? math.exp(-q * 6) : 0.0, beat * .8), r = 46.0;
      fillCircle(c, b + const Offset(10, 16), r * 1.1, const Color(0x66000000));
      glow(c, b, r * (1.4 + .9 * h), p.col('ring'), .4 + .6 * h);
      fillCircle(c, b, r * 1.12, Color.lerp(shade(p.col('ring'), .8), _white, h)!);
      final o = b - Offset(0, 16 - 9 * h);
      fillCircle(c, o + const Offset(0, 5), r * .98, shade(p.col('bump'), .4));
      fillCircle(c, o, r * .96, p.col('bump'));
      c.drawCircle(o, r * .8, lineOf(p.col('cap'), 3.4));
      c.drawPath(star(o, r * .62, t * (i.isOdd ? -.6 : .6)), fillOf(p.col('cap')));
      fillCircle(c, o, r * .17, p.col('ring'));
    }
    _art.ball(c, ball, 17);
  }

  @override
  void draw(Canvas c, bool night) {
    _table(c, night);
    _play(c, night);
  }

  /// Where ball [b] is at [u]: straight runs between the walls.
  static const _paths = [
    [Offset(400, 330), Offset(40, 90), Offset(620, 20), Offset(1240, 420), Offset(700, 748), Offset(120, 560), Offset(-120, 380)],
    [Offset(400, 330), Offset(900, 30), Offset(1250, 200), Offset(820, 740), Offset(300, 420), Offset(40, 720), Offset(-60, 900)],
    [Offset(400, 330), Offset(330, 740), Offset(980, 560), Offset(1240, 740), Offset(960, 120), Offset(420, 120), Offset(200, -120)],
  ];

  static Offset _ball(int b, double u) {
    final s = part(u, .55, 2.45) * 6, i = s.floor().clamp(0, 5);
    return Offset.lerp(_paths[b][i], _paths[b][i + 1], s - i)!;
  }

  static const _nx = 16, _ny = 10;

  /// When each tile is struck, worked out once.
  static final _struck = () {
    final at = List.filled(_nx * _ny, 2.35);
    for (var n = 0; n < at.length; n++) {
      final o = Offset((n % _nx + .5) * 80, (n ~/ _nx + .5) * 76.8);
      var best = 400.0;
      for (var u = .6; u < 2.3; u += .02) {
        for (var b = 0; b < 3; b++) {
          final d = (_ball(b, u) - o).distance;
          // Close passes knock it out; a tile no ball comes near goes late.
          if (d < 96) {
            at[n] = math.min(at[n], u + d * .0012);
          }
          best = math.min(best, d);
        }
      }
      if (at[n] > 2.3) at[n] = 1.75 + math.min(.35, best * .0012) + hash1(n) * .15;
    }
    return at;
  }();

  final _bits = PieceBatch(_nx * _ny);

  @override
  double get opensAt => 1.0;

  @override
  void open(Canvas c, bool night, double u) {
    final img = still(night);
    if (u < .55) {
      draw(c, night);
      fadeKeys(c, 0);
      final f = part(u, .05, .5);
      glow(c, _bumps[1], 60 + 200 * f, const Color(0xFFFFF0B0), .8 * math.sin(f * math.pi));
    } else {
      for (final falling in const [false, true]) {
        for (var n = 0; n < _nx * _ny; n++) {
          final e = u - _struck[n];
          if (falling != e > 0 || e > .8) continue;
          final src = Rect.fromLTWH(n % _nx * 80.0, n ~/ _nx * 76.8, 80, 76.8);
          if (e <= 0) {
            _bits.rect(src, src);
            continue;
          }
          final dir = hash1(n) * 2 * math.pi, o = src.center + Offset(math.cos(dir) * 260 * e, math.sin(dir) * 150 * e - 190 * e + 1500 * e * e);
          final a = (hash1(n + 9) - .5) * 14 * e, z = 1 - .35 * e, flip = math.cos(e * (5 + 7 * hash1(n + 4)));
          Offset at(double x, double y) {
            final px = x * 40 * z * flip, py = y * 38.4 * z;
            return o + Offset(px * math.cos(a) - py * math.sin(a), px * math.sin(a) + py * math.cos(a));
          }

          _bits.add(src, at(-1, -1), at(1, -1), at(1, 1), at(-1, 1), .55 + .45 * flip.abs(), 1 - part(e, .5, .8));
        }
      }
      _bits.flush(c, img);
    }
    if (u > .5 && u < 2.5) {
      for (var b = 0; b < 3; b++) {
        for (var j = 7; j > 0; j--) {
          glow(c, _ball(b, u - j * .016), 34 - j * 3.4, const Color(0xFFFFC23A), .5 - j * .06);
        }
        _art.ball(c, _ball(b, u), 27);
      }
    }
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = pinballPal(night), o = Offset(s / 2, s / 2);
    fillCircle(c, o + const Offset(2, 4), s / 2 - 3, const Color(0x80000000));
    fillCircle(c, o, s / 2 - 2, down ? _white : p.col('ring'));
    c.drawCircle(
      o + Offset(0, down ? 2 : 0),
      s / 2 - 8,
      Paint()
        ..shader = ui.Gradient.radial(
          o - Offset(s * .16, s * .2),
          s * .62,
          down ? const [Color(0xFFE85040), Color(0xFF7A120C)] : [shade(p.col('f1'), 1.25), shade(p.col('f1'), .55)],
        ),
    );
  }

  @override
  Path get dot => _dot;
  static final _dot = star(const Offset(12, 13), 14, 0);

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}

/// Other Side: paper lanterns in the forest at dusk, one lit by each digit.
/// The unlock lets them go, and the air tears open behind them.
class OtherLock extends LockScene {
  final _art = OtherArt();

  static const _paper = [Color(0xFFFF7A4A), Color(0xFFFFC23A), Color(0xFF9FE07A), Color(0xFFFF8AC0), Color(0xFFFFF0C0), Color(0xFF8AD0FF)];

  @override
  LockLook look(bool night) {
    final p = otherPal(night);
    return LockLook(
      ink: const Color(0xFFFFF2D8),
      accent: const Color(0xFFFFC23A),
      plate: const Color(0xFF260C08),
      keyInk: p.col('num'),
      dark: true,
      family: headingFont,
    );
  }

  void _wood(Canvas c, bool n) {
    _art.forest(c, n);
    // Evening has come, and the edges are darker still.
    c.drawRect(
      lockRect,
      Paint()
        ..shader = ui.Gradient.radial(lockStage, 900, [withA(const Color(0xFF1A0410), n ? .38 : .5), withA(const Color(0xFF0E0210), .88)]),
    );
  }

  Offset _hang(int i) {
    final x = 110 + i * 116.0;
    return Offset(x, 318 + 44 * math.sin((i + .5) / 6 * math.pi));
  }

  void _lantern(Canvas c, Offset o, int i, double lit, double swing) {
    final col = _paper[i];
    if (lit > .02) glow(c, o + const Offset(0, 44), 96 + 10 * math.sin(t * 3 + i * 2), col, .55 * lit);
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(swing);
    c.drawLine(Offset.zero, const Offset(0, 16), lineOf(const Color(0xFF1C0A08), 2.5));
    final body = Rect.fromCenter(center: const Offset(0, 50), width: 66 - (i % 3) * 6.0, height: 66 + (i % 2) * 10.0);
    c.drawOval(
      body,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(0, 56),
          44,
          [
            Color.lerp(shade(col, .34), const Color(0xFFFFFBE8), lit)!,
            Color.lerp(shade(col, .24), col, lit)!,
            Color.lerp(shade(col, .16), shade(col, .72), lit)!,
          ],
          const [0, .55, 1],
        ),
    );
    for (final k in const [.3, .7]) {
      c.drawOval(Rect.fromCenter(center: body.center, width: body.width * k, height: body.height), lineOf(const Color(0x40300A08), 1.5));
    }
    for (final y in [body.top - 1, body.bottom - 5]) {
      c.drawRRect(rrect(-12, y, 24, 7, 3), fillOf(const Color(0xFF2A100A)));
    }
    strokeLines(c, [for (final x in const [-5.0, 0.0, 5.0]) (Offset(x, body.bottom + 2), Offset(x * 1.4, body.bottom + 18))], shade(col, .4 + .5 * lit), 2);
    c.restore();
  }

  void _flies(Canvas c, double rush) {
    for (var i = 0; i < 26; i++) {
      final a = math.max(0.0, math.sin(t * (1 + hash1(i)) + i * 2.3));
      final o = Offset(
        hash1(i + 30) * 1280 + 50 * math.sin(t * .4 + i),
        330 + hash1(i + 60) * 400 + 34 * math.sin(t * .6 + i * 1.7) - rush * 300 * hash1(i),
      );
      glow(c, o, 9, const Color(0xFFD8FF7A), .8 * a);
      fillCircle(c, o, 2.2, withA(const Color(0xFFF6FFC8), a));
    }
  }

  @override
  void draw(Canvas c, bool night) {
    _wood(c, night);
    final line = Path()..moveTo(-10, 270);
    for (var i = 0; i < 6; i++) {
      final o = _hang(i);
      line.lineTo(o.dx, o.dy);
    }
    c.drawPath(line..lineTo(790, 292), lineOf(const Color(0xFF140605), 3));
    for (var i = 0; i < 6; i++) {
      // An unlit one still has an ember in it.
      final lit = math.max(.16 + .07 * math.sin(t * 2 + i * 1.9), clampD(digits - i, 0, 1));
      _lantern(c, _hang(i), i, lit, math.sin(t * 1.1 + i * .8) * .09);
    }
    _flies(c, 0);
  }

  /// The tear's half width at [y], [k] open.
  double _gap(double y, double k, double side) {
    final v = (y - 384) / (430 * (.35 + .65 * part(k, 0, .35)) + 1500 * k * k * k);
    if (v.abs() >= 1) return 0;
    final shape = math.pow(1 - v * v, .8) * (k * k * 980 + 26 * part(k, 0, .2));
    return shape + (hash1((y / 32).round() * 3 + side * 7) - .5) * 46 * part(k, .02, .3);
  }

  @override
  double get opensAt => 1.25;

  @override
  void open(Canvas c, bool night, double u) {
    final k = part(u, .6, 2.85), p = otherPal(night);
    final left = <Offset>[], right = <Offset>[];
    for (var y = -32.0; y <= 800; y += 32) {
      left.add(Offset(640 - _gap(y, k, 1), y));
      right.add(Offset(640 + _gap(y, k, 2), y));
    }
    final hole = polyPath([...left, ...right.reversed]);
    c.save();
    if (k > 0) c.clipPath(outside(hole));
    _wood(c, night);
    c.restore();
    if (k > 0 && k < 1) {
      // A lit, ragged lip, with roots curling back from it.
      final lip = lineOf(p.col('glow'), 20)..strokeJoin = StrokeJoin.round;
      c.drawPath(hole, lip..color = withA(p.col('glow'), .4 * (1 - k * k)));
      c.drawPath(hole, lineOf(Color.lerp(p.col('in3'), _white, .6)!, 5)..strokeJoin = StrokeJoin.round);
      for (final (s, edge) in [(-1.0, left), (1.0, right)]) {
        for (var i = 3; i < edge.length - 3; i += 2) {
          final o = edge[i], l = 60 + 90 * hash2(i, s), a = (hash2(i, s + 5) - .5) * 1.4 + .2 * math.sin(u * 3 + i);
          c.drawPath(
            Path()
              ..moveTo(o.dx, o.dy - 9)
              ..quadraticBezierTo(o.dx + s * l * .6, o.dy + a * 40, o.dx + s * l, o.dy + a * l)
              ..quadraticBezierTo(o.dx + s * l * .5, o.dy + a * 40 + 10, o.dx, o.dy + 9),
            fillOf(p.col('vine')),
          );
        }
      }
    }
    // One flash as it opens.
    final flash = math.exp(-math.pow((u - .72) / .07, 2)) + .6 * math.exp(-math.pow((u - .98) / .05, 2));
    if (flash > .02) c.drawRect(lockRect, fillOf(withA(Color.lerp(_white, p.col('in3'), .3)!, .7 * flash)));
    for (var i = 0; i < 6; i++) {
      final up = part(u - i * .05, .1, 2.3);
      _lantern(
        c,
        _hang(i) + Offset((i - 2.5) * 130 * up + 24 * math.sin(u * 3 + i), -up * up * 900 - 12 * up),
        i,
        1,
        math.sin(t * 2 + i) * .15,
      );
    }
    if (u < 1.6) _flies(c, u);
    fadeKeys(c, u);
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final o = Offset(s / 2, s / 2);
    final r = RRect.fromRectAndCorners(
      Rect.fromLTWH(4, 7, s - 8, s - 14),
      topLeft: const Radius.elliptical(44, 36),
      topRight: const Radius.elliptical(44, 36),
      bottomLeft: const Radius.elliptical(44, 36),
      bottomRight: const Radius.elliptical(44, 36),
    );
    c.drawRRect(
      r,
      Paint()
        ..shader = ui.Gradient.radial(o + const Offset(0, 6), s * .6, down
            ? const [Color(0xFFFFE9A0), Color(0xFFFF9A3A), Color(0xFFB84A18)]
            : const [Color(0xFF6E3320), Color(0xFF40180F), Color(0xFF220B08)], const [0, .55, 1]),
    );
    for (final k in const [.36, .74]) {
      c.drawOval(Rect.fromCenter(center: o, width: (s - 8) * k, height: s - 14), lineOf(const Color(0x33FFD8A0), 1.4));
    }
    for (final y in [3.0, s - 10]) {
      c.drawRRect(rrect(s / 2 - 20, y, 40, 7, 3), fillOf(const Color(0xFF160705)));
    }
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}

/// Duck Dash: Pim asleep on a felt hill, hopping up at every digit. The
/// unlock wakes him, and he runs across pulling the zip that holds the
/// screen together.
class DuckLock extends LockScene {
  final _art = DuckArt();

  @override
  LockLook look(bool night) {
    final p = duckPal(night);
    return LockLook(
      ink: night ? const Color(0xFFFFEBCB) : p.col('de'),
      low: const Color(0xFFFFF2DC),
      accent: p.col('ac'),
      plate: night ? p.col('card') : const Color(0xFFFFF6E2),
      keyInk: night ? const Color(0xFFFFEBCB) : p.col('ci'),
      dark: night,
      family: waveFont,
    );
  }

  void _land(Canvas c, bool n, double roll) => _art.land(c, n, t, const Offset(650, 330), 260 + roll);

  @override
  void draw(Canvas c, bool night) {
    _land(c, night, 0);
    final p = duckPal(night);
    // His pillow of felt.
    c.drawOval(Rect.fromCenter(center: const Offset(392, 502), width: 250, height: 42), fillOf(shade(p.col('g1'), .8)));
    c.drawOval(Rect.fromCenter(center: const Offset(392, 496), width: 246, height: 38), fillOf(p.col('g1')));
    _art.sew(c, Path()..addOval(Rect.fromCenter(center: const Offset(392, 496), width: 222, height: 24)), p.col('de'), 2.4);
    final up = math.sin(clampD(sinceDigit / .45, 0, 1) * math.pi) * 42;
    final sleep = digits < .15 && sinceDigit > .6;
    final breath = sleep ? .03 * math.sin(t * 1.9) : 0.0;
    c.save();
    c.translate(392, 498 - up);
    c.scale(1.42 * (1 - breath * .5), 1.42 * (1 + breath));
    _art.pim(c, night, t, air: up > 4 ? 1 : 0, sleep: sleep);
    c.restore();
    if (sleep) {
      for (var i = 0; i < 3; i++) {
        final q = wrapD(t * .3 + i / 3, 1);
        capText(c, 'z', 470 + q * 74 + 8 * math.sin(q * 9), 372 - q * 92, size: 26 + 26 * q, color: withA(look(night).ink, math.sin(q * math.pi)), family: waveFont);
      }
    }
    // A patch for the battery line, sewn onto the hills.
    final patch = rrect(70, 502, 330, 78, 18);
    c.drawRRect(patch.shift(const Offset(0, 5)), fillOf(shade(p.col('so'), .7)));
    c.drawRRect(patch, fillOf(p.col('so')));
    _art.sew(c, Path()..addRRect(patch.deflate(7)), p.col('dig'), 2.2);
    // Six buttons, sewn on one at a time.
    for (var i = 0; i < 6; i++) {
      final k = clampD(digits - i, 0, 1), o = Offset(110.0 + i * 30, 474);
      if (k > .02) {
        _art.button(c, o, 13 * easeBack(k), [p.col('ac'), const Color(0xFFFFCE34), const Color(0xFFFF8022)][i % 3]);
      } else {
        c.drawCircle(o, 4, lineOf(withA(p.col('de'), .5), 2));
      }
    }
  }

  @override
  double get opensAt => 1.0;

  @override
  void open(Canvas c, bool night, double u) {
    final p = duckPal(night), run = part(u, .5, 1.95), zip = lerpD(-60, 1400, run), peel = easeIO(part(u, 1.6, 2.9));
    double gap(double x) => x >= zip ? 0 : math.pow((zip - x) / 1460, 1.25) * 330 + peel * 560;
    if (run <= 0) {
      // One piece until the zip starts to run.
      _land(c, night, 0);
      fadeKeys(c, u, .4);
    }
    for (final s in const [-1.0, 1.0]) {
      final edge = [for (var x = -20.0; x <= 1300; x += 20) Offset(x, 384 + s * gap(x))];
      if (peel >= 1) break;
      if (run > 0) {
      c.save();
      c.clipPath(polyPath([Offset(-20, 384 + s * 900), ...edge, Offset(1300, 384 + s * 900)]));
      c.translate(0, s * peel * 120);
      _land(c, night, 0);
      c.restore();
      }
      if (run <= 0 && u < .4) continue;
      // The felt's turned edge, its stitches, and the zip's teeth.
      final hem = Path()..moveTo(edge.first.dx, edge.first.dy);
      for (final o in edge.skip(1)) {
        hem.lineTo(o.dx, o.dy);
      }
      final a = part(u, .25, .45);
      c.drawPath(hem.shift(Offset(0, s * 15)), lineOf(withA(p.col('so'), a), 30));
      _art.sew(c, hem.shift(Offset(0, s * 23)), withA(p.col('dig'), a), 3);
      final teeth = Path();
      for (var x = s < 0 ? 0.0 : 9.0; x < 1290; x += 18) {
        teeth.addRect(Rect.fromLTWH(x, 384 + s * gap(x) - (x >= zip ? 7 : 4) + s * 2, 9, x >= zip ? 14 : 10));
      }
      c.drawPath(teeth, fillOf(withA(const Color(0xFFFFD34A), a)));
    }
    if (run > 0 && run < 1) {
      // The slider, its cord, and Pim at the end of it.
      c.drawRRect(rrect(zip - 22, 362, 48, 44, 10), fillOf(const Color(0xFFB87A14)));
      c.drawRRect(rrect(zip - 20, 360, 44, 40, 9), fillOf(const Color(0xFFFFD34A)));
      c.drawLine(Offset(zip + 20, 382), Offset(zip + 88, 360), lineOf(p.col('ac'), 7));
      c.save();
      c.translate(zip + 120, 432);
      c.scale(1.5);
      _art.pim(c, night, t, v: 78);
      c.restore();
    } else if (u <= .5) {
      c.save();
      final hop = math.sin(part(u, .05, .45) * math.pi);
      c.translate(392, 498 - 120 * hop);
      c.scale(1.42);
      _art.pim(c, night, t, air: hop > .1 ? 1 : 0);
      c.restore();
    }
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = duckPal(night), r = rrect(3, 3, s - 6, s - 9, 30);
    c.drawRRect(r.shift(const Offset(0, 5)), fillOf(shade(p.col('so'), .7)));
    c.drawRRect(r, fillOf(down ? p.col('ac') : (night ? const Color(0xFF6A2E26) : p.col('card'))));
    _art.sew(c, Path()..addRRect(r.deflate(8)), down ? _white : p.col('ac'), 2.6);
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}
