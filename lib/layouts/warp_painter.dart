import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Warp: a starfield. Parked, the stars drift and twinkle; with speed they
/// stretch into streaks rushing out from the centre, and Hyper opens a tunnel
/// of rings. A mode change makes a short jump with a burst of light; the
/// start-up holds the stars as points, then jumps.
const _night = {
  RideMode.eco: Pal(
    {
      'st': Color(0xFFA8F7DA),
      'core': Color(0xFF14B88A),
      'acc': Color(0xFF2FE39A),
    },
    {'tun': 0},
  ),
  RideMode.normal: Pal(
    {
      'st': Color(0xFFD4E8FF),
      'core': Color(0xFF2F6BFF),
      'acc': Color(0xFF5CC8FF),
    },
    {'tun': 0},
  ),
  RideMode.sport: Pal(
    {
      'st': Color(0xFFFFD6BC),
      'core': Color(0xFFFF4D1F),
      'acc': Color(0xFFFF7A3A),
    },
    {'tun': .35},
  ),
  RideMode.hyper: Pal(
    {
      'st': Color(0xFFF0D2FF),
      'core': Color(0xFFB23CFF),
      'acc': Color(0xFFD65CFF),
    },
    {'tun': 1},
  ),
  RideMode.reverse: Pal(
    {
      'st': Color(0xFFFFEAB8),
      'core': Color(0xFFFF9A1A),
      'acc': Color(0xFFFFB020),
    },
    {'tun': 0},
  ),
};
const _day = {
  RideMode.eco: Pal(
    {
      'st': Color(0xFF0B5E46),
      'core': Color(0xFF9FE8CF),
      'acc': Color(0xFF0C9955),
    },
    {'tun': 0},
  ),
  RideMode.normal: Pal(
    {
      'st': Color(0xFF163A73),
      'core': Color(0xFFA9C8FF),
      'acc': Color(0xFF1D6FD8),
    },
    {'tun': 0},
  ),
  RideMode.sport: Pal(
    {
      'st': Color(0xFF8A2410),
      'core': Color(0xFFFFC2A8),
      'acc': Color(0xFFD0401A),
    },
    {'tun': .35},
  ),
  RideMode.hyper: Pal(
    {
      'st': Color(0xFF5B1780),
      'core': Color(0xFFE2B8FF),
      'acc': Color(0xFF9A2BC0),
    },
    {'tun': 1},
  ),
  RideMode.reverse: Pal(
    {
      'st': Color(0xFF7A5206),
      'core': Color(0xFFFFDF9E),
      'acc': Color(0xFFB45309),
    },
    {'tun': 0},
  ),
};

class _Star {
  _Star(this.a, this.r, this.sp);
  double a, r;
  final double sp;
}

class WarpArt extends LayoutArt {
  WarpArt() {
    for (var i = 0; i < 340; i++) {
      stars.add(
        _Star(
          _rand.nextDouble() * math.pi * 2,
          _rand.nextDouble() * 1.2 + .02,
          .6 + _rand.nextDouble() * .8,
        ),
      );
    }
  }

  final _rand = math.Random(912);
  final stars = <_Star>[];
  double rot = 0, tunnel = 0;

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final m = blendMode(n ? _night : _day, times);
    final stC = m.col('st'), core = m.col('core'), acc = m.col('acc');
    final bg0 = n ? const Color(0xFF03040A) : const Color(0xFFF1F4F9),
        bg1 = n ? const Color(0xFF0A0D1C) : const Color(0xFFDDE4EF);
    final txt = n ? const Color(0xFFF2F6FF) : const Color(0xFF0E1424);
    final mut = n ? const Color(0x99DCE6FF) : const Color(0x990E1424);
    final dim = n ? const Color(0x1FDCE6FF) : const Color(0x1F0E1424);
    final glass = n ? const Color(0xD60A0D1A) : const Color(0xD6FFFFFF),
        glassL = n ? const Color(0x29AABEFF) : const Color(0x1A0E1424);
    final disc = n ? const Color(0x8C020308) : const Color(0x9EFFFFFF);
    const vx = 640.0, vy = 330.0, ctr = Offset(vx, vy);
    final full = Offset.zero & layoutSize,
        nn = clampD(f.speed / 120, 0, 1),
        mt = times.modeT;
    final bk = times.booting(2.8) ? times.bootK(2.8) : 1.0;
    final dir = f.reverse ? -1 : 1;
    c.drawRect(
      full,
      Paint()
        ..shader = ui.Gradient.radial(
          ctr,
          900,
          [withA(core, n ? .32 + .2 * nn : .5), bg1, bg0],
          [10 / 900, .35, 1],
        ),
    );
    var boost = 0.0;
    if (times.changed && mt < .9) boost = math.sin(mt / .9 * math.pi) * 1.3;
    if (bk < 1) {
      boost = math.max(
        boost,
        bk < .25
            ? 0
            : (bk < .6
                  ? easeIO((bk - .25) / .35) * 2.2
                  : 2.2 * (1 - easeIO((bk - .6) / .4))),
      );
    }
    final still = bk < .25;
    final vel = (.012 + nn * 1.15 + boost) * dir,
        tail = clampD(.015 + nn * .45 + boost * .32, 0, .88);
    final buckets = [
      <(Offset, Offset)>[],
      <(Offset, Offset)>[],
      <(Offset, Offset)>[],
    ];
    for (final p in stars) {
      if (!still) p.r += dt * vel * (.12 + p.r * 1.5) * p.sp;
      if (p.r > 1.25) {
        p.r = .02 + _rand.nextDouble() * .08;
        p.a = _rand.nextDouble() * math.pi * 2;
      }
      if (p.r < .015) {
        p.r = 1.2;
        p.a = _rand.nextDouble() * math.pi * 2;
      }
      final r0 = math.max(.005, p.r * (1 - tail * (.6 + .4 * p.sp)));
      final cs = math.cos(p.a), sn = math.sin(p.a);
      buckets[p.r < .35 ? 0 : (p.r < .75 ? 1 : 2)].add((
        Offset(vx + cs * r0 * 900, vy + sn * r0 * 720),
        Offset(vx + cs * p.r * 900 + .01, vy + sn * p.r * 720),
      ));
    }
    final twinkle = nn < .05 && boost < .1
        ? .75 + .25 * math.sin(times.now * 3)
        : 1.0;
    const looks = [(.32, 1.0), (.6, 1.6), (.95, 2.4)];
    for (var i = 0; i < 3; i++) {
      strokeLines(
        c,
        buckets[i],
        withA(stC, looks[i].$1 * twinkle),
        looks[i].$2,
      );
    }
    tunnel = (tunnel + dt * (.2 + nn * 1.4) * dir + 10) % 1;
    final tun = m.num('tun');
    if (tun > .01) {
      for (var k = 0; k < 7; k++) {
        final fk = (tunnel + k / 7) % 1, rr = fk * fk * 1100;
        c.drawOval(
          Rect.fromCenter(center: ctr, width: rr * 2, height: rr * 1.56),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1 + fk * 4
            ..color = withA(acc, tun * (1 - fk) * fk * 1.6 * (.3 + .7 * nn)),
        );
      }
    }
    if (times.changed && mt < .8) {
      final rr = easeOut(mt / .8) * 1000;
      c.drawOval(
        Rect.fromCenter(center: ctr, width: rr * 2, height: rr * 1.56),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * (1 - mt / .8) + 1
          ..color = withA(stC, (1 - mt / .8) * .8),
      );
    }
    c.drawRect(
      const Rect.fromLTWH(0, 0, 1280, 110),
      Paint()..shader = linearV(0, 110, [withA(bg0, .85), withA(bg0, 0)]),
    );
    final ra = easeOut(clampD(bk * 1.8 - .6, 0, 1));
    if (ra > 0) {
      c.saveLayer(full, Paint()..color = withA(const Color(0xFF000000), ra));
      fillCircle(c, ctr, 142, disc);
      rot += dt * (.08 + nn * .7) * dir;
      final ticks = <(Offset, Offset)>[], big = <(Offset, Offset)>[];
      for (var i = 0; i < 72; i++) {
        final a = rot + i * math.pi * 2 / 72,
            isBig = i % 6 == 0,
            r1 = isBig ? 162.0 : 157.0;
        (isBig ? big : ticks).add((
          Offset(vx + math.cos(a) * 150, vy + math.sin(a) * 150),
          Offset(vx + math.cos(a) * r1, vy + math.sin(a) * r1),
        ));
      }
      strokeLines(c, ticks, dim, 1);
      strokeLines(c, big, withA(acc, .8), 2);
      const a0 = 135 * math.pi / 180, sw = 270 * math.pi / 180;
      strokeArc(c, ctr, 176, a0, sw, 3, dim);
      if (nn > .003) {
        strokeArc(c, ctr, 176, a0, sw * nn, 5, acc, glow: n ? 18 : 6);
      }
      drawText(
        c,
        f.modeLabel,
        vx,
        vy - 62,
        size: 14,
        weight: FontWeight.w700,
        color: acc,
        align: TextAlign.center,
        spacing: 6,
      );
      drawText(
        c,
        speedOrState(f),
        vx,
        vy + 34,
        size: 108,
        weight: FontWeight.w500,
        color: txt,
        align: TextAlign.center,
        spacing: -3,
      );
      drawText(
        c,
        unitFor(f, 'km/h'),
        vx,
        vy + 70,
        size: 17,
        weight: FontWeight.w500,
        color: mut,
        align: TextAlign.center,
        spacing: 2,
      );
      c.restore();
    }
    final ca = clampD(bk * 2 - .6, 0, 1);
    if (ca > 0) {
      c.saveLayer(full, Paint()..color = withA(const Color(0xFF000000), ca));
      final band = Path()
        ..moveTo(60, 720)
        ..lineTo(60, 640)
        ..quadraticBezierTo(640, 548, 1220, 640)
        ..lineTo(1220, 720)
        ..close();
      c.drawPath(band, Paint()..color = glass);
      c.drawPath(
        band,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = glassL,
      );
      final cells = [
        ('BATTERY', f.batteryKnown ? '${f.battery}%' : '--', 250.0, 672.0),
        ('RANGE', f.rangeKnown ? '${f.range} km' : '--', 430.0, 640.0),
        ('TRIP', '${f.tripKm.toStringAsFixed(1)} km', 850.0, 640.0),
        ('ODO', '${f.odometerKm.floor()} km', 1030.0, 672.0),
      ];
      for (final (l, val, x, y) in cells) {
        drawText(
          c,
          l,
          x,
          y - 24,
          size: 11,
          weight: FontWeight.w700,
          color: mut,
          align: TextAlign.center,
          spacing: 3,
        );
        drawText(
          c,
          val,
          x,
          y,
          size: 22,
          weight: FontWeight.w500,
          color: txt,
          align: TextAlign.center,
        );
      }
      final regenC = n ? const Color(0xFF2FE39A) : const Color(0xFF0C9955);
      drawText(
        c,
        '${f.regen ? 'REGEN ' : ''}${f.powerKw.abs().toStringAsFixed(1)} kW',
        640,
        640,
        size: 18,
        weight: FontWeight.w500,
        color: f.regen ? regenC : txt,
        align: TextAlign.center,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(540, 656, 200, 4),
          const Radius.circular(2),
        ),
        Paint()..color = dim,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(540, 656, math.max(4, 200 * f.powerFraction), 4),
          const Radius.circular(2),
        ),
        Paint()..color = f.regen ? regenC : acc,
      );
      c.restore();
    }
    turnSignal(
      c,
      SignalStyle.streaks,
      const Offset(vx - 232 - 19, vy),
      -1,
      f.turnLeft,
      times.now,
      44,
      dim: dim,
    );
    turnSignal(
      c,
      SignalStyle.streaks,
      const Offset(vx + 232 + 19, vy),
      1,
      f.turnRight,
      times.now,
      44,
      dim: dim,
    );
    modeSplash(
      c,
      times,
      f.modeLabel,
      vx,
      vy - 210,
      20,
      acc,
      weight: FontWeight.w700,
    );
  }
}
