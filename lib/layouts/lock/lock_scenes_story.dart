import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../departures_painter.dart';
import '../dragon_painter.dart';
import '../layout_batch.dart';
import '../layout_kit.dart';
import '../mixtape_painter.dart';
import '../roar_painter.dart';
import '../theme_base.dart';
import '../turbo_painter.dart';
import '../wave_painter.dart';
import 'lock_scene.dart';

/// The lock screens of Dragon Gate, Mixtape, Roar, Departures, Turbo and
/// Big Wave, each built from its layout's own paintings.

const _white = Color(0xFFFFFFFF), _black = Color(0xFF000000);

/// Dragon Gate: a koi circles a pearl, which fills with light as the digits
/// go in. The unlock is the old story: it turns into a dragon, and the
/// whirlpool it stirs opens onto the dashboard.
class DragonLock extends LockScene {
  final _art = DragonArt();

  @override
  LockLook look(bool night) {
    final p = dragonPal(night);
    return LockLook(
      ink: night ? const Color(0xFFFFF6E0) : const Color(0xFF0B1E42),
      accent: p.col('seal'),
      plate: p.col('disc'),
      keyInk: p.col('tx'),
      dark: night,
      family: headingFont,
    );
  }

  void _pearl(Canvas c, bool n, Offset o, double r, double fill) {
    final p = dragonPal(n);
    glow(c, o, r * (1.5 + .5 * beat), const Color(0xFFFFE6A0), .25 + .6 * fill);
    fillCircle(c, o + const Offset(4, 8), r + 4, withA(_black, .25));
    fillCircle(c, o, r + 4, p.col('seal'));
    c.drawCircle(
      o,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          o - Offset(r * .3, r * .35),
          r * 1.5,
          [_white, Color.lerp(p.col('disc'), const Color(0xFFFFE9B0), fill)!, Color.lerp(p.col('bg'), const Color(0xFFFFB63C), fill)!],
          [0, .45, 1],
        ),
    );
    // Cloud scrolls turn slowly on it.
    final curl = Path();
    for (var k = 0; k < 3; k++) {
      final a = t * .4 + k * 2 * math.pi / 3;
      for (var i = 0; i <= 18; i++) {
        final q = i * .34, rr = r * .36 * (1 - i / 22);
        final at = o + Offset(math.cos(a), math.sin(a)) * r * .46 + Offset(math.cos(q + a), math.sin(q + a)) * rr;
        i == 0 ? curl.moveTo(at.dx, at.dy) : curl.lineTo(at.dx, at.dy);
      }
    }
    c.drawPath(curl, lineOf(withA(p.col('seal'), .8), 3));
  }

  @override
  void draw(Canvas c, bool night) {
    _art.pond(c, night, t, dt, at: lockStage, scale: .9, rush: .1 + .25 * share, fish: false);
    _pearl(c, night, lockStage, 54 + 4 * beat, share);
    // The same pond, smaller, for the fish alone: the water is drawn.
    _art.pond(c, night, t, 0, at: lockStage, scale: .5, rush: .1 + .9 * beat, water: false);
  }

  @override
  double get opensAt => 1.3;

  @override
  void open(Canvas c, bool night, double u) {
    final k = easeIO(part(u, 0, 1.25)), gold = easeIO(part(u, .25, 1.0));
    final o = Offset.lerp(lockStage, lockMid, k)!;
    final q = easeIO(part(u, opensAt - .1, 2.85));
    void water() => _art.pond(c, night, t, dt, at: o, scale: lerpD(.9, 1.15, k), rush: .4 + 2.2 * k, gold: gold, fish: false);
    if (q <= 0) {
      water();
      _pearl(c, night, o, lerpD(54, 96, k), 1);
    } else {
      // The opening has the whirlpool's own four arms.
      Path hole(double grow) {
        final pts = <Offset>[];
        for (var i = 0; i < 160; i++) {
          final a = i / 160 * 2 * math.pi;
          final arm = wrapD(a / (math.pi / 2) + u * 1.1, 1);
          final r = (q * 1180 + grow) * (.72 + .5 * math.pow(1 - arm, 1.6) * (1 - q * .6));
          pts.add(o + Offset(math.cos(a), math.sin(a) * .9) * r);
        }
        return polyPath(pts);
      }

      c.save();
      c.clipPath(outside(hole(0)));
      water();
      c.restore();
      final p = dragonPal(night);
      c.drawPath(hole(0), lineOf(p.col('line'), 14)..strokeJoin = StrokeJoin.round);
      c.drawPath(hole(0), lineOf(_white, 5)..strokeJoin = StrokeJoin.round);
      c.drawPath(hole(16), lineOf(withA(p.col('seal'), .8), 3));
    }
    final out = part(u, 1.9, 2.8);
    if (out < 1) {
      _art.pond(c, night, t, 0, at: o, scale: lerpD(.5, .98, k) + out * out * 2.4, rush: 1 + k, gold: gold, water: false);
    }
    fadeKeys(c, u);
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = dragonPal(night), o = Offset(s / 2, s / 2);
    final petal = Path();
    for (var i = 0; i < 10; i++) {
      final a = i / 10 * 2 * math.pi;
      petal.addOval(Rect.fromCircle(center: o + Offset(math.cos(a), math.sin(a)) * (s / 2 - 15), radius: 15));
    }
    c.drawPath(petal, fillOf(down ? p.col('seal') : withA(p.col('seal'), .85)));
    fillCircle(c, o, s / 2 - 9, down ? Color.lerp(p.col('disc'), p.col('seal'), .45)! : p.col('disc'));
    c.drawCircle(o, s / 2 - 15, lineOf(withA(p.col('seal'), .6), 1.6));
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}

/// Mixtape: the tape plays to itself, its label saying where things stand.
/// The unlock ejects it, fills the screen with sound bars, and lets them
/// drop on the beat.
class MixtapeLock extends LockScene {
  final _art = MixtapeArt();

  @override
  LockLook look(bool night) {
    final p = mixtapePal(night);
    return LockLook(
      ink: night ? const Color(0xFFFFE6EE) : p.col('ink'),
      accent: night ? p.col('s2') : p.col('s3'),
      plate: p.col('card'),
      keyInk: p.col('ink'),
      dark: night,
      family: tapeFont,
    );
  }

  @override
  void draw(Canvas c, bool night) {
    _art.room(c, night, dt, .12 + .5 * beat);
    _tape(c, night, Offset(lockStage.dx, 404 + 3 * math.sin(t * 1.6)), .49, -.05 + .02 * math.sin(t * .9), 'Locked', 1);
  }

  void _tape(Canvas c, bool n, Offset at, double z, double turn, String words, double squash) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn);
    c.scale(z * (1 + .05 * beat), z * (1 + .05 * beat) * squash);
    _art.tape(c, n, 'Side A', 1 - share * .9);
    capText(c, words, 0, -58, size: words.length > 6 ? 104 : 128, color: mixtapePal(n).col('lt'), family: tapeFont);
    c.restore();
  }

  static const _cols = 20, _w = 1280 / _cols, _seg = 24.0;

  void _bars(Canvas c, bool n, double Function(int) height) {
    final p = mixtapePal(n);
    final paths = [for (var i = 0; i < 4; i++) Path()];
    for (var i = 0; i < _cols; i++) {
      final h = height(i);
      if (h <= 0) continue;
      paths[3].addRect(Rect.fromLTRB(i * _w - .5, 768 - h, (i + 1) * _w + .5, 768));
      final blocks = (h / _seg).floor();
      for (var k = 0; k < blocks; k++) {
        final left = blocks - k;
        paths[left < 3 ? 0 : left < 8 ? 1 : 2].addRect(
          Rect.fromLTWH(i * _w + 4, 768 - (k + 1) * _seg + 3, _w - 8, _seg - 6),
        );
      }
    }
    c.drawPath(paths[3], fillOf(shade(p.col('bg'), n ? .8 : .92)));
    c.drawPath(paths[2], fillOf(p.col('s3')));
    c.drawPath(paths[1], fillOf(p.col('s2')));
    c.drawPath(paths[0], fillOf(p.col('s1')));
  }

  @override
  double get opensAt => 1.35;

  @override
  void open(Canvas c, bool night, double u) {
    if (u < 1.3) {
      _art.room(c, night, dt, .6 + u);
      final k = part(u, .28, .8);
      final y = 404 - 60 * math.sin(part(u, 0, .28) * math.pi * .5) + k * k * 640;
      _tape(c, night, Offset(lockStage.dx, y), .49 + .1 * part(u, 0, .28), -.05 + k * .5, 'Unlocked', 1);
      fadeKeys(c, u);
    }
    // Up in a run from left to right, one held beat, then down in bounces.
    _bars(c, night, (i) {
      if (u < 1.3) {
        final k = part(u - i * .018, .3, .9);
        return 790 * easeOut(k) * (k < 1 ? .86 + .14 * math.sin(u * 26 + i * 2.1) : 1);
      }
      final k = part(u - .03 * ((i * 7) % _cols) / 2, 1.35, 2.6);
      final bounce = math.sin(k * math.pi * 3).abs() * .16 * (1 - k);
      return 790 * (1 - easeIO(k)) + 768 * bounce * part(k, .25, .5);
    });
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = mixtapePal(night);
    RRect at(double dy) => rrect(1, 1 + dy, s - 2, s - 10, 16);
    c.drawRRect(at(8), fillOf(Color.lerp(p.col('ink'), p.col('card'), .3)!));
    c.drawRRect(at(down ? 6 : 0), fillOf(down ? p.col('s1') : p.col('card')));
    c.drawRRect(at(down ? 6 : 0).deflate(1), lineOf(withA(p.col('ink'), .75), 2));
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}

/// Roar: something is watching from the dark. Its eyes open wider with each
/// digit; the unlock brings the whole tiger out, and three claws through the
/// screen.
class RoarLock extends LockScene {
  final _art = RoarArt()..warm();

  @override
  LockLook look(bool night) {
    final p = roarPal(night);
    return LockLook(
      ink: const Color(0xFFFFF1DC),
      accent: p.col('eye'),
      plate: const Color(0xFF1E0F08),
      keyInk: p.col('ci'),
      dark: true,
      family: roarFont,
      clock: 124,
      keySize: 42,
    );
  }

  void _dark(Canvas c, bool n, double rush) {
    _art.jungle(c, n, t, dt, rush);
    c.drawRect(
      lockRect,
      Paint()
        ..shader = linearV(0, 768, [
          withA(const Color(0xFF02140F), n ? .72 : .66),
          withA(const Color(0xFF02140F), n ? .34 : .28),
          withA(const Color(0xFF02140F), n ? .7 : .6),
        ], const [0, .5, 1]),
    );
  }

  @override
  void draw(Canvas c, bool night) {
    _dark(c, night, .03);
    c.drawRect(
      lockRect,
      Paint()
        ..shader = ui.Gradient.radial(lockStage, 330, [withA(const Color(0xFF010806), .9), withA(const Color(0xFF010806), 0)], const [.35, 1]),
    );
    // Breathing, its stripes just catching the light.
    final breath = math.sin(t * 1.5);
    c.save();
    c.translate(lockStage.dx, lockStage.dy - 198 + breath * 4);
    c.scale(.76);
    c.translate(0, 30);
    final stripe = withA(const Color(0xFFFF9A3C), .2 + .2 * share + .25 * beat);
    for (final s in const [-1.0, 1.0]) {
      for (final (x, y, l, a) in const [(250.0, 196.0, 74.0, .5), (282.0, 258.0, 82.0, .1), (270.0, 322.0, 76.0, -.3), (54.0, 150.0, 56.0, 1.3)]) {
        final d = Offset(math.cos(a) * s, -math.sin(a)) * l, o = Offset(x * s, y);
        c.drawPath(
          Path()
            ..moveTo(o.dx, o.dy)
            ..quadraticBezierTo(o.dx + d.dx * .5, o.dy + d.dy * .5 - 16, o.dx + d.dx, o.dy + d.dy)
            ..quadraticBezierTo(o.dx + d.dx * .5, o.dy + d.dy * .5 + 8, o.dx, o.dy),
          fillOf(stripe),
        );
      }
    }
    final open = clampD(.34 + .66 * share + .3 * beat, 0, 1);
    _art.eyes(c, night, open, digits > .2 ? 1 : math.sin(t * .5), t, dt);
    c.restore();
  }

  void _lunge(Canvas c, bool n, double u) {
    final k = easeOut(part(u, .18, .8));
    _dark(c, n, .3 + k);
    c.save();
    final shake = part(u, .55, .7) * (1 - part(u, .95, 1.15)) * 7;
    c.translate(
      lerpD(lockStage.dx, 640, k) + math.sin(t * 61) * shake,
      lerpD(lockStage.dy + 30, 400, k) + math.cos(t * 53) * shake,
    );
    c.scale(lerpD(.5, 1.12, k));
    c.translate(0, -400);
    if (k < .25) {
      fadeLayer(c, 1);
    } else {
      c.save();
    }
    _art.face(c, n, easeOut(part(u, .3, .8)), t);
    c.restore();
    c.restore();
    final dim = 1 - part(u, .1, .5);
    if (dim > 0) c.drawRect(lockRect, fillOf(withA(const Color(0xFF010806), .9 * dim)));
  }

  @override
  double get opensAt => 1.35;

  // Each claw's path across the screen, top right to bottom left.
  static const _cuts = [(430.0, 60.0), (760.0, 390.0), (1090.0, 720.0)];

  Path _slash(int i, double wide, double run) {
    final (x0, x1) = _cuts[i];
    final a = <Offset>[], b = <Offset>[];
    for (var k = 0; k <= 16; k++) {
      final q = k / 16 * run;
      final x = lerpD(x0 + 40, x1 - 60, q) + 34 * math.sin(q * 5 + i) + (k.isOdd ? 7 : -7);
      final w = wide * math.sin(clampD(q, .02, .98) * math.pi) + .5;
      final p = Offset(x, -30 + q * 828);
      a.add(p - Offset(w, 0));
      b.add(p + Offset(w, 0));
    }
    return polyPath([...a, ...b.reversed]);
  }

  @override
  void open(Canvas c, bool night, double u) {
    if (u < .25) draw(c, night);
    if (u < 1.2) {
      if (u >= .1) _lunge(c, night, u);
      fadeKeys(c, u);
      return;
    }
    final img = bake('face', 1280, 768, (k) => _lunge(k, night, 1.19));
    final cut = [for (var i = 0; i < 3; i++) easeOut(part(u, 1.2 + i * .09, 1.38 + i * .09))];
    final apart = easeIO(part(u, 1.55, 2.75));
    // Four strips between the cuts, falling away from each other.
    double edge(int i, double q) {
      if (i < 0) return -700;
      if (i > 2) return 2000;
      final (x0, x1) = _cuts[i];
      return lerpD(x0 + 40, x1 - 60, q) + 34 * math.sin(q * 5 + i) + ((q * 16).round().isOdd ? 7 : -7);
    }

    for (var s = 0; s < 4; s++) {
      final strip = polyPath([
        for (var k = 0; k <= 16; k++) Offset(edge(s - 1, k / 16), -30 + k / 16 * 828),
        for (var k = 16; k >= 0; k--) Offset(edge(s, k / 16), -30 + k / 16 * 828),
      ]);
      final dir = s < 2 ? -1.0 : 1.0, far = (s - 1.5).abs();
      c.save();
      c.translate(dir * apart * (760 + far * 420), (s.isOdd ? -1 : 1) * apart * 300);
      c.translate(640, 384);
      c.rotate(dir * apart * .22);
      c.translate(-640, -384);
      c.clipPath(strip);
      c.drawImage(img, Offset.zero, Paint());
      c.restore();
    }
    for (var i = 0; i < 3; i++) {
      if (cut[i] <= 0 || apart > .5) continue;
      final a = 1 - apart * 2;
      c.drawPath(_slash(i, 30, cut[i]), fillOf(withA(const Color(0xFFFF7A1E), .55 * a)));
      c.drawPath(_slash(i, 15, cut[i]), fillOf(withA(const Color(0xFFFFF6DC), a)));
    }
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = roarPal(night), shape = clawPath(1, 1, s - 2, s - 3);
    c.drawPath(shape.shift(const Offset(3, 5)), fillOf(const Color(0x66000000)));
    c.drawPath(shape, fillOf(down ? p.col('fur') : p.col('card')));
    c.drawPath(shape, lineOf(withA(p.col('fur'), down ? 1 : .7), 2));
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}

/// Departures: the flap wall runs on behind a board that says LOCKED. Each
/// digit turns a letter; the unlock calls ONWARD, and the whole screen flips
/// away, flap by flap.
class DeparturesLock extends LockScene {
  final _art = DeparturesArt();

  @override
  LockLook look(bool night) {
    final p = boardPal(night);
    return LockLook(
      ink: p.col('ink'),
      accent: p.col('acc'),
      plate: const Color(0xFF1C0C0A),
      keyInk: p.col('ink'),
      dark: true,
      family: boardFont,
      clock: 150,
      keySize: 58,
    );
  }

  void _board(Canvas c, bool n, String word) {
    final p = boardPal(n), dark = shade(p.col('case'), .8);
    c.drawRRect(rrect(68, 80, 664, 612, 22), fillOf(const Color(0x66000000)));
    c.drawRRect(rrect(60, 72, 664, 612, 22), fillOf(dark));
    c.drawRRect(rrect(68, 80, 648, 596, 16), lineOf(withA(p.col('acc'), .35), 2));
    // The clock's own window.
    c.drawRRect(rrect(84, 92, 616, 190, 12), fillOf(p.col('flap')));
    c.drawRect(const Rect.fromLTWH(84, 169, 616, 2.5), fillOf(const Color(0x73000000)));
    for (var i = 0; i < 6; i++) {
      _art.letter(c, n, Rect.fromLTWH(84 + i * 103.4, 318, 97, 142), 'L$i', word[i], t);
    }
    // A lamp that runs along under the word, like a train on its line.
    for (var i = 0; i < 24; i++) {
      final on = wrapD(t * .5 - i / 24, 1) < .2;
      fillCircle(c, Offset(96 + i * 25.8, 484), 4.5, on ? p.col('acc') : withA(p.col('ink'), .18));
    }
  }

  @override
  void draw(Canvas c, bool night) {
    _art.wall(c, night, t, dt, .06 + .3 * beat);
    final n = _shown;
    _board(c, night, [for (var i = 0; i < 6; i++) i < n ? '*' : 'LOCKED'[i]].join());
    _pad(c, night);
  }

  void _pad(Canvas c, bool night) =>
      c.drawRRect(rrect(744, 72, 432, 612, 22), fillOf(withA(shade(boardPal(night).col('case'), .8), .92)));

  int get _shown => digits.round().clamp(0, 6);

  static const _c = 40.0;
  final _bits = PieceBatch(33 * 20 * 2);

  @override
  double get opensAt => 1.15;

  @override
  void open(Canvas c, bool night, double u) {
    if (u < 1.05) {
      _art.wall(c, night, t, dt, .8);
      _board(c, night, 'ONWARD');
      _pad(c, night);
      fadeKeys(c, u, .3);
      return;
    }
    final img = bake('onward', 1280, 768, (k) {
      _art.wall(k, night, t, 0, 0);
      _board(k, night, 'ONWARD');
      _pad(k, night);
    });
    for (var j = 0; j < 20; j++) {
      for (var i = 0; i < 32; i++) {
        final at = 1.1 + i * .034 + j * .012 + hash2(i, j) * .09;
        final k = part(u, at, at + .26);
        if (k >= 1) continue;
        final x = i * _c, y = j * _c, mid = y + _c / 2;
        final low = Rect.fromLTWH(x, mid, _c, _c / 2);
        if (k <= 0) {
          _bits.rect(Rect.fromLTWH(x, y, _c, _c), Rect.fromLTWH(x, y, _c, _c));
          continue;
        }
        // The top leaf falls over its hinge, then takes the bottom with it.
        final high = Rect.fromLTWH(x, y, _c, _c / 2);
        if (k < .5) {
          final h = _c / 2 * math.cos(k * math.pi);
          _bits.rect(low, low);
          _bits.rect(high, Rect.fromLTRB(x, mid - h, x + _c, mid), 1 - k);
        } else {
          final h = _c / 2 * math.cos((k - .5) * math.pi);
          _bits.rect(low, Rect.fromLTRB(x, mid, x + _c, mid + h), .9 - .5 * k);
        }
      }
    }
    _bits.flush(c, img);
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = boardPal(night);
    c.drawRRect(rrect(0, 0, s, s, 14), fillOf(shade(p.col('flap'), .5)));
    c.drawRRect(rrect(5, 5, s - 10, s - 10, 10), fillOf(down ? shade(p.col('acc'), .7) : shade(p.col('flap'), 1.12)));
    c.drawRect(Rect.fromLTWH(5, s / 2, s - 10, s / 2 - 5), fillOf(const Color(0x1F000000)));
    c.drawRect(Rect.fromLTWH(5, s / 2 - 1, s - 10, 2), fillOf(const Color(0x80000000)));
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}

/// Turbo: on the grid, engine running. Each digit lights one of the six
/// start lamps; the unlock turns them green and the flag comes down across
/// the screen.
class TurboLock extends LockScene {
  final _art = TurboArt();
  final _rects = RectBatch(1600);

  @override
  LockLook look(bool night) {
    final p = turboPal(night);
    return LockLook(
      ink: night ? const Color(0xFFFFE8C0) : const Color(0xFF431408),
      dots: p.col('boxi'),
      accent: const Color(0xFFFFD83A),
      low: p.col('boxi'),
      plate: night ? p.col('box') : const Color(0xFFFFF0D0),
      keyInk: p.col('boxi'),
      dark: night,
      family: pixelFont,
      clock: 96,
      keySize: 34,
    );
  }

  @override
  Path get dot => _dot;
  static final _dot = pixelBox(1, 1, 22, 22, 5);

  void _grid(Canvas c, bool n, double speed, double go) {
    c.save();
    // The game's screen, panned so the road runs up under the clock.
    c.translate(-480, -208);
    c.scale(5.5);
    c.clipRect(const Rect.fromLTWH(0, 0, 320, 192));
    _art.stage(c, n, t, dt, speed);
    c.restore();
    final z = lerpD(2.3, .22, go), idle = go > 0 ? 0.0 : (math.sin(t * 34) > 0 ? 1.5 : 0.0);
    c.save();
    c.translate(400 - 143 * z / 2, lerpD(506, 352, go) - 68 * z + idle);
    c.scale(z);
    _art.racer(c, go <= 0, 0);
    c.restore();
  }

  void _lamps(Canvas c, double lit, bool green, double dy) {
    const x = 226.0, y = 288.0;
    c.save();
    c.translate(0, dy);
    c.drawPath(pixelBox(x, y, 348, 62, 6), fillOf(const Color(0xFF14101C)));
    c.drawPath(pixelBox(x + 6, y + 6, 336, 50, 6), fillOf(const Color(0xFF2A2436)));
    for (var i = 0; i < 6; i++) {
      final on = green || i < lit.round(), o = Offset(x + 37 + i * 55, y + 31);
      final col = green ? const Color(0xFF3CFF6A) : const Color(0xFFFF3A24);
      if (on) glow(c, o, 30, col, .7);
      c.drawPath(pixelBox(o.dx - 17, o.dy - 17, 34, 34, 8), fillOf(on ? col : const Color(0xFF4A2428)));
      if (on) c.drawRect(Rect.fromLTWH(o.dx - 9, o.dy - 11, 8, 6), fillOf(withA(_white, .9)));
    }
    c.restore();
  }

  @override
  void draw(Canvas c, bool night) {
    _grid(c, night, 0, 0);
    // Behind the passcode dots, where the sun hangs.
    c.drawPath(pixelBox(764, 82, 392, 54, 6), fillOf(turboPal(night).col('box')));
    _lamps(c, digits, false, 0);
    final box = turboPal(night);
    c.drawPath(pixelBox(74, 506, 322, 68, 6), fillOf(box.col('boxi')));
    c.drawPath(pixelBox(78, 510, 314, 60, 6), fillOf(box.col('box')));
    // Exhaust puffs at idle.
    for (var i = 0; i < 6; i++) {
      final q = wrapD(t * .9 + i / 6, 1);
      final x = 400 + (i.isOdd ? 1 : -1) * (74 + q * 46), y = 494 - q * 20;
      final s = (6 + q * 16) ~/ 4 * 4.0;
      c.drawRect(Rect.fromLTWH(x - s / 2, y - s / 2, s, s), fillOf(withA(_white, .4 * (1 - q))));
    }
  }

  static const _c = 64.0;

  @override
  double get opensAt => 1.35;

  @override
  void open(Canvas c, bool night, double u) {
    final go = math.pow(part(u, .35, 1.3), 1.6).toDouble();
    // The flag's edge runs right to left, the way the road comes at you.
    final front = lerpD(-2, 27, part(u, 1.15, 2.85));
    final live = Path();
    for (var j = 0; j < 12; j++) {
      for (var i = 0; i < 20; i++) {
        final q = front - i - (j * .28) - hash2(i, j) * 1.6;
        if (q <= 0) live.addRect(Rect.fromLTWH(i * _c, j * _c, _c + .5, _c + .5));
        if (q <= 0 || q > 3.4) continue;
        final s = q < .6 ? _c : q < 2.2 ? _c : q < 2.8 ? _c * .625 : _c * .3125;
        final col = (i + j).isOdd ? 0xFF15121C : 0xFFFFFFFF, e = (_c - s) / 2;
        _rects.rect(i * _c + e, j * _c + e, s + (s == _c ? .5 : 0), s + (s == _c ? .5 : 0), col);
      }
    }
    c.save();
    c.clipPath(live, doAntiAlias: false);
    _grid(c, night, 40 + go * 260, go);
    _lamps(c, 6, u > .18, -360 * easeIO(part(u, .5, .95)));
    if (u > .2 && u < 1.0) {
      final z = (u * 12).floor().isEven ? 1.0 : .0;
      capText(c, 'GO!', 406, 210, size: 84, color: const Color(0xFF14101C), family: pixelFont);
      capText(c, 'GO!', 400, 204, size: 84, color: Color.lerp(const Color(0xFFFFD83A), _white, z)!, family: pixelFont);
    }
    fadeKeys(c, u, .18);
    c.restore();
    _rects.flush(c);
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = turboPal(night);
    c.drawPath(pixelBox(0, 0, s, s, 8), fillOf(p.col('boxi')));
    c.drawPath(pixelBox(5, 5, s - 10, s - 10, 8), fillOf(down ? shade(p.col('rumb'), .9) : p.col('box')));
    if (!down) c.drawRect(Rect.fromLTWH(13, s - 16, s - 26, 5), fillOf(const Color(0x59000000)));
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}

/// Big Wave: a woodblock sun low over the sea, higher with every digit. The
/// unlock is a wave that crosses the whole screen and takes it along.
class WaveLock extends LockScene {
  final _art = WaveArt();

  @override
  LockLook look(bool night) {
    final p = wavePal(night);
    return LockLook(
      ink: night ? const Color(0xFFFFE6CC) : p.col('ink'),
      low: const Color(0xFFFFF4E2),
      accent: p.col('rim'),
      plate: night ? p.col('card') : const Color(0xFFFFF1DC),
      keyInk: p.col('ci'),
      dark: night,
      family: waveFont,
    );
  }

  void _print(Canvas c, bool n, double swell) {
    final p = wavePal(n);
    final sun = Offset(lockStage.dx, 440 - 52 * share - 6 * beat);
    _art.print(c, n, t, dt, sun, .1 + swell);
    c.drawCircle(sun + const Offset(0, 6), 102, fillOf(withA(p.col('w4'), .25)));
    c.drawCircle(sun, 100, fillOf(p.col('rim')));
    c.drawCircle(sun, 91, fillOf(p.col('sun')));
    // Two cranes cross in front of it.
    for (var i = 0; i < 2; i++) {
      final x = wrapD(t * 34 + i * 120, 900) - 60, y = 400 + i * 30 - x * .09 + 8 * math.sin(t + i);
      final f = math.sin(t * 5 + i * 1.4);
      c.drawPath(
        Path()
          ..moveTo(x - 30, y - 12 * f)
          ..quadraticBezierTo(x - 12, y - 10 * f - 6, x, y)
          ..quadraticBezierTo(x + 12, y - 10 * f - 6, x + 30, y - 12 * f)
          ..quadraticBezierTo(x + 12, y - 4 * f, x, y + 6)
          ..quadraticBezierTo(x - 12, y - 4 * f, x - 30, y - 12 * f),
        fillOf(n ? p.col('foam') : p.col('ink')),
      );
    }
    _art.sea(c, n, t, 498 - 30 * swell, .3 + swell + .5 * beat);
    if (swell > 0) return;
    c.drawRRect(rrect(74, 508, 322, 72, 14), fillOf(p.col('card')));
    c.drawRRect(rrect(79, 513, 312, 62, 10), lineOf(withA(p.col('ci'), .45), 1.6));
  }

  @override
  void draw(Canvas c, bool night) => _print(c, night, 0);

  @override
  double get opensAt => 1.2;

  @override
  void open(Canvas c, bool night, double u) {
    final p = wavePal(night), k = part(u, .35, 2.75), x = lerpD(-420, 2050, k * k * (1.6 - .6 * k));
    List<Offset> side(double at, double bulge, double seed) => [
      for (var y = -30.0; y <= 800; y += 24)
        Offset(
          at + bulge * math.sin((y + 30) / 830 * math.pi * .9 + .3) + 26 * math.sin(y * .018 + u * 6 + seed) + 12 * math.sin(y * .051 - u * 9),
          y,
        ),
    ];
    // Its face leans ahead at the top, its back trails behind.
    final front = side(x, 150, 0), back = side(x - 620, 110, 2);
    c.save();
    c.clipPath(polyPath([...front, const Offset(1400, 800), const Offset(1400, -30)]));
    if (front.any((o) => o.dx < 1300)) _print(c, night, .5 * part(u, 0, .8));
    fadeKeys(c, u, .5);
    c.restore();
    final body = polyPath([...back, ...front.reversed]);
    c.save();
    c.clipPath(body);
    c.drawRect(
      lockRect.inflate(40),
      Paint()
        ..shader = ui.Gradient.linear(Offset(x - 620, 0), Offset(x + 150, 0), [p.col('w2'), p.col('w4'), p.col('w3')], const [0, .55, 1]),
    );
    for (var i = 0; i < 9; i++) {
      final q = (i + wrapD(u * 1.3, 1)) / 9, line = side(x - 20 - q * 590, lerpD(150, 110, q), q * 2);
      final path = Path()..moveTo(line.first.dx, line.first.dy);
      for (final o in line.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
      c.drawPath(path, lineOf(withA(p.col(const ['w1', 'w2', 'foam'][i % 3]), i % 3 == 2 ? .8 : .9), i % 3 == 2 ? 6 : 20));
    }
    c.restore();
    _art.crest(c, night, front, 24, u * 3);
    _art.crest(c, night, [for (final o in front) o + const Offset(-20, 11)], 24, u * 3 + 5);
    _art.crest(c, night, [for (final o in front) o + const Offset(-44, 3)], 15, u * 3 + 2);
    _art.crest(c, night, back, 22, u * 3 + 4);
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = wavePal(night), o = Offset(s / 2, s / 2);
    fillCircle(c, o + const Offset(2, 4), s / 2 - 3, const Color(0x40000000));
    fillCircle(c, o, s / 2 - 2, down ? p.col('rim') : p.col('card'));
    c.drawCircle(o, s / 2 - 8, lineOf(withA(p.col('ci'), .5), 1.8));
    // A little sea in the foot of it.
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: s / 2 - 9)));
    final w = Path();
    for (var i = -1; i < 5; i++) {
      w.addOval(Rect.fromCircle(center: Offset(i * 26 + 8, s - 6), radius: 14));
    }
    c.drawPath(w, lineOf(withA(p.col('rim'), down ? 1 : .7), 2.4));
    c.restore();
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }
}
