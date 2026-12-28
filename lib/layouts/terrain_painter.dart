import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Terrain: bold Swiss type beside a landscape of stacked ridgelines. The
/// ridges roll toward you at your speed and rise with the power you use; a
/// mode change sends a ripple through them, and the start-up draws them in
/// from the back.
const _night = {
  RideMode.eco: Pal({'acc': Color(0xFF2FD38A)}, {'amp': .65, 'spd': .6}),
  RideMode.normal: Pal({'acc': Color(0xFF4F9DFF)}, {'amp': 1, 'spd': 1}),
  RideMode.sport: Pal({'acc': Color(0xFFFF4D2E)}, {'amp': 1.35, 'spd': 1.4}),
  RideMode.hyper: Pal({'acc': Color(0xFFF03CD6)}, {'amp': 1.85, 'spd': 2}),
  RideMode.reverse: Pal({'acc': Color(0xFFFFB020)}, {'amp': .8, 'spd': -.7}),
};
const _day = {
  RideMode.eco: Pal({'acc': Color(0xFF0C9955)}, {'amp': .65, 'spd': .6}),
  RideMode.normal: Pal({'acc': Color(0xFF1D5FD0)}, {'amp': 1, 'spd': 1}),
  RideMode.sport: Pal({'acc': Color(0xFFD42A12)}, {'amp': 1.35, 'spd': 1.4}),
  RideMode.hyper: Pal({'acc': Color(0xFFB0169C)}, {'amp': 1.85, 'spd': 2}),
  RideMode.reverse: Pal({'acc': Color(0xFFB45309)}, {'amp': .8, 'spd': -.7}),
};

class TerrainArt extends LayoutArt {
  double z = 0, power = 0;

  static const _rows = 30, _gap = 18.5, _y0 = 120.0, _x0 = 430.0, _x1 = 1250.0;

  static double _hash(int k, int j) {
    final x = math.sin(k * 127.1 + j * 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final m = blendMode(n ? _night : _day, times);
    final acc = m.col('acc');
    final bg = n ? const Color(0xFF0B0B0C) : const Color(0xFFF2F0EA);
    final txt = n ? const Color(0xFFF2F0EA) : const Color(0xFF151410);
    final mut = n ? const Color(0x8CF2F0EA) : const Color(0x94151410);
    final dim = n ? const Color(0x24F2F0EA) : const Color(0x24151410);
    final line = n ? const Color(0xFFF2F0EA) : const Color(0xFF151410);
    final full = Offset.zero & layoutSize,
        nn = clampD(f.speed / 120, 0, 1),
        mt = times.modeT;
    final bk = times.booting(2.4) ? times.bootK(2.4) : 1.0;
    c.drawRect(full, Paint()..color = bg);
    z += dt * (.25 + nn * 3.4) * m.num('spd');
    power = lerpD(power, f.regen ? 0 : f.powerFraction, math.min(1, dt * 3));
    final base = z.floor(), fr = z - base;
    final amp = 58 * m.num('amp') * (.55 + .6 * power);
    final wave = times.changed && mt < 1.3 ? mt / 1.3 * (_rows + 4) - 2 : -99.0;
    final reveal = bk < 1 ? bk * _rows * 1.25 : 99.0;
    final fillP = Paint()..color = bg;
    final strokeP = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    c.save();
    c.clipRect(const Rect.fromLTRB(_x0, 0, _x1, 768));
    for (var i = -1; i < _rows; i++) {
      if (i > reveal) break;
      final y = _y0 + (i + fr) * _gap, k = i - base;
      final depth = clampD((y - _y0) / (_rows * _gap), 0, 1);
      final ra = clampD((y - _y0) / 30, 0, 1) * (.25 + .75 * depth);
      final wb = math.exp(-math.pow(i - wave, 2) / 2) * 1.2;
      final ph = [_hash(k, 0), _hash(k, 1), _hash(k, 2), _hash(k, 3)];
      final ridge = Path()..moveTo(_x0, y);
      for (var x = _x0; x <= _x1; x += 6) {
        final e = math.exp(-math.pow((x - 860) / (210 + depth * 60), 2)) + .06;
        final nz =
            .5 * math.pow(.5 + .5 * math.sin(x * .021 + ph[0] * 6.28), 3) +
            .35 * math.pow(.5 + .5 * math.sin(x * .047 + ph[1] * 6.28), 4) +
            .25 *
                math.pow(
                  .5 + .5 * math.sin(x * .09 + ph[2] * 6.28 + times.now * .3),
                  6,
                ) +
            .15 * (.5 + .5 * math.sin(x * .013 + ph[3] * 6.28));
        ridge.lineTo(x, y - e * nz * amp * (.4 + .8 * depth) * (1 + wb));
      }
      final solid = Path.from(ridge)
        ..lineTo(_x1, y + 60)
        ..lineTo(_x0, y + 60)
        ..close();
      c.drawPath(solid, fillP);
      final accent = ((k % 6) + 6) % 6 == 0;
      strokeP
        ..strokeWidth = accent ? 2 : 1.3
        ..color = accent || wb > .3
            ? withA(acc, ra)
            : withA(line, (n ? .82 : .86) * ra);
      c.drawPath(ridge, strokeP);
    }
    c.restore();
    c.drawRect(
      const Rect.fromLTWH(_x0, 0, 110, 768),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(_x0, 0),
          const Offset(_x0 + 110, 0),
          [bg, withA(bg, 0)],
        ),
    );
    final ta = clampD(bk * 2 - .3, 0, 1);
    if (ta > 0) {
      c.saveLayer(full, Paint()..color = withA(const Color(0xFF000000), ta));
      c.drawRect(const Rect.fromLTWH(62, 150, 34, 6), Paint()..color = acc);
      drawText(
        c,
        f.modeLabel,
        108,
        154,
        size: 15,
        weight: FontWeight.w800,
        color: txt,
        spacing: 5,
        middle: true,
      );
      drawText(
        c,
        speedOrState(f),
        56,
        370,
        size: 196,
        weight: FontWeight.w800,
        color: txt,
        spacing: -10,
      );
      drawText(
        c,
        unitFor(f, 'km/h'),
        64,
        410,
        size: 20,
        weight: FontWeight.w700,
        color: mut,
        spacing: 1,
      );
      final rule = Paint()
        ..color = n ? const Color(0x29F2F0EA) : const Color(0x29151410);
      c.drawRect(const Rect.fromLTWH(62, 446, 330, 1), rule);
      c.drawRect(const Rect.fromLTWH(62, 536, 330, 1), rule);
      c.drawRect(const Rect.fromLTWH(226, 456, 1, 160), rule);
      final cells = [
        ('RANGE', f.rangeKnown ? '${f.range}' : '--', 'km', 62.0, 474.0),
        ('TRIP', f.tripKm.toStringAsFixed(1), 'km', 242.0, 474.0),
        (
          f.regen ? 'REGEN' : 'POWER',
          f.powerKw.abs().toStringAsFixed(1),
          'kW',
          62.0,
          564.0,
        ),
        ('BATTERY', f.batteryKnown ? '${f.battery}' : '--', '%', 242.0, 564.0),
      ];
      for (final (l, val, u, x, y) in cells) {
        drawText(
          c,
          l,
          x,
          y,
          size: 12,
          weight: FontWeight.w700,
          color: mut,
          spacing: 3,
        );
        drawText(
          c,
          val,
          x,
          y + 40,
          size: 32,
          weight: FontWeight.w800,
          color: txt,
          spacing: -.5,
        );
        drawText(
          c,
          u,
          x +
              6 +
              textWidth(val, size: 32, weight: FontWeight.w800, spacing: -.5),
          y + 40,
          size: 14,
          weight: FontWeight.w700,
          color: mut,
        );
      }
      drawText(
        c,
        'ODO ${f.odometerKm.floor()} KM  ·  MOTOR ${f.motorTemp}°C',
        62,
        690,
        size: 12,
        weight: FontWeight.w700,
        color: mut,
        spacing: 2,
      );
      c.restore();
    }
    turnSignal(
      c,
      SignalStyle.ridges,
      const Offset(300 - 14, 152),
      -1,
      f.turnLeft,
      times.now,
      30,
      dim: dim,
    );
    turnSignal(
      c,
      SignalStyle.ridges,
      const Offset(370 + 14, 152),
      1,
      f.turnRight,
      times.now,
      30,
      dim: dim,
    );
    modeSplash(
      c,
      times,
      f.modeLabel,
      860,
      104,
      18,
      acc,
      weight: FontWeight.w800,
      from: 36,
      to: 10,
    );
  }
}
