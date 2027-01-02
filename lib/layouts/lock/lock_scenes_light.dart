import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../layout_batch.dart';
import '../layout_kit.dart';
import '../theme_base.dart';
import '../unlock_reveal.dart' show UnlockRevealPainter;
import 'lock_scene.dart';

/// The lock screens of the seven layouts drawn in light: Standard, Ember,
/// Pulse, RS Blades, Ribbon, Warp and Terrain.

const _white = Color(0xFFFFFFFF), _black = Color(0xFF000000);

/// Standard: a dial with a padlock in it. The dial winds up as the digits go
/// in; the unlock swings its needle once round the screen, wiping it clear.
class DialLock extends LockScene {
  Color _bg(bool n) => n ? const Color(0xFF07090E) : const Color(0xFFEFF2F6);
  Color _ac(bool n) => n ? const Color(0xFFFF7A2E) : const Color(0xFFE4571A);

  @override
  LockLook look(bool night) => LockLook(
    ink: night ? const Color(0xFFECEEF1) : const Color(0xFF1A1D23),
    accent: _ac(night),
    plate: night ? const Color(0xFF12161D) : _white,
    dark: night,
  );

  void _dial(Canvas c, bool n, Offset o, double r, double fill, double open) {
    final ac = _ac(n), ink = look(n).ink;
    glow(c, o, r * 1.25, ac, n ? .2 + .1 * beat : .1 + .08 * beat);
    final off = <(Offset, Offset)>[], on = <(Offset, Offset)>[];
    for (var i = 0; i < 72; i++) {
      final a = -math.pi / 2 + i / 72 * 2 * math.pi;
      final d = Offset(math.cos(a), math.sin(a));
      // A light runs round the ticks for as long as it waits.
      final chase = wrapD(i / 72 - t * .11, 1);
      final lit = i / 72 < fill - .001 || chase > .9;
      final len = i % 6 == 0 ? .17 : .1;
      (lit ? on : off).add((o + d * r * (1 - len), o + d * r));
    }
    strokeLines(c, off, withA(ink, .22), r * .022);
    strokeLines(c, on, ac, r * .026);
    c.drawCircle(o, r * 1.08, lineOf(withA(ink, .14), 1.5));
    c.drawCircle(o, r * .72, fillOf(withA(ink, n ? .05 : .06)));
    padlock(c, o + Offset(0, r * .02), r * .72, open, ac, _bg(n));
  }

  @override
  void draw(Canvas c, bool night) {
    c.drawRect(
      lockRect,
      Paint()
        ..shader = ui.Gradient.radial(lockStage, 900, [
          Color.lerp(_bg(night), _ac(night), night ? .1 : .07)!,
          _bg(night),
        ]),
    );
    // Wide rings drift out from the dial.
    for (var k = 0; k < 4; k++) {
      final q = wrapD(t * .07 + k / 4, 1);
      c.drawCircle(
        lockStage,
        130 + q * 620,
        lineOf(withA(_ac(night), .16 * (1 - q)), 2),
      );
    }
    _dial(c, night, lockStage, 104 + beat * 5, share, 0);
  }

  @override
  void open(Canvas c, bool night, double u) {
    final k = easeIO(part(u, .15, 1.15)), o = Offset.lerp(lockStage, lockMid, k)!;
    final r = lerpD(104, 262, k);
    if (u < opensAt) {
      c.drawRect(lockRect, fillOf(_bg(night)));
      glow(c, o, 520 * k, _ac(night), .22);
      _dial(c, night, o, r, 1, easeBack(part(u, .05, .4)));
      fadeKeys(c, u);
      return;
    }
    // The needle goes round once; what it has passed is the dashboard.
    final q = smoothD(part(u, opensAt, 2.8)), a0 = -math.pi / 2;
    final a = a0 + q * 2 * math.pi;
    final rest = Path()
      ..moveTo(o.dx, o.dy)
      ..arcTo(
        Rect.fromCircle(center: o, radius: 900),
        a,
        math.max(.0001, (1 - q) * 2 * math.pi - .0001),
        false,
      )
      ..close();
    c.save();
    c.clipPath(rest);
    c.drawRect(lockRect, fillOf(_bg(night)));
    glow(c, o, 520, _ac(night), .22);
    _dial(c, night, o, r, 1, 1);
    c.restore();
    final d = Offset(math.cos(a), math.sin(a)), fade = 1 - part(u, 2.7, 2.95);
    final fan = Path()
      ..moveTo(o.dx, o.dy)
      ..arcTo(Rect.fromCircle(center: o, radius: 900), a - .22 * (1 - q), .22 * (1 - q) + .001, false)
      ..close();
    c.drawPath(fan, fillOf(withA(_ac(night), .18 * fade)));
    strokeLines(c, [(o, o + d * 900)], withA(_ac(night), fade), 7, glow: 20);
    fillCircle(c, o, 26 * (1 - part(u, 2.6, 2.9)), _ac(night));
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final ink = look(night).ink;
    roundKey(
      c,
      s,
      down ? withA(_ac(night), .35) : withA(ink, night ? .07 : .06),
      withA(down ? _ac(night) : ink, down ? 1 : .2),
    );
  }
}

/// Ember: the sun going down over an empty road, sparks rising from it. Each
/// digit lifts the sun. The unlock is the capsule of light S1 Dash has always
/// opened with, and it belongs to this layout now.
class EmberLock extends LockScene {
  final _discs = DiscBatch(90);

  @override
  double get opensAt => 1.72;

  @override
  LockLook look(bool night) => LockLook(
    ink: night ? const Color(0xFFFFEBDD) : const Color(0xFF3A1208),
    accent: const Color(0xFFFF5A2C),
    plate: night ? const Color(0xFF1C0A06) : const Color(0xFFFFF4EA),
    dark: night,
  );

  @override
  void draw(Canvas c, bool night) => _scene(c, night, 0);

  void _scene(Canvas c, bool n, double flare) {
    const hz = 506.0;
    c.drawRect(
      lockRect,
      Paint()
        ..shader = linearV(
          0,
          hz,
          n
              ? const [Color(0xFF0B0406), Color(0xFF3A0E0C), Color(0xFFA8331A), Color(0xFFFF8A3C)]
              : const [Color(0xFFFBE9DA), Color(0xFFFFCFA4), Color(0xFFFFA268), Color(0xFFFF7A44)],
          const [0, .42, .82, 1],
        ),
    );
    final sun = Offset(lockStage.dx, hz - 62 - 52 * share - 50 * flare);
    final r = 88.0 + 5 * math.sin(t * 1.3) + 10 * beat + 60 * flare;
    final hot = n ? const Color(0xFFFFE2B0) : const Color(0xFFFFF6DC);
    c.save();
    c.clipRect(const Rect.fromLTRB(0, 0, 1280, hz));
    glow(c, sun, r * 2.1, const Color(0xFFFF8A3C), .6 + .2 * beat);
    c.drawCircle(
      sun,
      r,
      Paint()
        ..shader = linearV(sun.dy - r, sun.dy + r, [hot, const Color(0xFFFF7A32), const Color(0xFFE23A1E)], const [0, .6, 1]),
    );
    // Haze cuts bars across it that climb as the air shimmers.
    for (var k = 0; k < 6; k++) {
      final q = wrapD(k / 6 + t * .05, 1);
      final y = sun.dy + r * (1 - q * 1.15);
      c.drawRect(
        Rect.fromLTWH(sun.dx - r - 10, y, r * 2 + 20, 9 * (1 - q)),
        fillOf(n ? const Color(0xFF9C2F18) : const Color(0xFFFF9A62)),
      );
    }
    // Far hills.
    for (final (i, col) in (n
            ? const [Color(0xFF6B1F14), Color(0xFF34100C)]
            : const [Color(0xFFE9764A), Color(0xFFC4532F)])
        .indexed) {
      final p = Path()..moveTo(0, hz);
      for (var x = 0.0; x <= 1280; x += 20) {
        p.lineTo(
          x,
          hz - 16 + i * 12 - 16 * math.sin(x * .006 + 1 + i * 2) - 9 * math.sin(x * .017 + i),
        );
      }
      c.drawPath(p..lineTo(1280, hz)..close(), fillOf(col));
    }
    c.restore();
    c.drawRect(
      const Rect.fromLTRB(0, hz, 1280, 768),
      Paint()
        ..shader = linearV(hz, 768, n
            ? const [Color(0xFF2A0C08), Color(0xFF0A0405)]
            : const [Color(0xFFD98258), Color(0xFFF6D9C0)]),
    );
    // The road, its dashes coming on.
    const top = Offset(400, hz);
    final edge = n ? const Color(0xFFFF7A3C) : const Color(0xFFB03A18);
    strokeLines(
      c,
      const [(Offset(394, hz), Offset(40, 768)), (Offset(406, hz), Offset(980, 768))],
      withA(edge, .7),
      3,
      glow: n ? 12 : 0,
    );
    for (var k = 0; k < 7; k++) {
      final q = math.pow(wrapD(k / 7 + t * (.12 + .5 * flare), 1), 2.6).toDouble(),
          q2 = math.min(1.0, q * 1.35);
      Offset at(double v) => Offset.lerp(top, const Offset(520, 768), v)!;
      c.drawLine(at(q), at(q2), lineOf(withA(edge, .8 * q.clamp(.1, 1)), 1.5 + 8 * q)..strokeCap = StrokeCap.butt);
    }
    // Sparks.
    for (var i = 0; i < 46; i++) {
      final q = wrapD(hash1(i) + t * (.05 + .06 * hash1(i + 70)), 1);
      final x = 400 + (hash1(i + 20) - .5) * 1300 * (.35 + q) + math.sin(t * 1.4 + i) * 16;
      final a = math.sin(q * math.pi) * (.5 + .5 * math.sin(t * 5 + i * 2));
      _discs.add(
        x,
        hz + 40 - q * 560,
        1.6 + 2.8 * hash1(i + 40),
        withA(n ? const Color(0xFFFFB45C) : const Color(0xFFD8431C), a).toARGB32(),
      );
    }
    _discs.flush(c);
  }

  @override
  void open(Canvas c, bool night, double u) {
    // Its own clock: the ring starts to draw as the sun flares.
    final pu = 1.0 + math.max(0, u - .3) * .89;
    if (u < .75) _scene(c, night, easeIO(part(u, 0, .6)));
    fadeKeys(c, u);
    if (u < .3) return;
    final fade = part(u, .3, .75);
    fadeLayer(c, fade);
    UnlockRevealPainter(
      u: pu,
      accent: const Color(0xFFFF4A26),
      night: night,
    ).paint(c, layoutSize);
    c.restore();
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    c.drawCircle(
      Offset(s / 2, s / 2),
      s / 2 - 1,
      Paint()
        ..shader = linearV(0, s, [
          withA(night ? const Color(0xFF2A0B08) : _white, down ? .9 : .5),
          withA(const Color(0xFFFF5A2C), down ? .9 : .3),
        ]),
    );
    c.drawCircle(
      Offset(s / 2, s / 2),
      s / 2 - 2,
      lineOf(withA(const Color(0xFFFF7A3C), down ? 1 : .65), 2),
    );
  }
}

/// Pulse: a field of dots that ripples by itself, and from the keypad with
/// every digit. The unlock is one great ripple: the dots swell to cover the
/// screen, then shrink away behind it like a printed halftone.
class PulseLock extends LockScene {
  @override
  double get opensAt => .84;

  final _discs = DiscBatch(900);

  Color _bg(bool n) => n ? const Color(0xFF060606) : const Color(0xFFF3F2EE);
  Color _ac(bool n) => n ? const Color(0xFFFFA95C) : const Color(0xFFD9651A);

  @override
  LockLook look(bool night) => LockLook(
    ink: night ? const Color(0xFFF6F4F0) : const Color(0xFF141414),
    accent: _ac(night),
    plate: night ? const Color(0xFF151413) : _white,
    dark: night,
    family: labelFont,
    spacing: -5,
  );

  static const _gap = 32.0;

  void _field(Canvas c, bool n, double u) {
    final ink = look(n).ink, ac = _ac(n);
    for (var j = 0; j < 25; j++) {
      for (var i = 0; i < 41; i++) {
        final p = Offset(i * _gap + (j.isOdd ? _gap / 2 : 0), j * _gap);
        final d = (p - lockStage).distance, e = (p - lockPad).distance;
        // Two rings at a time from the middle of the field.
        var z = 0.0;
        for (final ph in const [0.0, .5]) {
          final front = wrapD(t * .22 + ph, 1) * 760;
          z += math.exp(-math.pow((d - front) / 46, 2)) * (1 - front / 800);
        }
        if (sinceDigit < 1.6) {
          final front = sinceDigit * 760;
          z += 1.6 * math.exp(-math.pow((e - front) / 52, 2)) * (1 - sinceDigit / 1.6);
        }
        if (u > 0) z += 2.2 * math.exp(-math.pow((e - u * 1150) / 120, 2));
        final ball = math.max(0.0, 1 - d / (96 + 22 * share)) * (1.2 + .25 * math.sin(t * 2.4));
        final r = 1.5 + 4.6 * z + 7.5 * ball;
        final col = Color.lerp(
          withA(ink, .16 + .3 * clampD(z, 0, 1)),
          ac,
          clampD(z * .75 + ball * 1.5, 0, 1),
        )!;
        _discs.add(p.dx, p.dy, r, col.toARGB32());
      }
    }
    _discs.flush(c);
  }

  @override
  void draw(Canvas c, bool night) {
    c.drawRect(lockRect, fillOf(_bg(night)));
    glow(c, lockStage, 230, _ac(night), night ? .16 : .1);
    _field(c, night, 0);
  }

  @override
  void open(Canvas c, bool night, double u) {
    // Two ripples from the keypad: one floods the screen, one clears it.
    final wet = (u - .46) * 2000;
    if (wet < 1100) {
      c.save();
      if (wet > 0) {
        c.clipPath(
          outside(Path()..addOval(Rect.fromCircle(center: lockPad, radius: wet))),
        );
      }
      draw(c, night);
      fadeKeys(c, u);
      c.restore();
    }
    final col = Color.lerp(_bg(night), _ac(night), .92)!.toARGB32();
    for (var j = 0; j < 25; j++) {
      for (var i = 0; i < 41; i++) {
        final p = Offset(i * _gap + (j.isOdd ? _gap / 2 : 0), j * _gap);
        final d = (p - lockPad).distance;
        final on = easeOut(part(u - d / 2000, .2, .46));
        final off = easeIO(part(u - d / 880, opensAt - .05, opensAt + .6));
        _discs.add(p.dx, p.dy, 23 * on * (1 - off), col);
      }
    }
    _discs.flush(c);
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final o = Offset(s / 2, s / 2), ink = look(night).ink;
    c.drawCircle(o, s / 2 - 8, fillOf(down ? withA(_ac(night), .5) : withA(_bg(night), .92)));
    final ring = Path();
    for (var i = 0; i < 28; i++) {
      final a = i / 28 * 2 * math.pi;
      ring.addOval(
        Rect.fromCircle(
          center: o + Offset(math.cos(a), math.sin(a)) * (s / 2 - 4),
          radius: down ? 3.2 : 2.1,
        ),
      );
    }
    c.drawPath(ring, fillOf(down ? _ac(night) : withA(ink, .5)));
  }
}

/// RS Blades: a wall of glass louvres with a light sliding behind it. The
/// unlock turns every blade on its edge, from the keypad outwards.
class BladesLock extends LockScene {
  Color _bg(bool n) => n ? const Color(0xFF08080A) : const Color(0xFFE6E8EC);
  static const _red = Color(0xFFFF2A1A);

  @override
  LockLook look(bool night) => LockLook(
    ink: night ? const Color(0xFFF4F5F7) : const Color(0xFF121316),
    accent: _red,
    plate: night ? const Color(0xFF17181B) : _white,
    dark: night,
    family: boardFont,
    clock: 158,
    keySize: 52,
  );

  static const _n = 16, _w = 1280 / _n;

  @override
  void draw(Canvas c, bool night) {
    c.drawRect(lockRect, fillOf(_bg(night)));
    final sweep = wrapD(t * .16, 1) * 1900 - 300;
    for (var i = -2; i < _n + 2; i++) {
      final x = i * _w, mid = x + _w / 2;
      final near = math.exp(-math.pow((mid - sweep) / 150, 2));
      // Six groups of blades, one lit by each digit.
      final lit = clampD(digits - (i.clamp(0, _n - 1) * 6 / _n).floor(), 0, 1);
      final blade = polyPath([
        Offset(x + 34, -4),
        Offset(x + _w + 26, -4),
        Offset(x + _w - 42, 772),
        Offset(x - 34, 772),
      ]);
      c.drawPath(
        blade,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(x - 20, 300),
            Offset(x + _w + 10, 330),
            night
                ? [
                    Color.lerp(const Color(0xFF1B1C20), _white, .24 * near)!,
                    Color.lerp(const Color(0xFF0C0D0F), _white, .1 * near)!,
                  ]
                : [
                    Color.lerp(const Color(0xFFFAFBFC), _white, near)!,
                    Color.lerp(const Color(0xFFD0D4DB), _white, .7 * near)!,
                  ],
          ),
      );
      final a = Offset(x + 34, -4), b = Offset(x - 34, 772);
      c.drawLine(a, b, lineOf(withA(night ? _white : _black, .12 + .4 * near), 1.5));
      if (lit > .02) {
        // Red light runs along the foot of each lit blade.
        final k = .84 + .02 * math.sin(t * 3 + i);
        strokeLines(
          c,
          [(Offset.lerp(a, b, k)!, Offset.lerp(a, b, k + .12 * lit)!)],
          withA(_red, lit),
          5,
          glow: 18,
        );
      }
    }
    // The dial at the heart of it.
    glow(c, lockStage, 150, _red, .14 + .18 * beat);
    c.drawCircle(lockStage, 104, fillOf(night ? const Color(0xFF0B0B0D) : const Color(0xFFF7F8FA)));
    strokeArc(c, lockStage, 98, 0, 2 * math.pi, 2, withA(night ? _white : _black, .25));
    strokeArc(c, lockStage, 98, -math.pi / 2 + t * .9, 1.1, 6, _red, glow: 14);
    strokeArc(c, lockStage, 84, math.pi / 2 - t * .6, .8, 3, withA(night ? _white : _black, .6));
    padlock(c, lockStage + const Offset(0, 4), 76, 0, night ? _white : const Color(0xFF17181B), _red);
  }

  final _bits = PieceBatch(_n);

  @override
  void open(Canvas c, bool night, double u) {
    if (u < .35) draw(c, night);
    final img = still(night);
    for (var i = 0; i < _n; i++) {
      final x = i * _w, mid = x + _w / 2;
      final k = part(u - (mid - lockPad.dx).abs() / 1250, .45, 1.55);
      if (k >= 1) continue;
      // First a small turn the wrong way, like a latch letting go.
      final a = easeIO(k) * math.pi / 2, z = math.cos(a) * _w / 2;
      final lean = math.sin(a) * 34;
      _bits.add(
        Rect.fromLTWH(x, 0, _w, 768),
        Offset(mid - z, -lean),
        Offset(mid + z, lean),
        Offset(mid + z, 768 - lean),
        Offset(mid - z, 768 + lean),
        1 - .75 * math.sin(a),
      );
    }
    _bits.flush(c, img);
    for (var i = 0; i < _n; i++) {
      final mid = i * _w + _w / 2;
      final k = part(u - (mid - lockPad.dx).abs() / 1250, .45, 1.55);
      if (k <= 0 || k >= 1) continue;
      final z = math.cos(easeIO(k) * math.pi / 2) * _w / 2;
      strokeLines(
        c,
        [(Offset(mid + z, 0), Offset(mid + z, 768))],
        withA(_red, math.sin(k * math.pi)),
        3.5,
        glow: 16,
      );
    }
  }

  @override
  double get opensAt => .9;

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = polyPath([Offset(s * .16, 2), Offset(s - 2, 2), Offset(s * .84, s - 2), Offset(2, s - 2)]);
    c.drawPath(
      p,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(s, s), night
            ? [Color(down ? 0xFF5A1610 : 0xFF2A2B30), const Color(0xFF121316)]
            : [_white, Color(down ? 0xFFFFC2BC : 0xFFD9DCE2)]),
    );
    c.drawPath(p, lineOf(down ? _red : withA(night ? _white : _black, .25), 2));
  }
}

/// Ribbon: a ribbon of light drifting across the room. The unlock pulls it
/// taut, and the screen parts along it.
class RibbonLock extends LockScene {
  Color _bg(bool n) => n ? const Color(0xFF0D0B08) : const Color(0xFFF7F1E4);
  Color _gold(bool n) => n ? const Color(0xFFFFCF7A) : const Color(0xFFB87A1C);

  @override
  LockLook look(bool night) => LockLook(
    ink: night ? const Color(0xFFFFF4E0) : const Color(0xFF2B1F0C),
    accent: _gold(night),
    plate: night ? const Color(0xFF1E1910) : _white,
    dark: night,
    family: headingFont,
  );

  /// The ribbon's strand [k] at [x]. [pull] 1 is a straight line across.
  double _y(double x, int k, double pull) {
    final s = k - 4.0, tt = t * .8;
    final wave =
        64 * math.sin(x * .0052 + tt * .9) +
        30 * math.sin(x * .0111 - tt * .7 + s * .22) +
        s * 15 * math.sin(x * .0042 + tt * .5 + 1);
    final snap = pull * math.sin(x * .02 - t * 40) * 9 * (1 - pull) * 4;
    return 384 + wave * (1 - pull) * (.85 + .5 * share) + s * 2.6 * pull + snap;
  }

  Path _strand(int k, double pull, [double dy = 0]) {
    final p = Path();
    for (var x = -20.0; x <= 1300; x += 22) {
      final y = _y(x, k, pull) + dy;
      x < 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    return p;
  }

  void _ribbon(Canvas c, bool n, double pull) {
    final g = _gold(n);
    final body = Path.from(_strand(0, pull));
    for (var x = 1300.0; x >= -20; x -= 22) {
      body.lineTo(x, _y(x, 8, pull));
    }
    c.drawPath(body..close(), fillOf(withA(g, n ? .1 : .14)));
    for (var k = 0; k < 9; k++) {
      c.drawPath(
        _strand(k, pull),
        lineOf(withA(g, (k == 4 ? .95 : .55 - (k - 4).abs() * .07) + .3 * pull), k == 4 ? 3.2 : 1.7),
      );
    }
    // Beads of light run along it, more of them as the digits go in.
    final beads = 1 + digits.round();
    for (var i = 0; i < beads; i++) {
      final x = wrapD(t * (.12 + .02 * i) + i * .381, 1) * 1400 - 60;
      for (var j = 5; j >= 0; j--) {
        final xx = x - j * 13;
        glow(c, Offset(xx, _y(xx, (i * 3) % 9, pull)), 13 - j * 1.7, g, .7 - j * .11);
      }
      fillCircle(c, Offset(x, _y(x, (i * 3) % 9, pull)), 5.5 + 3 * beat, n ? _white : g);
    }
  }

  @override
  void draw(Canvas c, bool night) => _room(c, night, 0);

  void _room(Canvas c, bool night, double pull) {
    c.drawRect(
      lockRect,
      Paint()
        ..shader = ui.Gradient.radial(lockStage, 860, [
          Color.lerp(_bg(night), _gold(night), night ? .15 : .16)!,
          _bg(night),
        ]),
    );
    _ribbon(c, night, pull);
  }

  @override
  double get opensAt => 1.15;

  @override
  void open(Canvas c, bool night, double u) {
    if (u < opensAt) {
      _room(c, night, easeIO(part(u, .1, .95)));
      fadeKeys(c, u);
      final f = part(u, .85, opensAt);
      if (f > 0) {
        strokeLines(c, const [(Offset(-10, 384), Offset(1290, 384))], withA(night ? _white : _gold(night), f), 3 + 5 * f, glow: 40);
      }
      return;
    }
    // Two curtains, their hems swinging as they part from the middle out.
    final k = easeIO(part(u, opensAt, 2.85));
    double gap(double x) {
      final m = math.cos((x - 640) / 1280 * math.pi * .9);
      return (k * 1.5 * (.45 + .75 * m) + k * k * .9) * 430 + 16 * math.sin(x * .012 + u * 9) * math.sin(k * math.pi);
    }

    for (final s in const [-1.0, 1.0]) {
      final edge = [for (var x = -20.0; x <= 1300; x += 22) Offset(x, 384 + s * math.max(0, gap(x)))];
      final sheet = polyPath([Offset(-20, 384 + s * 420), ...edge, Offset(1300, 384 + s * 420)]);
      c.save();
      c.clipPath(sheet);
      c.drawRect(
        lockRect,
        Paint()
          ..shader = ui.Gradient.radial(lockMid, 860, [
            Color.lerp(_bg(night), _gold(night), .3)!,
            _bg(night),
          ]),
      );
      // Folds in the cloth.
      for (var i = 0; i < 12; i++) {
        final x = i * 116.0;
        c.drawLine(
          Offset(x + 20 * s * k, 384 + s * 420),
          Offset(x + (x - 640) * .1 * k, 384),
          lineOf(withA(_gold(night), .1), 16),
        );
      }
      c.restore();
      for (var j = 0; j < 5; j++) {
        final hem = Path()..moveTo(edge.first.dx, edge.first.dy + s * j * 7);
        for (final p in edge.skip(1)) {
          hem.lineTo(p.dx, p.dy + s * j * 7);
        }
        c.drawPath(hem, lineOf(withA(j == 0 && night ? _white : _gold(night), 1 - j * .18), j == 0 ? 5 : 2));
      }
    }
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final g = _gold(night), o = Offset(s / 2, s / 2);
    c.drawCircle(o, s / 2 - 3, fillOf(down ? withA(g, .45) : withA(_bg(night), .82)));
    for (var k = 0; k < 3; k++) {
      c.drawOval(
        Rect.fromCenter(center: o, width: s - 6 - k * 3.5, height: s - 6 - (2 - k) * 3.5),
        lineOf(withA(g, down ? 1 : .6), 1.4),
      );
    }
  }
}

/// Warp: drifting through stars. Every digit gives them a push; the unlock
/// jumps, and comes out of the flash at the dashboard.
class WarpLock extends LockScene {
  Color _bg(bool n) => n ? const Color(0xFF030612) : const Color(0xFFE8EEF9);
  Color _ac(bool n) => n ? const Color(0xFF6FC2FF) : const Color(0xFF1B62D8);
  double _far = 0;

  @override
  LockLook look(bool night) => LockLook(
    ink: night ? const Color(0xFFEFF6FF) : const Color(0xFF0B1730),
    accent: _ac(night),
    plate: night ? const Color(0xFF0C1428) : _white,
    dark: night,
    family: boardFont,
    clock: 156,
    keySize: 50,
  );

  @override
  void advance(double seconds) {
    super.advance(seconds);
    _far += dt * (.045 + .05 * share + .5 * beat * (digits > .05 ? 1 : 0));
  }

  void _stars(Canvas c, bool n, double jump, [double inner = 0]) {
    final star = n ? _white : const Color(0xFF17408C);
    final lanes = [Path(), Path(), Path()];
    for (var i = 0; i < 230; i++) {
      final q = wrapD(hash1(i) + _far * (.5 + hash1(i + 400)) + jump * 1.4, 1);
      final a = hash1(i + 900) * 2 * math.pi, r = math.pow(q, 2.3).toDouble() * 860 + 14;
      if (r < inner) continue;
      final l = (1.5 + r * .02) * (1 + 3.5 * beat * share) + jump * r * .9;
      final d = Offset(math.cos(a), math.sin(a) * .8);
      final p = lockMid + d * r;
      lanes[i % 3]
        ..moveTo(p.dx, p.dy)
        ..lineTo(p.dx + d.dx * l, p.dy + d.dy * l);
    }
    for (final (k, p) in lanes.indexed) {
      c.drawPath(p, lineOf(withA(k == 2 ? _ac(n) : star, .9 - k * .18), 1.6 + k * .9 + jump * 2));
    }
  }

  void _gate(Canvas c, bool n) {
    // A gyroscope turning at anchor.
    final ac = _ac(n);
    glow(c, lockStage, 150, ac, (n ? .3 : .18) + .25 * beat);
    c.save();
    c.translate(lockStage.dx, lockStage.dy);
    for (var k = 0; k < 3; k++) {
      final a = t * (.55 + .2 * k) * (k.isOdd ? -1 : 1) + k * 1.1;
      c.save();
      c.rotate(k * math.pi / 3 + t * .1);
      final ring = Rect.fromCenter(
        center: Offset.zero,
        width: (112 - k * 20) * 2,
        height: (112 - k * 20) * 2 * (.16 + .84 * math.cos(a).abs()),
      );
      c.drawOval(ring, lineOf(withA(ac, .35), 7));
      c.drawOval(ring, lineOf(k == 1 ? (n ? _white : const Color(0xFF17408C)) : ac, 2.6));
      c.restore();
    }
    c.restore();
    for (var k = 0; k < 6; k++) {
      final a = -math.pi / 2 + k * math.pi / 3, on = clampD(digits - k, 0, 1);
      final p = lockStage + Offset(math.cos(a), math.sin(a)) * 30;
      fillCircle(c, p, 4 + 2.5 * on, withA(ac, .3 + .7 * on));
    }
    fillCircle(c, lockStage, 13 + 4 * beat, n ? _white : ac);
  }

  @override
  void draw(Canvas c, bool night) {
    c.drawRect(
      lockRect,
      Paint()
        ..shader = ui.Gradient.radial(lockMid, 820, [
          Color.lerp(_bg(night), _ac(night), night ? .26 : .18)!,
          _bg(night),
        ]),
    );
    _stars(c, night, 0);
    _gate(c, night);
  }

  @override
  double get opensAt => 1.3;

  @override
  void open(Canvas c, bool night, double u) {
    final jump = math.pow(part(u, .2, 1.3), 2.4).toDouble(), ac = _ac(night);
    // Softer after dark: a white screen at night is a slap.
    final flash = night ? Color.lerp(ac, _bg(true), .25)! : _white;
    if (u < opensAt) {
      c.drawRect(
        lockRect,
        Paint()
          ..shader = ui.Gradient.radial(lockMid, 820, [
            Color.lerp(_bg(night), ac, .26 + .5 * jump)!,
            _bg(night),
          ]),
      );
      _stars(c, night, jump);
      if (u < .6) {
        fadeLayer(c, 1 - part(u, .2, .6));
        _gate(c, night);
        c.restore();
      }
      fadeKeys(c, u);
      glow(c, lockMid, 60 + 900 * jump * jump, ac, jump);
      glow(c, lockMid, 20 + 760 * jump * jump, flash, jump);
      final w = part(u, 1.12, 1.3);
      if (w > 0) c.drawRect(lockRect, fillOf(withA(flash, w)));
      return;
    }
    final k = easeIO(part(u, opensAt, 2.7)), r = 30 + 900 * k;
    c.save();
    c.clipPath(outside(Path()..addOval(Rect.fromCircle(center: lockMid, radius: r))));
    c.drawRect(
      lockRect,
      fillOf(Color.lerp(flash, Color.lerp(_bg(night), ac, .55), part(u, 1.3, 2))!),
    );
    _stars(c, night, .55 * (1 - k) + .15, r);
    c.restore();
    for (final (w, a) in const [(46.0, .22), (20.0, .45), (6.0, 1.0)]) {
      c.drawCircle(lockMid, r, lineOf(withA(w < 10 ? flash : ac, a * (1 - .6 * k)), w));
    }
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final p = polyPath([
      for (var i = 0; i < 6; i++)
        Offset(s / 2 + math.cos(i * math.pi / 3) * (s / 2 - 1), s / 2 + math.sin(i * math.pi / 3) * (s / 2 - 1)),
    ]);
    c.drawPath(p, fillOf(down ? withA(_ac(night), .5) : withA(_bg(night), .72)));
    c.drawPath(p, lineOf(withA(_ac(night), down ? 1 : .6), down ? 3.5 : 2)..strokeJoin = StrokeJoin.round);
  }
}

/// Terrain: ridge behind ridge, drifting. Digits raise the peaks. In the
/// unlock the ground heaves once, and then the ranges sink, far ones first.
class TerrainLock extends LockScene {
  Color _bg(bool n) => n ? const Color(0xFF0A0A0A) : const Color(0xFFF2F0EA);
  Color _ac(bool n) => n ? const Color(0xFF5C9DFF) : const Color(0xFF1F5FD0);

  @override
  LockLook look(bool night) => LockLook(
    ink: night ? const Color(0xFFF4F2EC) : const Color(0xFF161512),
    accent: _ac(night),
    plate: night ? const Color(0xFF181817) : _white,
    dark: night,
    family: labelFont,
    spacing: -5,
  );

  static const _n = 20;
  static double _base(int i) => 352 + i * 21.5;

  double _top(int i, double x, double push) {
    final s = i * 7.3, d = t * (.25 + i * .012);
    final bell = math.exp(-math.pow((x - 400) / 290, 2));
    final rough =
        (math.sin(x * .021 + s + d) * .5 +
                math.sin(x * .047 - s * 2 + d * 1.7) * .32 +
                math.sin(x * .093 + s * 3 - d * 2.3) * .2)
            .abs();
    // Quiet under the battery line, so it reads.
    final calm = i < 9 ? 1.0 : math.max(.12, 1 - (i - 8) * .16);
    final h = (22 + 74 * bell * (1 + .6 * share + .35 * beat)) * rough * calm;
    return _base(i) - h * (1 + push * 1.9) - push * 30 * bell;
  }

  void _ridge(Canvas c, bool n, int i, double push, double dy) {
    final edge = Path();
    for (var x = -10.0; x <= 1290; x += 13) {
      final y = _top(i, x, push) + dy;
      x < 0 ? edge.moveTo(x, y) : edge.lineTo(x, y);
    }
    // Standing still, the next ridge hides all but a strip of it.
    final foot = push > 0 || i == _n - 1 ? 800 + dy : _base(i) + 34;
    final body = Path.from(edge)
      ..lineTo(1290, foot)
      ..lineTo(-10, foot)
      ..close();
    final k = i / _n;
    c.drawPath(body, fillOf(Color.lerp(_bg(n), n ? const Color(0xFF17181C) : const Color(0xFFE2DED3), k * .9)!));
    final blue = i % 5 == 2;
    c.drawPath(
      edge,
      lineOf(
        blue ? withA(_ac(n), .95) : withA(look(n).ink, (i < 9 ? .75 : .32)),
        blue ? 2.8 : 1.7,
      ),
    );
  }

  @override
  void draw(Canvas c, bool night) {
    c.drawRect(lockRect, fillOf(_bg(night)));
    // A slow moon behind the far range.
    final m = Offset(560, 322 + 6 * math.sin(t * .3) - 20 * share);
    glow(c, m, 110, _ac(night), night ? .3 : .16);
    fillCircle(c, m, 44, Color.lerp(_bg(night), _ac(night), .75)!);
    for (var i = 0; i < _n; i++) {
      _ridge(c, night, i, 0, 0);
    }
  }

  @override
  double get opensAt => 1.0;

  @override
  void open(Canvas c, bool night, double u) {
    final push = easeOut(part(u, .05, .7)) * (1 - .5 * part(u, .8, 1.6));
    // The sky goes up like a blind, and the ranges go down one by one.
    final sky = easeIO(part(u, .85, 1.75));
    if (sky < 1) {
      final h = 420.0 * (1 - sky) + 360 * (1 - part(u, .5, .85));
      c.save();
      c.clipRect(Rect.fromLTWH(0, 0, 1280, u < .85 ? 768 : h));
      c.drawRect(lockRect, fillOf(_bg(night)));
      final m = Offset(560, 302 - 90 * push - 420 * sky);
      glow(c, m, 130, _ac(night), .4);
      fillCircle(c, m, 54, Color.lerp(_bg(night), _ac(night), .75)!);
      c.restore();
      if (u >= .85) {
        strokeLines(c, [(Offset(0, h), Offset(1280, h))], withA(_ac(night), 1 - sky), 3, glow: 14);
      }
    }
    for (var i = 0; i < _n; i++) {
      final k = part(u - i * .05, .95, 1.75);
      if (k >= 1) continue;
      _ridge(c, night, i, push, k * k * 640);
    }
    fadeKeys(c, u);
  }

  @override
  void key(Canvas c, double s, bool down, bool night) {
    final r = rrect(1.5, 1.5, s - 3, s - 3, 20), ink = look(night).ink;
    c.drawRRect(r, fillOf(down ? withA(_ac(night), .5) : withA(_bg(night), .86)));
    c.drawRRect(r, lineOf(withA(down ? _ac(night) : ink, down ? 1 : .35), 1.8));
    final p = Path()..moveTo(18, s - 15);
    for (var x = 18.0; x <= s - 18; x += 5) {
      p.lineTo(x, s - 15 - (down ? 12 : 6) * math.exp(-math.pow((x - s / 2) / 16, 2)) * (1 + .4 * math.sin(x)));
    }
    c.drawPath(p, lineOf(withA(_ac(night), .9), 2));
  }
}
