import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Ribbon: an arch woven from fine glowing strands over a thin speed readout,
/// reflected on a glossy floor. The ribbon fills with light from left to
/// right as the speed rises; its strands twist and flow faster the harder
/// you ride. A mode change pours the new colour along it from the left base.
const _night = {
  RideMode.eco: Pal(
    {
      'a0': Color(0xFF3CF2B6),
      'a1': Color(0xFF24C3E4),
      'glow': Color(0xFF1FD6A4),
    },
    {'tw': 1.2, 'fl': .6},
  ),
  RideMode.normal: Pal(
    {
      'a0': Color(0xFFFFF3D8),
      'a1': Color(0xFFFFBF60),
      'glow': Color(0xFFFFCC80),
    },
    {'tw': 1.7, 'fl': 1},
  ),
  RideMode.sport: Pal(
    {
      'a0': Color(0xFFFFB35C),
      'a1': Color(0xFFFF3B2F),
      'glow': Color(0xFFFF6A3A),
    },
    {'tw': 2.5, 'fl': 1.5},
  ),
  RideMode.hyper: Pal(
    {
      'a0': Color(0xFFFF5BD8),
      'a1': Color(0xFF8B5CFF),
      'glow': Color(0xFFC25CFF),
    },
    {'tw': 3.3, 'fl': 2.2},
  ),
  RideMode.reverse: Pal(
    {
      'a0': Color(0xFFFFE2A0),
      'a1': Color(0xFFFFAB2E),
      'glow': Color(0xFFFFBE55),
    },
    {'tw': 1.4, 'fl': -.8},
  ),
};
const _day = {
  RideMode.eco: Pal(
    {
      'a0': Color(0xFF0D9F74),
      'a1': Color(0xFF0B7FA8),
      'glow': Color(0xFF7FE0C3),
    },
    {'tw': 1.2, 'fl': .6},
  ),
  RideMode.normal: Pal(
    {
      'a0': Color(0xFFC9891A),
      'a1': Color(0xFF8A4F06),
      'glow': Color(0xFFF2C983),
    },
    {'tw': 1.7, 'fl': 1},
  ),
  RideMode.sport: Pal(
    {
      'a0': Color(0xFFE86A10),
      'a1': Color(0xFFC41E1E),
      'glow': Color(0xFFF7A77A),
    },
    {'tw': 2.5, 'fl': 1.5},
  ),
  RideMode.hyper: Pal(
    {
      'a0': Color(0xFFC0269E),
      'a1': Color(0xFF5B2FD0),
      'glow': Color(0xFFDC9CF3),
    },
    {'tw': 3.3, 'fl': 2.2},
  ),
  RideMode.reverse: Pal(
    {
      'a0': Color(0xFFC98A10),
      'a1': Color(0xFFB45309),
      'glow': Color(0xFFF2C870),
    },
    {'tw': 1.4, 'fl': -.8},
  ),
};

class _Spark {
  _Spark(this.u, this.k, this.v);
  double u;
  final int k;
  final double v;
}

class RibbonArt extends LayoutArt {
  RibbonArt() {
    final r = math.Random(502);
    for (var i = 0; i < 44; i++) {
      sparks.add(_Spark(r.nextDouble(), r.nextInt(30), .5 + r.nextDouble()));
    }
  }

  final sparks = <_Spark>[];
  double flow = 0, twist = 0, fill = 0;
  double? sel;

  static const _cx = 640.0, _cy = 560.0, _r = 420.0, _bw = 58.0, _ns = 30;

  /// The glow's shape, white: a wide arch blurred once, at half size. Only
  /// its colours change from frame to frame.
  static const _ua = Rect.fromLTRB(100, 50, 1180, 640);
  late final ui.Image _archImg = () {
    final rec = ui.PictureRecorder(), c = Canvas(rec);
    c
      ..scale(.5)
      ..translate(-_ua.left, -_ua.top)
      ..drawArc(
        Rect.fromCenter(
          center: const Offset(_cx, _cy),
          width: _r * 2,
          height: _r * 1.84,
        ),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 90
          ..color = const Color(0xFFFFFFFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
      );
    return rec.endRecording().toImageSync(
      _ua.width ~/ 2,
      _ua.height ~/ 2,
    );
  }();
  late final _archShader = ui.ImageShader(
    _archImg,
    TileMode.clamp,
    TileMode.clamp,
    Matrix4.identity().storage,
  );

  @override
  void dispose() {
    _archShader.dispose();
    _archImg.dispose();
  }

  /// The arch in [colors], evenly spaced from [x0] to [x1] and flat beyond.
  void _underGlow(
    Canvas c,
    double x0,
    double x1,
    List<Color> colors,
    double alpha,
  ) {
    final at = <Offset>[], tex = <Offset>[], col = <Color>[];
    void edge(double x, Color k) {
      for (final y in [_ua.top, _ua.bottom]) {
        at.add(Offset(x, y));
        tex.add(Offset(x - _ua.left, y - _ua.top) / 2);
        col.add(withA(k, k.a * alpha));
      }
    }

    edge(_ua.left, colors.first);
    for (final (i, k) in colors.indexed) {
      edge(lerpD(x0, x1, i / (colors.length - 1)), k);
    }
    edge(_ua.right, colors.last);
    final v = ui.Vertices(
      VertexMode.triangleStrip,
      at,
      textureCoordinates: tex,
      colors: col,
    );
    c.drawVertices(v, BlendMode.modulate, Paint()..shader = _archShader);
    v.dispose();
  }

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final pals = n ? _night : _day;
    final m = blendMode(pals, times);
    final pa = pals[times.prevMode] ?? pals[RideMode.normal]!,
        pb = pals[times.mode]!;
    final glow = m.col('glow'), a1 = m.col('a1');
    final bg0 = n ? const Color(0xFF020203) : const Color(0xFFF7F4EF),
        bg1 = n ? const Color(0xFF0C0B0A) : const Color(0xFFE7E1D7);
    final floor = n ? const Color(0xFF070606) : const Color(0xFFDBD4C8);
    final txt = n ? const Color(0xFFF7F3EC) : const Color(0xFF17130E);
    final mut = n ? const Color(0x99F0E8DC) : const Color(0x9E17130E);
    final dim = n ? const Color(0x24F0E8DC) : const Color(0x2417130E);
    final plate = n ? const Color(0x0FFFFFFF) : const Color(0x9EFFFFFF),
        plateL = n ? const Color(0x21FFFFFF) : const Color(0x1F17130E);
    final full = Offset.zero & layoutSize,
        nn = clampD(f.speed / 120, 0, 1),
        mt = times.modeT;
    final mk = times.changed ? clampD(mt / 1.1, 0, 1) : 1.0;
    final bk = times.booting(2.6) ? times.bootK(2.6) : 1.0;
    final tw = m.num('tw'), fl = m.num('fl');

    c.drawRect(full, Paint()..shader = linearV(0, 720, [bg0, bg1]));
    radialGlow(
      c,
      full,
      const Offset(_cx, _cy - 140),
      660,
      glow,
      n ? .17 + .1 * nn : .3,
      inner: 40 / 660,
    );
    flow += dt * (.35 + nn * 2.4) * fl;
    twist += dt * (.15 + nn * .9) * (fl < 0 ? -1 : 1);
    final g0 = bk < 1 ? easeOut(clampD(bk / .5, 0, 1)) : 1.0;
    final pulse = bk < 1 && bk > .5 ? math.sin((bk - .5) / .5 * math.pi) : 0.0;
    fill = lerpD(
      fill,
      math.max(nn, pulse),
      math.min(1, dt * (bk < 1 ? 12 : 4)),
    );

    const x0 = _cx - _r - _bw, x1 = _cx + _r + _bw;
    (ui.Gradient, List<Color>) strandShader(String key, double dimA) {
      final colors = <Color>[], stops = <double>[];
      for (var i = 0; i <= 24; i++) {
        final u = i / 24, x = lerpD(x0, x1, u);
        final ft = 1 - math.acos(clampD((x - _cx) / _r, -1, 1)) / math.pi;
        final w = clampD((mk * 1.25 - .1 - ft) / .12 + .5, 0, 1);
        final al = lerpD(dimA, 1, clampD((fill - ft) / .05 + .5, 0, 1));
        colors.add(withA(Color.lerp(pa.col(key), pb.col(key), w)!, al));
        stops.add(u);
      }
      return (
        ui.Gradient.linear(
          const Offset(x0, 0),
          const Offset(x1, 0),
          colors,
          stops,
        ),
        colors,
      );
    }

    final (sa, _) = strandShader('a0', n ? .16 : .22);
    final (sb, under) = strandShader('a1', n ? .16 : .22);

    void strands(double alpha) {
      for (var k = 0; k < _ns; k++) {
        final kn = k / (_ns - 1) - .5;
        final p = Path();
        var started = false;
        for (var j = 0; j <= 72; j++) {
          final fu = j / 72;
          if (g0 < 1 && fu > g0 * .5 && fu < 1 - g0 * .5) {
            started = false;
            continue;
          }
          final th = math.pi + fu * math.pi;
          final off =
              kn * _bw * math.cos(fu * math.pi * tw + twist) +
              math.sin(fu * 9 + flow * 6 + k * .7) * (1.2 + nn * 3.5);
          final r = _r + off,
              x = _cx + math.cos(th) * r,
              y = _cy + math.sin(th) * r * .92;
          if (!started) {
            p.moveTo(x, y);
            started = true;
          } else {
            p.lineTo(x, y);
          }
        }
        c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = k % 5 == 0 ? 2.1 : 1.2
            ..shader = k.isOdd ? sa : sb
            ..color = withA(
              const Color(0xFFFFFFFF),
              alpha * (.35 + .65 * (1 - kn.abs() * 1.6)),
            )
            ..blendMode = n ? BlendMode.plus : BlendMode.srcOver,
        );
      }
    }

    // Soft glow under the arch.
    _underGlow(c, x0, x1, under, g0 * (n ? .16 : .12));
    strands(n ? .9 : .85);
    if (tw > 2.05) {
      final sk = clampD((tw - 2.05) / 1.2, 0, 1);
      for (final p in sparks) {
        p.u += dt * p.v * (.08 + nn * .5) * (fl < 0 ? -1 : 1);
        if (p.u > 1) p.u -= 1;
        if (p.u < 0) p.u += 1;
        if (p.u > fill) continue;
        final kn = p.k / (_ns - 1) - .5, th = math.pi + p.u * math.pi;
        final r = _r + kn * _bw * math.cos(p.u * math.pi * tw + twist);
        fillCircle(
          c,
          Offset(_cx + math.cos(th) * r, _cy + math.sin(th) * r * .92),
          1.8,
          n ? withA(const Color(0xFFFFFFFF), .8 * sk) : withA(a1, .8 * sk),
        );
      }
    }
    if (fill > .01 && g0 >= 1) {
      final th = math.pi + fill * math.pi,
          tip = Offset(_cx + math.cos(th) * _r, _cy + math.sin(th) * _r * .92);
      c.drawCircle(
        tip,
        70,
        Paint()
          ..shader = ui.Gradient.radial(
            tip,
            70,
            [
              n ? const Color(0xBFFFFFFF) : withA(a1, .5),
              withA(glow, n ? .35 : .25),
              withA(glow, 0),
            ],
            [0, .3, 1],
          ),
      );
    }
    // The reflection on the floor.
    c.save();
    c.clipRect(const Rect.fromLTWH(0, _cy + 4, 1280, 720 - _cy));
    c.translate(0, _cy + 4);
    c.scale(1, -.34);
    c.translate(0, -_cy);
    strands(n ? .22 : .16);
    c.restore();
    c.drawRect(
      const Rect.fromLTWH(0, _cy, 1280, 720 - _cy + 48),
      Paint()
        ..shader = linearV(
          _cy,
          720,
          [withA(floor, 0), withA(floor, .75), withA(floor, .95)],
          [0, .7, 1],
        ),
    );
    c.drawRect(
      const Rect.fromLTWH(140, _cy + 4, 1000, 1),
      Paint()..color = n ? const Color(0x0FFFFFFF) : const Color(0x1417130E),
    );

    final ta = clampD(bk * 2.2 - .7, 0, 1);
    if (ta > 0) {
      fadeLayer(c, ta);
      drawText(
        c,
        speedOrState(f),
        _cx,
        440,
        size: 180,
        weight: FontWeight.w200,
        color: txt,
        align: TextAlign.center,
        spacing: -6,
      );
      drawText(
        c,
        unitFor(f, 'km/h'),
        _cx,
        480,
        size: 24,
        weight: FontWeight.w300,
        color: mut,
        align: TextAlign.center,
        spacing: 2,
      );
      const labels = ['P', 'R', 'E', 'N', 'S', 'H'];
      final idx = f.parked
          ? 0
          : const {
              RideMode.reverse: 1,
              RideMode.eco: 2,
              RideMode.normal: 3,
              RideMode.sport: 4,
              RideMode.hyper: 5,
            }[f.mode]!;
      double sx(int i) => _cx + (i - 2.5) * 50;
      sel = sel == null ? sx(idx) : lerpD(sel!, sx(idx), math.min(1, dt * 7));
      for (var i = 0; i < labels.length; i++) {
        drawText(
          c,
          labels[i],
          sx(i),
          530,
          size: 24,
          weight: i == idx ? FontWeight.w400 : FontWeight.w300,
          color: i == idx ? txt : mut,
          align: TextAlign.center,
          middle: true,
        );
      }
      final pill = RRect.fromRectAndRadius(
        Rect.fromLTWH(sel! - 13, 548, 26, 4),
        const Radius.circular(2),
      );
      c.drawRRect(
        pill,
        Paint()
          ..color = glow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      c.drawRRect(pill, Paint()..color = a1);
      final range = f.rangeKnown ? '${f.range} km' : '--';
      drawText(c, 'RANGE', 70, 628, size: 14, color: mut, spacing: 4);
      drawText(
        c,
        range,
        70,
        672,
        size: 40,
        weight: FontWeight.w200,
        color: txt,
      );
      drawText(
        c,
        'TRIP',
        1210,
        628,
        size: 14,
        color: mut,
        align: TextAlign.right,
        spacing: 4,
      );
      drawText(
        c,
        '${f.tripKm.toStringAsFixed(1)} km',
        1210,
        672,
        size: 40,
        weight: FontWeight.w200,
        color: txt,
        align: TextAlign.right,
      );
      final batt = f.batteryKnown ? 'Battery ${f.battery}%' : 'Battery --';
      final bw = textWidth(batt, size: 19) + 40;
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(_cx - bw / 2, 228, bw, 42),
          const Radius.circular(21),
        ),
        Paint()..color = plate,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(_cx - bw / 2, 228, bw, 42),
          const Radius.circular(21),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = plateL,
      );
      drawText(
        c,
        batt,
        _cx,
        250,
        size: 19,
        color: txt,
        align: TextAlign.center,
        middle: true,
        spacing: .5,
      );
      c.restore();
    }
    turnSignal(
      c,
      SignalStyle.strands,
      const Offset(_cx - 240 - 18, 440),
      -1,
      f.turnLeft,
      times.now,
      42,
      dim: dim,
    );
    turnSignal(
      c,
      SignalStyle.strands,
      const Offset(_cx + 240 + 18, 440),
      1,
      f.turnRight,
      times.now,
      42,
      dim: dim,
    );
    modeSplash(
      c,
      times,
      f.modeLabel,
      _cx,
      294,
      22,
      a1,
      weight: FontWeight.w300,
      from: 36,
      to: 12,
    );
  }
}
