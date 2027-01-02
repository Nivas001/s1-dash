import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Pulse: rings of halftone dots inside a thin circle over a warm backlight.
/// The dots ripple outward faster with speed, light up around the dial as
/// the speed rises, burst and settle on a mode change, and throw sparks in
/// Hyper.
const _night = {
  RideMode.eco: Pal(
    {'dot': Color(0xFF7DF5D0), 'glow': Color(0xFF18B886)},
    {'rot': 0, 'wave': .55, 'dir': 1, 'flare': 0, 'off': .16},
  ),
  RideMode.normal: Pal(
    {'dot': Color(0xFFFFFFFF), 'glow': Color(0xFFFFA95C)},
    {'rot': 0, 'wave': 1, 'dir': 1, 'flare': 0, 'off': .17},
  ),
  RideMode.sport: Pal(
    {'dot': Color(0xFFFFB36B), 'glow': Color(0xFFFF6A1A)},
    {'rot': .4, 'wave': 1.4, 'dir': 1, 'flare': .25, 'off': .2},
  ),
  RideMode.hyper: Pal(
    {'dot': Color(0xFFFF4D7D), 'glow': Color(0xFFFF1F4B)},
    {'rot': 1, 'wave': 2.2, 'dir': 1, 'flare': 1, 'off': .24},
  ),
  RideMode.reverse: Pal(
    {'dot': Color(0xFFFFD27A), 'glow': Color(0xFFFFB020)},
    {'rot': -.25, 'wave': .8, 'dir': -1, 'flare': 0, 'off': .17},
  ),
};
const _day = {
  RideMode.eco: Pal(
    {'dot': Color(0xFF0B7A5C), 'glow': Color(0xFF2FD3A0)},
    {'rot': 0, 'wave': .55, 'dir': 1, 'flare': 0, 'off': .13},
  ),
  RideMode.normal: Pal(
    {'dot': Color(0xFF111111), 'glow': Color(0xFFE88C3C)},
    {'rot': 0, 'wave': 1, 'dir': 1, 'flare': 0, 'off': .13},
  ),
  RideMode.sport: Pal(
    {'dot': Color(0xFFC2410C), 'glow': Color(0xFFF97316)},
    {'rot': .4, 'wave': 1.4, 'dir': 1, 'flare': .25, 'off': .16},
  ),
  RideMode.hyper: Pal(
    {'dot': Color(0xFFBE123C), 'glow': Color(0xFFF43F5E)},
    {'rot': 1, 'wave': 2.2, 'dir': 1, 'flare': 1, 'off': .18},
  ),
  RideMode.reverse: Pal(
    {'dot': Color(0xFFA16207), 'glow': Color(0xFFF59E0B)},
    {'rot': -.25, 'wave': .8, 'dir': -1, 'flare': 0, 'off': .13},
  ),
};

class _Dot {
  _Dot(this.a, this.r, this.k, this.s, this.q);
  final double a, r, s, q;
  final int k;
}

class _Spark {
  _Spark(this.x, this.y, this.vx, this.vy);
  double x, y, life = 0;
  final double vx, vy;
}

class PulseArt extends LayoutArt {
  PulseArt() {
    final r = math.Random(203);
    for (var k = 1; k <= 8; k++) {
      final rr = 80.0 + k * 24, count = (2 * math.pi * rr / 26).round();
      for (var i = 0; i < count; i++) {
        dots.add(
          _Dot(
            i / count * math.pi * 2 + (k.isOdd ? math.pi / count : 0),
            rr,
            k,
            1.4 + r.nextDouble() * 3.8,
            r.nextDouble(),
          ),
        );
      }
    }
  }

  final dots = <_Dot>[];
  final sparks = <_Spark>[];
  final ring = List<double>.filled(9, 0);
  final _rand = math.Random(7);
  double phase = 0;

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final m = blendMode(n ? _night : _day, times);
    final dot = m.col('dot'), glow = m.col('glow');
    final bg = n ? const Color(0xFF050505) : const Color(0xFFF2F1EE);
    final txt = n ? const Color(0xFFF5F5F5) : const Color(0xFF111111);
    final mut = n ? const Color(0x80F5F5F5) : const Color(0x8C111111);
    final dim = n ? const Color(0x29F5F5F5) : const Color(0x26111111);
    final rim = n ? const Color(0x33FFFFFF) : const Color(0x2E111111);
    const cx = 640.0, cy = 384.0, rr = 300.0, ctr = Offset(cx, cy);
    final nn = clampD(f.speed / 120, 0, 1),
        mt = times.modeT,
        full = Offset.zero & layoutSize;
    c.drawRect(full, Paint()..color = bg);
    final ga =
        (n ? .2 : .16) +
        .28 * (f.regen ? 0 : f.powerFraction) +
        (times.changed && mt < 1 ? .25 * (1 - mt) : 0);
    for (final sx in [-1, 1]) {
      radialGlow(
        c,
        full,
        Offset(cx + sx * 250, 640),
        360,
        glow,
        ga,
        inner: 10 / 360,
      );
    }
    fillCircle(c, ctr, rr, bg);
    c.drawCircle(
      ctr,
      rr,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(cx, cy - 120), rr, [
          n ? const Color(0x09FFFFFF) : const Color(0xB3FFFFFF),
          const Color(0x00FFFFFF),
        ]),
    );
    final bk = times.booting(1.6) ? times.bootK(1.6) : 1.0;
    strokeArc(c, ctr, rr, -math.pi / 2, math.pi * 2 * easeOut(bk), 2, rim);
    const a0 = 135 * math.pi / 180;
    final sw = 270 * math.pi / 180 * nn;
    if (nn > .003) strokeArc(c, ctr, rr, a0, sw, 3, dot, glow: n ? 16 : 0);
    phase += dt * (1 + nn * 7) * m.num('wave') * m.num('dir');
    for (var k = 1; k <= 8; k++) {
      ring[k] += dt * m.num('rot') * (k.isOdd ? 1 : -1) * (1 + nn * 1.5);
    }
    final burst = times.changed && mt < 1.2
        ? math.sin(math.pi * mt / 1.2)
        : 0.0;
    final flare = m.num('flare'), off = m.num('off');
    final litPaint = Paint()..color = withA(dot, .95);
    for (final d in dots) {
      final on = clampD(bk * 10 - d.k, 0, 1);
      if (on <= 0) continue;
      final wave = .55 + .45 * math.sin(d.r * .06 - phase * 2);
      final fl = flare * nn * 9 * math.max(0, math.sin(d.r * .08 - phase * 3));
      final dr = burst * (30 + d.k * 10) * (.5 + d.q) + fl;
      final a = d.a + ring[d.k] + burst * .6 * (d.k.isOdd ? 1 : -1);
      final r = d.r + dr, sz = d.s * (.6 + .55 * wave * (.35 + nn)) * on;
      final rel = ((a - a0) % (math.pi * 2) + math.pi * 2) % (math.pi * 2);
      c.drawCircle(
        Offset(cx + math.cos(a) * r, cy + math.sin(a) * r),
        math.max(.3, sz),
        rel <= sw ? litPaint : (Paint()..color = withA(dot, off + .08 * wave)),
      );
    }
    if (flare * nn > .2 && _rand.nextDouble() < dt * 60 * flare * nn) {
      final a = _rand.nextDouble() * math.pi * 2,
          v = 80 + _rand.nextDouble() * 120;
      sparks.add(
        _Spark(
          cx + math.cos(a) * rr,
          cy + math.sin(a) * rr,
          math.cos(a) * v,
          math.sin(a) * v,
        ),
      );
    }
    sparks.removeWhere((p) {
      p.life += dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      if (p.life > .8) return true;
      fillCircle(c, Offset(p.x, p.y), 2, withA(dot, 1 - p.life / .8));
      return false;
    });
    if (times.changed && mt < 1) {
      strokeArc(
        c,
        ctr,
        60 + easeOut(mt) * 360,
        0,
        math.pi * 2,
        3 * (1 - mt) + .5,
        withA(dot, .8 * (1 - mt)),
      );
    }
    drawText(
      c,
      speedOrState(f),
      cx,
      cy - 4,
      size: 132,
      weight: FontWeight.w200,
      color: txt,
      align: TextAlign.center,
      spacing: -2,
      middle: true,
    );
    drawText(
      c,
      unitFor(f, 'KMH'),
      cx,
      cy + 66,
      size: 16,
      color: mut,
      align: TextAlign.center,
      spacing: 4,
      middle: true,
    );
    modeSplash(
      c,
      times,
      f.modeLabel,
      cx,
      cy - 100,
      30,
      dot,
      weight: FontWeight.w300,
      to: 14,
    );
    final out = f.regen ? 'REGEN' : '${(f.powerFraction * 100).round()}%';
    drawText(
      c,
      out,
      300,
      388,
      size: 46,
      weight: FontWeight.w300,
      color: txt,
      align: TextAlign.right,
    );
    drawText(
      c,
      f.regen ? '${f.powerKw.abs().toStringAsFixed(1)} KW' : 'POWER',
      300,
      418,
      size: 14,
      color: mut,
      align: TextAlign.right,
      spacing: 3,
    );
    drawText(
      c,
      f.rangeKnown ? '${f.range}' : '--',
      980,
      388,
      size: 46,
      weight: FontWeight.w300,
      color: txt,
    );
    drawText(c, 'KM', 980, 418, size: 14, color: mut, spacing: 3);
    drawText(
      c,
      f.modeLabel,
      470,
      112,
      size: 15,
      color: dot,
      align: TextAlign.right,
      spacing: 4,
    );
    drawText(
      c,
      'TRIP ${f.tripKm.toStringAsFixed(1)}',
      810,
      112,
      size: 15,
      color: mut,
      spacing: 4,
    );
    turnSignal(
      c,
      SignalStyle.dots,
      const Offset(250 - 17, 480),
      -1,
      f.turnLeft,
      times.now,
      40,
      dim: dim,
    );
    turnSignal(
      c,
      SignalStyle.dots,
      const Offset(1030 + 17, 480),
      1,
      f.turnRight,
      times.now,
      40,
      dim: dim,
    );
    drawText(
      c,
      f.batteryKnown ? 'BATTERY ${f.battery}%' : 'BATTERY --',
      48,
      688,
      size: 15,
      color: mut,
      spacing: 3,
    );
    drawText(
      c,
      'ODO ${f.odometerKm.floor()} KM',
      1232,
      688,
      size: 15,
      color: mut,
      align: TextAlign.right,
      spacing: 3,
    );
  }
}
