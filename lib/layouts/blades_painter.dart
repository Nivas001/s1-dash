import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// RS Blades: mirrored banks of glass blades lean in toward a central
/// circle and reflect in a dark floor. Blades light from the centre out with
/// speed (outside in when reversing), flip over one by one on a mode change,
/// and sweep on and off at start-up.
const _night = {
  RideMode.eco: Pal(
    {'lit': Color(0xFF5CF2C4), 'haze': Color(0xFF0B3A2F)},
    {'lean': .17, 'sheen': .6, 'strobe': 0},
  ),
  RideMode.normal: Pal(
    {'lit': Color(0xFFFFFFFF), 'haze': Color(0xFF18181A)},
    {'lean': .22, 'sheen': 1, 'strobe': 0},
  ),
  RideMode.sport: Pal(
    {'lit': Color(0xFFFF1A0A), 'haze': Color(0xFF3C0707)},
    {'lean': .3, 'sheen': 1.7, 'strobe': 0},
  ),
  RideMode.hyper: Pal(
    {'lit': Color(0xFFFF1744), 'haze': Color(0xFF55041A)},
    {'lean': .37, 'sheen': 2.8, 'strobe': 1},
  ),
  RideMode.reverse: Pal(
    {'lit': Color(0xFFFFB020), 'haze': Color(0xFF3A2A08)},
    {'lean': .22, 'sheen': .8, 'strobe': 0},
  ),
};
const _day = {
  RideMode.eco: Pal(
    {'lit': Color(0xFF0F9D76), 'haze': Color(0xFFD6EFE8)},
    {'lean': .17, 'sheen': .6, 'strobe': 0},
  ),
  RideMode.normal: Pal(
    {'lit': Color(0xFF1B1D21), 'haze': Color(0xFFE9EAEC)},
    {'lean': .22, 'sheen': 1, 'strobe': 0},
  ),
  RideMode.sport: Pal(
    {'lit': Color(0xFFD00000), 'haze': Color(0xFFF3D6D6)},
    {'lean': .3, 'sheen': 1.7, 'strobe': 0},
  ),
  RideMode.hyper: Pal(
    {'lit': Color(0xFFE0002E), 'haze': Color(0xFFF6CFD7)},
    {'lean': .37, 'sheen': 2.8, 'strobe': 1},
  ),
  RideMode.reverse: Pal(
    {'lit': Color(0xFFC27C00), 'haze': Color(0xFFF3E7CC)},
    {'lean': .22, 'sheen': .8, 'strobe': 0},
  ),
};

class BladesArt extends LayoutArt {
  double sheen = 0, strobe = 0, power = 0;

  static List<List<Offset>> _geom(double lean) {
    final out = <List<Offset>>[];
    var x = 516.0;
    for (var i = 0; i < 9; i++) {
      final d = i / 8,
          h = 86 + 150 * d,
          w = 30 + 44 * d,
          gap = 10 + 8 * d,
          x1 = x,
          x0 = x - w;
      const yc = 340.0;
      final yt = yc - h / 2, yb = yc + h / 2, l2 = h * lean;
      out.add([
        Offset(x0, yt),
        Offset(x1, yt + h * .05),
        Offset(x1 + l2, yb),
        Offset(x0 + l2, yb - h * .03),
      ]);
      x = x0 - gap;
    }
    return out;
  }

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final pals = n ? _night : _day;
    final m = blendMode(pals, times);
    final litC = m.col('lit'), haze = m.col('haze');
    final bg0 = n ? const Color(0xFF0B0B0C) : const Color(0xFFF2F3F5),
        bg1 = n ? const Color(0xFF000000) : const Color(0xFFDCDEE2);
    final edge = n ? const Color(0xFFFFFFFF) : const Color(0xFF14161A);
    final txt = n ? const Color(0xFFF2F2F2) : const Color(0xFF111214);
    final mut = n ? const Color(0x80F2F2F2) : const Color(0x8C111214);
    final dim = n ? const Color(0x29F2F2F2) : const Color(0x29111214);
    const cx = 640.0, cy = 340.0, ctr = Offset(cx, cy);
    final full = Offset.zero & layoutSize,
        nn = clampD(f.speed / 120, 0, 1),
        mt = times.modeT;
    final blades = _geom(m.num('lean') + f.powerFraction * (f.regen ? 0 : .08));
    c.drawRect(
      full,
      Paint()..shader = linearV(0, 768, [bg0, bg0, bg1], [0, .62, 1]),
    );
    radialGlow(c, full, ctr, 640, haze, n ? .9 : .8, inner: 40 / 640);
    c.drawRect(
      const Rect.fromLTWH(0, 470, 1280, 1.5),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(1280, 0),
          [const Color(0x00000000), withA(edge, .2), const Color(0x00000000)],
          [0, .5, 1],
        ),
    );
    sheen += dt * (.4 + nn * 3) * m.num('sheen');
    strobe += dt * 6 * m.num('strobe');
    var lit = nn * 9;
    if (times.booting(1.8)) {
      final bk = times.bootK(1.8);
      lit = math.max(lit * bk, 9 * math.sin(math.pi * math.min(1, bk * 1.25)));
    }
    final inT = times.changed && mt < 1.2;
    final prevC = pals[times.prevMode]!.col('lit'),
        curC = pals[times.mode]!.col('lit');
    final strobeK = m.num('strobe');

    void blade(List<Offset> pts, int i, bool refl) {
      final j = f.reverse ? 8 - i : i;
      final on = j < lit, part = clampD(lit - j, 0, 1);
      var col = curC;
      var scx = 1.0, flash = 0.0;
      if (inT) {
        final p = clampD((mt - i * .06) / .42, 0, 1);
        scx = math.cos(math.pi * p).abs();
        col = p < .5 ? prevC : curC;
        flash = math.sin(math.pi * p);
      }
      final bx = (pts[0].dx + pts[2].dx) / 2;
      final pp = [
        for (final o in pts)
          Offset(bx + (o.dx - bx) * math.max(.04, scx), o.dy),
      ];
      final sh = math.exp(-math.pow(i - (sheen % 13) + 2, 2) / 1.6);
      final st = strobeK > .05
          ? math.exp(-math.pow(i - (strobe % 14) + 2, 2) / .8) * strobeK
          : 0.0;
      final a1 = on ? .52 * part + .08 : .08, a2 = on ? .12 * part + .02 : .02;
      final shape = polyPath(pp);
      c.drawPath(
        shape,
        Paint()
          ..shader = ui.Gradient.linear(pp[0], pp[2], [
            withA(col, a1 + sh * .18 + flash * .4),
            withA(col, a2 + flash * .1),
          ]),
      );
      if (st > .02) {
        c.drawPath(
          shape,
          Paint()..color = withA(const Color(0xFFFFFFFF), st * .45),
        );
      }
      final front = [(pp[0], pp[3])];
      strokeLines(
        c,
        front,
        withA(col, on ? .6 + .4 * part : .32 + flash * .6),
        on ? 2.6 : 1.6,
        glow: (on || flash > .1) && !refl && n ? 18 : 0,
      );
      c.drawPath(
        Path()
          ..moveTo(pp[0].dx, pp[0].dy)
          ..lineTo(pp[1].dx, pp[1].dy)
          ..lineTo(pp[2].dx, pp[2].dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = withA(edge, on ? .25 : .1),
      );
    }

    void all(bool refl) {
      for (var i = 8; i >= 0; i--) {
        blade(blades[i], i, refl);
        blade([for (final o in blades[i]) Offset(1280 - o.dx, o.dy)], i, refl);
      }
    }

    c.saveLayer(full, Paint()..color = const Color(0x29000000));
    c.translate(0, 940);
    c.scale(1, -1);
    all(true);
    c.restore();
    c.drawRect(
      const Rect.fromLTWH(0, 470, 1280, 250),
      Paint()..shader = linearV(470, 700, [withA(bg1, 0), bg1]),
    );
    all(false);
    if (inT) {
      strokeArc(
        c,
        ctr,
        118 + easeOut(clampD(mt / .9, 0, 1)) * 520,
        0,
        math.pi * 2,
        4 * (1 - mt / 1.2) + .5,
        withA(litC, .7 * (1 - mt / 1.2)),
      );
    }
    c.drawCircle(
      ctr,
      118,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(cx, cy - 40),
          120,
          [
            n ? const Color(0xFF141416) : const Color(0xFFFFFFFF),
            n ? const Color(0xFF050506) : const Color(0xFFE9EAEC),
          ],
          [10 / 120, 1],
        ),
    );
    final bk2 = times.booting(1.8) ? easeOut(times.bootK(1.8)) : 1.0;
    strokeArc(
      c,
      ctr,
      118,
      -math.pi / 2,
      math.pi * 2 * bk2,
      2,
      withA(litC, .75),
    );
    strokeArc(c, ctr, 106, 0, math.pi * 2, 1, withA(edge, .12));
    drawText(
      c,
      speedOrState(f),
      cx,
      cy + 4,
      size: 100,
      weight: FontWeight.w200,
      color: txt,
      align: TextAlign.center,
      spacing: -2,
      middle: true,
    );
    drawText(
      c,
      unitFor(f, 'KM/H'),
      cx,
      cy + 60,
      size: 14,
      color: mut,
      align: TextAlign.center,
      spacing: 4,
      middle: true,
    );
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: ctr, radius: 110)));
    final lk = inT ? easeOut(clampD(mt / .6, 0, 1)) : 1.0;
    if (lk < 1) {
      drawText(
        c,
        _label(times.prevMode),
        cx,
        cy - 56 - 24 * lk,
        size: 13,
        weight: FontWeight.w600,
        color: withA(prevC, 1 - lk),
        align: TextAlign.center,
        spacing: 5,
        middle: true,
      );
    }
    drawText(
      c,
      f.modeLabel,
      cx,
      cy - 56 + 24 * (1 - lk),
      size: 13,
      weight: FontWeight.w600,
      color: withA(litC, lk),
      align: TextAlign.center,
      spacing: 5,
      middle: true,
    );
    c.restore();
    turnSignal(
      c,
      SignalStyle.blades,
      const Offset(540 - 16, 180),
      -1,
      f.turnLeft,
      times.now,
      34,
      dim: dim,
    );
    turnSignal(
      c,
      SignalStyle.blades,
      const Offset(740 + 16, 180),
      1,
      f.turnRight,
      times.now,
      34,
      dim: dim,
    );
    drawText(
      c,
      'RS',
      cx,
      186,
      size: 18,
      weight: FontWeight.w600,
      color: litC,
      align: TextAlign.center,
      spacing: 6,
    );
    power = lerpD(power, f.regen ? 0 : f.powerFraction, math.min(1, dt * 6));
    c.drawRect(const Rect.fromLTWH(540, 500, 200, 2), Paint()..color = dim);
    c.drawRect(Rect.fromLTWH(540, 500, 200 * power, 2), Paint()..color = litC);
    drawText(
      c,
      f.regen
          ? 'REGEN ${f.powerKw.abs().toStringAsFixed(1)} KW'
          : 'POWER ${(power * 100).round()}%',
      cx,
      526,
      size: 13,
      color: mut,
      align: TextAlign.center,
      spacing: 4,
    );
    final cells = [
      ('TRIP', '${f.tripKm.toStringAsFixed(1)} km'),
      ('ODO', '${f.odometerKm.floor()} km'),
      ('RANGE', f.rangeKnown ? '${f.range} km' : '--'),
      ('BATTERY', f.batteryKnown ? '${f.battery}%' : '--'),
    ];
    for (var i = 0; i < cells.length; i++) {
      final x = 280 + i * 240.0;
      drawText(
        c,
        cells[i].$1,
        x,
        650,
        size: 12,
        color: mut,
        align: TextAlign.center,
        spacing: 4,
      );
      drawText(
        c,
        cells[i].$2,
        x,
        682,
        size: 22,
        color: txt,
        align: TextAlign.center,
        spacing: 1,
      );
    }
  }

  static String _label(RideMode m) =>
      m == RideMode.reverse ? 'REVERSE' : m.name.toUpperCase();
}
