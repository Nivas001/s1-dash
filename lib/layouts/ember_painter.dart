import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Ember: a wide capsule of glowing radial ticks around a sunset road. The
/// left half of the ring fills with speed, the right half with power. A mode
/// change empties the ring into the top and redraws it in the new colour; the
/// start-up draws it as a circle that stretches into the capsule.
const _night = {
  RideMode.eco: Pal({
    'a': Color(0xFF2FE0B0),
    'b': Color(0xFF12A596),
    'sun': Color(0xFFA8F7DF),
    'hz': Color(0xFF1E8F7C),
  }),
  RideMode.normal: Pal({
    'a': Color(0xFFFFA340),
    'b': Color(0xFFE0681E),
    'sun': Color(0xFFFFD6A0),
    'hz': Color(0xFFC2531C),
  }),
  RideMode.sport: Pal({
    'a': Color(0xFFFF3A26),
    'b': Color(0xFFD42412),
    'sun': Color(0xFFFFB490),
    'hz': Color(0xFFC0230F),
  }),
  RideMode.hyper: Pal({
    'a': Color(0xFFFF2D6A),
    'b': Color(0xFFC8168A),
    'sun': Color(0xFFFFA0C8),
    'hz': Color(0xFFB0124E),
  }),
  RideMode.reverse: Pal({
    'a': Color(0xFFFFE2B0),
    'b': Color(0xFFD9B070),
    'sun': Color(0xFFFFF3DC),
    'hz': Color(0xFFC9A060),
  }),
};
const _day = {
  RideMode.eco: Pal({
    'a': Color(0xFF0C9973),
    'b': Color(0xFF0B6F6A),
    'sun': Color(0xFFC6F3E4),
    'hz': Color(0xFF86D3BD),
  }),
  RideMode.normal: Pal({
    'a': Color(0xFFD9700F),
    'b': Color(0xFFA8400E),
    'sun': Color(0xFFFFE2BF),
    'hz': Color(0xFFF0A46A),
  }),
  RideMode.sport: Pal({
    'a': Color(0xFFD21F12),
    'b': Color(0xFF93130A),
    'sun': Color(0xFFFFD6C8),
    'hz': Color(0xFFEC7A62),
  }),
  RideMode.hyper: Pal({
    'a': Color(0xFFC8165A),
    'b': Color(0xFF86105A),
    'sun': Color(0xFFFFD4E4),
    'hz': Color(0xFFE47AA6),
  }),
  RideMode.reverse: Pal({
    'a': Color(0xFFA87A1A),
    'b': Color(0xFF7A5A14),
    'sun': Color(0xFFFFF0D4),
    'hz': Color(0xFFE2C48A),
  }),
};

class EmberArt extends LayoutArt {
  double roadPhase = 0;
  double speedK = 0;
  double powerK = 0;

  static const _cx = 640.0, _cy = 384.0;

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final t = times.now;
    final m = blendMode(n ? _night : _day, times);
    final a = m.col('a'), b = m.col('b'), sun = m.col('sun'), hz = m.col('hz');
    final bg = n ? const Color(0xFF050202) : const Color(0xFFEFE8E3);
    final txt = n ? const Color(0xFFFBF3EF) : const Color(0xFF1A1210);
    final mut = n ? const Color(0x94F6E6E0) : const Color(0x991A1210);
    final dim = n ? const Color(0x21F6E6E0) : const Color(0x241A1210);
    final sky0 = n ? const Color(0xFF060203) : const Color(0xFFF8F1EC);
    final gnd = n ? const Color(0xFF0B0605) : const Color(0xFFD8CBC2);
    final hill = n ? const Color(0xFF140908) : const Color(0xFFC7B5AA);
    final road = n ? const Color(0xFF140B0A) : const Color(0xFFBFB0A6);
    final nn = clampD(f.speed / 120, 0, 1);
    final bk = times.booting(2.6) ? times.bootK(2.6) : 1.0;
    final dir = f.reverse ? -1 : 1;
    const ctr = Offset(_cx, _cy);

    c.drawRect(Offset.zero & layoutSize, Paint()..color = bg);
    c.drawRect(
      Offset.zero & layoutSize,
      Paint()
        ..shader = ui.Gradient.radial(
          ctr,
          760,
          [withA(b, n ? .2 + .1 * nn : .12), withA(b, 0)],
          [80 / 760, 1],
        ),
    );

    final bp = easeOut(clampD(bk / .38, 0, 1)),
        bm = easeIO(clampD((bk - .38) / .3, 0, 1));
    final cw = lerpD(300, 1060, bm), ch = lerpD(300, 400, bm);
    final top = _cy - ch / 2, bot = _cy + ch / 2, hy = _cy + ch * .12;
    final capsule = stadiumPath(ctr, cw, ch);

    // The scene inside the capsule.
    c.save();
    c.clipPath(capsule);
    final box = Rect.fromLTRB(_cx - cw / 2, top, _cx + cw / 2, bot);
    c.drawRect(
      Rect.fromLTRB(box.left, top, box.right, hy + 1),
      Paint()
        ..shader = linearV(
          top,
          hy,
          [sky0, withA(b, n ? .3 : .22), withA(hz, n ? .95 : .85)],
          [0, .65, 1],
        ),
    );
    final sa = (n ? .8 : .9) * (.65 + .35 * nn) * math.max(.15, bm);
    c.drawRect(
      box,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(_cx, hy),
          cw * .45,
          [withA(sun, sa), withA(a, sa * .5), withA(a, 0)],
          [0, .22, 1],
        ),
    );
    final hills = Path()..moveTo(box.left, hy);
    for (var x = box.left; x <= box.right + 20; x += 16) {
      hills.lineTo(
        x,
        hy - 5 - (math.sin(x * .009 + 1.3)).abs() * 16 - math.sin(x * .031) * 4,
      );
    }
    hills
      ..lineTo(box.right, hy)
      ..close();
    c.drawPath(hills, Paint()..color = hill);
    c.drawRect(
      Rect.fromLTRB(box.left, hy, box.right, bot),
      Paint()
        ..shader = linearV(
          hy,
          bot,
          [withA(hz, n ? .4 : .45), gnd, gnd],
          [0, .3, 1],
        ),
    );
    final dh = bot - hy;
    double yz(double z) => hy + dh / z;
    double xz(double o, double z) => _cx + o * 300 / z;
    final roadPath = Path()
      ..moveTo(xz(-1, 40), yz(40))
      ..lineTo(xz(1, 40), yz(40))
      ..lineTo(xz(1, .9), yz(.9))
      ..lineTo(xz(-1, .9), yz(.9))
      ..close();
    c.drawPath(
      roadPath,
      Paint()
        ..shader = linearV(hy, bot, [withA(hz, .5), road, road], [0, .35, 1]),
    );
    final edge = Paint()
      ..color = withA(a, n ? .55 : .6)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    c.drawLine(Offset(xz(-1, 40), yz(40)), Offset(xz(-1, .9), yz(.9)), edge);
    c.drawLine(Offset(xz(1, 40), yz(40)), Offset(xz(1, .9), yz(.9)), edge);
    roadPhase = (roadPhase + f.speed * dt * .06 * dir + 10) % 1;
    for (var i = 0; i < 22; i++) {
      final z = 1 + (i - roadPhase) * .8, z2 = z + .35;
      if (z < .9) continue;
      final dash = Path()
        ..moveTo(xz(-.03, z), yz(z))
        ..lineTo(xz(.03, z), yz(z))
        ..lineTo(xz(.03, z2), yz(z2))
        ..lineTo(xz(-.03, z2), yz(z2))
        ..close();
      c.drawPath(
        dash,
        Paint()..color = withA(sun, clampD(1.6 / z, 0, 1) * (n ? .75 : .9)),
      );
    }
    c.drawRect(
      Rect.fromLTWH(box.left, hy - 1, cw, 2),
      Paint()..color = withA(sun, (n ? .95 : .8) * math.max(.2, bm)),
    );
    if (f.mode == RideMode.hyper) {
      final ha = clampD(nn * 1.4 - .3, 0, 1) * .5;
      final shimmer = Paint()
        ..color = withA(sun, ha * .5)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke;
      for (var k = 0; k < 6; k++) {
        final yy = hy - 4 - k * 7;
        final p = Path();
        for (var x = box.left; x <= box.right; x += 10) {
          final w = math.sin(x * .05 + t * 8 + k) * 2;
          x == box.left ? p.moveTo(x, yy + w) : p.lineTo(x, yy + w);
        }
        c.drawPath(p, shimmer);
      }
    }
    if (f.lowBeam || f.highBeam) {
      final reach = f.highBeam ? 12.0 : 5.0;
      final beam = Path()
        ..moveTo(xz(-.25, .92), yz(.92))
        ..lineTo(xz(.25, .92), yz(.92))
        ..lineTo(xz(.8, reach), yz(reach))
        ..lineTo(xz(-.8, reach), yz(reach))
        ..close();
      c.drawPath(
        beam,
        Paint()
          ..shader = linearV(bot, yz(reach), [
            n ? const Color(0x33FFF5E6) : const Color(0x59FFFFFA),
            const Color(0x00FFF5E6),
          ]),
      );
    }
    c.drawRect(
      box,
      Paint()
        ..shader = linearV(
          top,
          bot,
          [
            n ? const Color(0x8C000000) : const Color(0x59FFFFFF),
            const Color(0x00000000),
            const Color(0x00000000),
            n ? const Color(0x99000000) : const Color(0x1F000000),
          ],
          [0, .35, .8, 1],
        ),
    );
    c.restore();

    // The tick ring: left half speed, right half power.
    speedK = lerpD(speedK, bk < 1 ? 0 : nn, math.min(1, dt * 5));
    powerK = lerpD(powerK, bk < 1 ? 0 : f.powerFraction, math.min(1, dt * 5));
    var prog = bk < 1 ? bp : 1.0;
    final mt = times.modeT;
    if (bk >= 1 && times.changed && mt < 1.25) {
      prog = mt < .35
          ? 1 - easeIO(mt / .35)
          : easeOut(clampD((mt - .35) / .9, 0, 1));
    }
    final len = stadiumLength(cw, ch);
    final count = (len / 8.5).round();
    final groups = List.generate(4, (_) => <(Offset, Offset)>[]);
    for (var i = 0; i < count; i++) {
      final s = i * len / count, d = math.min(s, len - s);
      if (d > prog * len / 2 + .01) continue;
      final (p, nrm) = stadiumPoint(ctr, cw, ch, s);
      var k = 0;
      if (s >= len / 2) {
        final fs = (s - len / 2) / (len / 2);
        if (fs <= speedK && speedK > .004) {
          k = (fs - speedK).abs() < .014 ? 3 : 1;
        }
      } else {
        final fp = (len / 2 - s) / (len / 2);
        if (fp <= powerK && powerK > .004) {
          k = (fp - powerK).abs() < .014 ? 3 : 2;
        }
      }
      final l = k > 0 ? 24.0 : 17.0;
      groups[k].add((p - nrm * 4, p - nrm * (4 + l)));
    }
    c.drawPath(
      capsule,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 34
        ..color = withA(a, .07 * bp),
    );
    strokeLines(c, groups[0], withA(a, n ? .22 : .25), 2.2);
    strokeLines(c, groups[1], a, 2.8, glow: n ? 16 : 5);
    strokeLines(
      c,
      groups[2],
      f.regen ? (n ? const Color(0xFF2FE0B0) : const Color(0xFF0C9973)) : b,
      2.8,
      glow: n ? 16 : 5,
    );
    strokeLines(
      c,
      groups[3],
      n ? const Color(0xFFFFFFFF) : b,
      3.4,
      glow: n ? 22 : 6,
    );
    c.drawPath(
      stadiumPath(ctr, cw + 14, ch + 14),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = withA(a, .18 * bp),
    );

    // Readouts.
    final ta = clampD(bk * 2.4 - 1.3, 0, 1);
    if (ta > 0) {
      c.saveLayer(
        Offset.zero & layoutSize,
        Paint()..color = withA(const Color(0xFF000000), ta),
      );
      final speed = speedOrState(f);
      drawText(
        c,
        speed,
        _cx,
        _cy + 14,
        size: 128,
        weight: FontWeight.w700,
        color: n ? const Color(0xFFFFFFFF) : txt,
        align: TextAlign.center,
        spacing: -2,
        shadows: [
          Shadow(
            color: n ? withA(a, .7) : const Color(0xCCFFFFFF),
            blurRadius: n ? 26 : 12,
          ),
        ],
      );
      final unit = unitFor(f, 'KM/H');
      if (unit.isNotEmpty) {
        drawText(
          c,
          unit,
          _cx,
          _cy + 36,
          size: 14,
          weight: FontWeight.w600,
          color: mut,
          align: TextAlign.center,
          spacing: 5,
        );
      }
      final label = f.modeLabel;
      final mw =
          textWidth(label, size: 15, weight: FontWeight.w700, spacing: 3) + 26;
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(_cx - 124 - mw, _cy - 58, mw, 28),
          const Radius.circular(5),
        ),
        Paint()..color = a,
      );
      drawText(
        c,
        label,
        _cx - 124 - mw / 2,
        _cy - 44,
        size: 15,
        weight: FontWeight.w700,
        color: n ? const Color(0xFF160806) : const Color(0xFFFFFFFF),
        align: TextAlign.center,
        spacing: 3,
        middle: true,
      );
      drawText(
        c,
        f.rangeKnown ? '${f.range}' : '--',
        _cx - 300,
        _cy - 14,
        size: 40,
        color: txt,
        align: TextAlign.center,
      );
      drawText(
        c,
        'RANGE · KM',
        _cx - 300,
        _cy + 12,
        size: 12,
        weight: FontWeight.w600,
        color: mut,
        align: TextAlign.center,
        spacing: 3,
      );
      drawText(
        c,
        f.powerKw.abs().toStringAsFixed(1),
        _cx + 300,
        _cy - 14,
        size: 40,
        color: txt,
        align: TextAlign.center,
      );
      drawText(
        c,
        f.regen ? 'REGEN · KW' : 'POWER · KW',
        _cx + 300,
        _cy + 12,
        size: 12,
        weight: FontWeight.w600,
        color: f.regen
            ? (n ? const Color(0xFF2FE0B0) : const Color(0xFF0C9973))
            : mut,
        align: TextAlign.center,
        spacing: 3,
      );
      const bw = 180.0, bx = _cx - bw / 2, by = _cy + 118;
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(bx - 14, by - 20, bw + 28, 42),
          const Radius.circular(10),
        ),
        Paint()..color = n ? const Color(0x73000000) : const Color(0x8CFFFFFF),
      );
      drawText(
        c,
        'BATTERY',
        bx,
        by - 6,
        size: 11,
        weight: FontWeight.w600,
        color: mut,
        spacing: 3,
      );
      drawText(
        c,
        f.batteryKnown ? '${f.battery}%' : '--',
        bx + bw,
        by - 6,
        size: 13,
        weight: FontWeight.w600,
        color: txt,
        align: TextAlign.right,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(bx, by + 4, bw, 5),
          const Radius.circular(3),
        ),
        Paint()..color = dim,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            bx,
            by + 4,
            math.max(5, bw * clampD(f.battery / 100, 0, 1)),
            5,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = f.battery < 20 ? const Color(0xFFFFB020) : a,
      );
      final cells = [
        ('ODO', '${f.odometerKm.floor()} km'),
        ('TRIP', '${f.tripKm.toStringAsFixed(1)} km'),
        ('MOTOR', '${f.motorTemp}°C'),
      ];
      for (var i = 0; i < cells.length; i++) {
        final x = 400 + i * 240.0;
        drawText(
          c,
          cells[i].$2,
          x,
          672,
          size: 20,
          color: txt,
          align: TextAlign.center,
        );
        drawText(
          c,
          cells[i].$1,
          x,
          692,
          size: 12,
          weight: FontWeight.w600,
          color: mut,
          align: TextAlign.center,
          spacing: 3,
        );
      }
      c.restore();
    }
    turnSignal(
      c,
      SignalStyle.flame,
      const Offset(62, _cy),
      -1,
      f.turnLeft,
      t,
      30,
      dim: dim,
    );
    turnSignal(
      c,
      SignalStyle.flame,
      const Offset(1218, _cy),
      1,
      f.turnRight,
      t,
      30,
      dim: dim,
    );
    // The mode name, rising under the capsule's top after a change.
    if (times.changed && mt < 1.8 && mt >= 0) {
      final al = mt < .22 ? mt / .22 : (mt > 1.2 ? (1.8 - mt) / .6 : 1.0);
      final sc = 1 + .28 * math.pow(1 - math.min(1, mt / .5), 3);
      c.save();
      c.translate(_cx, _cy - 128);
      c.scale(sc.toDouble());
      drawText(
        c,
        f.modeLabel,
        0,
        0,
        size: 20,
        weight: FontWeight.w700,
        color: withA(a, clampD(al, 0, 1)),
        align: TextAlign.center,
        spacing: lerpD(36, 10, easeOut(math.min(1, mt / .7))),
        middle: true,
      );
      c.restore();
    }
  }
}
