import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'theme_base.dart';
import 'turn_signals.dart';

/// Horn OK: Indian truck art. A hand-painted marigold holds the speed and
/// opens with it; petals ripple and spin, a little truck and an auto roll
/// along the painted road, and a tassel and a lemon swing when you brake.
/// Every mode carries its own slogan.
const _keys = 'b1 b2 sun ray re ye gr pk wh dk ct num card ci';

final _day = {
  RideMode.eco: hexPal(
    _keys,
    'd6ec7c 86c83c ffd34a e8432c e8432c ffd22e 1f8a3c f0609c fffdf0 123c1c 0f4a24 fff6c8 fffbe0 14401e',
  ),
  RideMode.normal: hexPal(
    _keys,
    'ffd44a ff9a1e ffbe34 ffe04a e02a26 ffe04a 1c9048 f2508c fffaf0 5a1410 a81420 fff0b8 fffae4 6a1612',
  ),
  RideMode.sport: hexPal(
    _keys,
    'ff6a3c d81e24 ffc21e ffe45a f04830 ffe45a 128a4c ff7cae fffaf0 4a0610 5c0614 ffec9c fff6e0 5c0a12',
  ),
  RideMode.hyper: hexPal(
    _keys,
    'f05cc0 a020b0 ffd21e fff05a cc3cb8 fff05a 18b878 ff4a5c fffaff 34084a 2e0a4a fff2a0 fff4fc 4a0c5c',
  ),
  RideMode.reverse: hexPal(
    _keys,
    'f4ead2 d2c4a4 e8b83c c0382c c0382c e8b83c 5a7a4c cc7c74 fffdf4 2e2820 3a3228 fff6dc fffcf0 3a3026',
  ),
};
final _night = {
  RideMode.eco: hexPal(
    _keys,
    '164a24 0a2a14 f0c030 c83a28 c83a28 f0c030 38b04c d85490 f8f4dc 041408 06240f fff4c0 0c3418 f4f0cc',
  ),
  RideMode.normal: hexPal(
    _keys,
    'a83c10 641a08 ffc832 ffc832 d82a22 ffc832 2aa050 e85088 fff4e0 240604 5c0a10 fff0b0 541408 ffeec4',
  ),
  RideMode.sport: hexPal(
    _keys,
    '6c0a12 380408 f0a81c ffd83c f0a81c ffd83c 18984c e85c90 fff0dc 180204 2c0208 ffeca0 3c060c ffe8c0',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '4c1068 24063c f0c01c ffe44a f0c01c ffe44a 1cc484 ff4c74 fff0ff 0e021a 16042c fff2a0 2c0a44 ffe6f8',
  ),
  RideMode.reverse: hexPal(
    _keys,
    '4c4436 2a251c d0a030 a83428 a83428 d0a030 5a7a4c b06860 f8f0dc 100e0a 1a1610 fff2d0 2c271e f4e8cc',
  ),
};

const _x = 640.0, _y = 346.0;

/// One brush-painted petal, bands dark to light with white dabs.
void _petal(
  Canvas c,
  double r0,
  double r1,
  double w,
  Color col,
  Color dk,
  Color wh,
) {
  final l = r1 - r0;
  void band(double k, double ww, Color fill) {
    final b = r0 + l * (1 - k) * .5,
        e = r0 + l * (1 - (1 - k) * .42),
        hw = w * ww;
    c.drawPath(
      Path()
        ..moveTo(0, -b)
        ..cubicTo(hw * 1.15, -lerpD(b, e, .3), hw, -lerpD(b, e, .8), 0, -e)
        ..cubicTo(-hw, -lerpD(b, e, .8), -hw * 1.15, -lerpD(b, e, .3), 0, -b)
        ..close(),
      fillOf(fill),
    );
  }

  band(1, 1, dk);
  band(.94, .88, shade(col, .72));
  band(.82, .7, col);
  band(.62, .48, shade(col, 1.38));
  band(.4, .25, shade(col, 1.75));
  for (final d in [-1.0, 1.0]) {
    for (var k = 0; k < 3; k++) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(d * w * (.5 - .09 * k), -(r0 + l * (.5 + k * .13))),
          width: w * .1 + 2,
          height: l * .09 + 2,
        ),
        fillOf(wh),
      );
    }
  }
}

/// The look the host's own keys take over this layout.
({Color card, Color ink, Color lit, Color litInk}) truckInk(
  RideMode mode,
  bool night,
) {
  final p = (night ? _night : _day)[mode]!;
  final lit = p.col('re');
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

class TruckArt extends LayoutArt {
  final _go = Motion();
  final _text = TextKeep(truckFont);
  final _bg = <(RideMode, bool), ui.Image>{};
  final _wheel = <(RideMode, bool), ui.Image>{};
  final _petals = <(double, int, int), ui.Image>{};
  final _conf = <(double, double, double, double, int)>[];
  double _swA = 0, _swV = 0, _swT = 0;
  String _slog = '';
  double _slogAt = -9;

  TruckArt() {
    final r = math.Random(91);
    for (var i = 0; i < 70; i++) {
      _conf.add((
        r.nextDouble() * 6.283,
        r.nextDouble(),
        .6 + r.nextDouble() * .9,
        r.nextDouble() * 6.283,
        (r.nextDouble() * 3).floor(),
      ));
    }
  }

  @override
  void dispose() {
    _text.dispose();
    for (final i in [..._bg.values, ..._wheel.values, ..._petals.values]) {
      i.dispose();
    }
  }

  Pal _palOf(RideMode m, bool night) => (night ? _night : _day)[m]!;

  String _slogan(RideFrame f, bool night) {
    if (f.reverse) return 'Keep Distance';
    return switch (f.mode) {
      RideMode.eco => 'Slow And Steady',
      RideMode.normal => night ? 'Use Dipper At Night' : 'Horn OK Please',
      RideMode.sport => 'Catch Me If You Can',
      RideMode.hyper => 'Full Power!',
      RideMode.reverse => 'Keep Distance',
    };
  }

  /// Sky, floral corner scrolls, tail board, baked once.
  ui.Image _bgImg(RideMode mode, bool night) => _bg[(mode, night)] ??= () {
    final p = _palOf(mode, night), rec = ui.PictureRecorder();
    final c = Canvas(rec), r = math.Random(33);
    c.drawRect(
      const Rect.fromLTWH(0, 0, 1280, 768),
      Paint()
        ..shader = linearV(
          0,
          768,
          [p.col('b1'), p.col('b1'), p.col('b2')],
          [0, .14, 1],
        ),
    );
    // Grain.
    for (var i = 0; i < 2600; i++) {
      c.drawRect(
        Rect.fromLTWH(
          r.nextDouble() * 1280,
          650 + r.nextDouble() * 110,
          8 + r.nextDouble() * 26,
          1.5,
        ),
        fillOf(
          withA(
            r.nextDouble() > .5
                ? const Color(0xFFFFFFFF)
                : const Color(0xFF000000),
            .06 * r.nextDouble(),
          ),
        ),
      );
    }
    // Tail board.
    const yb = 640.0;
    c.drawRect(const Rect.fromLTWH(0, yb, 1280, 128), fillOf(p.col('dk')));
    c.drawRect(const Rect.fromLTWH(0, yb + 5, 1280, 128), fillOf(p.col('re')));
    for (final (yy, u) in [(yb + 5, 1.0), (767.0, -1.0)]) {
      for (var i = 0; i < 40; i++) {
        c.drawPath(
          polyPath([
            Offset(i * 32, yy),
            Offset(i * 32 + 32, yy),
            Offset(i * 32 + 16, yy + u * 17),
          ]),
          fillOf([p.col('ye'), p.col('gr'), p.col('wh'), p.col('pk')][i % 4]),
        );
      }
    }
    c.drawRRect(rrect(150, yb + 25, 980, 82, 22), fillOf(p.col('ye')));
    c.drawRRect(rrect(155, yb + 30, 970, 72, 18), fillOf(p.col('dk')));
    for (final x in [78.0, 1202.0]) {
      _rose(c, Offset(x, yb + 66), .95, p.col('ye'), p);
    }
    // Corner scrolls of leaves and roses.
    for (final d in [1.0, -1.0]) {
      c.save();
      if (d < 0) {
        c.translate(1280, 0);
        c.scale(-1, 1);
      }
      Offset s(double k) => Offset(26 + math.sin(k * 2.4) * 66, 120 + k * 180);
      for (final (lw, col) in [(8.0, p.col('dk')), (4.0, p.col('gr'))]) {
        final path = Path()..moveTo(s(0).dx, s(0).dy);
        for (var k = 0.0; k <= 1.001; k += .05) {
          path.lineTo(s(k).dx, s(k).dy);
        }
        c.drawPath(path, lineOf(col, lw));
      }
      for (var k = 0; k < 7; k++) {
        _leaf(
          c,
          s(k / 7),
          (k.isOdd ? 1.2 : -1) + 1.1,
          .8,
          p.col('gr'),
          p.col('dk'),
        );
      }
      _rose(c, s(.42), .92, p.col('re'), p);
      _rose(c, s(.02), .56, p.col('pk'), p);
      c.restore();
    }
    return rec.endRecording().toImageSync(1280, 768);
  }();

  /// One petal of the open bloom, baked once for each colour: seventy-two of
  /// them, eleven shapes each, were drawn from scratch on every frame.
  ui.Image _petalImg(double r1, double w, Color col, Color dk, Color wh) =>
      _petals[(r1, col.toARGB32(), dk.toARGB32())] ??= () {
        final rec = ui.PictureRecorder(), c = Canvas(rec);
        final width = (w * 2.4 + 8).ceil();
        c.translate(width / 2, r1 + 4);
        _petal(c, 0, r1, w, col, dk, wh);
        return rec.endRecording().toImageSync(width, (r1 + 8).ceil());
      }();

  /// A flower wheel (rings of petals), baked once.
  ui.Image _wheelImg(RideMode mode, bool night) =>
      _wheel[(mode, night)] ??= () {
        final p = _palOf(mode, night), rec = ui.PictureRecorder();
        final c = Canvas(rec);
        c.translate(176, 176);
        void ring(
          int n,
          double off,
          double r0,
          double r1,
          double w,
          List<Color> cols,
        ) {
          for (var i = 0; i < n; i++) {
            c.save();
            c.rotate((i + off) / n * 2 * math.pi);
            _petal(
              c,
              r0,
              r1,
              w,
              cols[i % cols.length],
              p.col('dk'),
              p.col('wh'),
            );
            c.restore();
          }
        }

        ring(14, .5, 40, 172, 30, [p.col('pk'), p.col('gr')]);
        ring(14, 0, 30, 146, 27, [p.col('ye'), p.col('re')]);
        ring(12, 0, 10, 96, 19, [p.col('wh'), p.col('gr')]);
        return rec.endRecording().toImageSync(352, 352);
      }();

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool night, double dt) {
    final p = blendMode(night ? _night : _day, times);
    _go.step(f, times.now, dt);
    final sf = _go.share, t = times.now, dir = f.reverse ? -1.0 : 1.0;

    c.drawImageRect(
      _bgImg(times.mode, night),
      const Rect.fromLTWH(0, 0, 1280, 768),
      const Rect.fromLTWH(0, 0, 1280, 768),
      Paint(),
    );

    c.save();
    c.clipRect(const Rect.fromLTWH(0, 72, 1280, 570));
    // Sun rays turning behind.
    final ra = _go.flow * .16 + t * .015;
    for (var i = 0; i < 16; i++) {
      final a = ra + i / 16 * 2 * math.pi, b = a + math.pi / 16;
      c.drawPath(
        polyPath([
          const Offset(_x, _y),
          Offset(_x + math.cos(a) * 1000, _y + math.sin(a) * 1000),
          Offset(_x + math.cos(b) * 1000, _y + math.sin(b) * 1000),
        ]),
        fillOf(withA(p.col('ray'), .9)),
      );
    }
    // Road and vehicles.
    c.drawRect(const Rect.fromLTWH(0, 612, 1280, 32), fillOf(p.col('dk')));
    for (var i = 0; i < 15; i++) {
      c.drawRect(
        Rect.fromLTWH(
          wrapD(i * 96 - _go.flow * 760 * dir, 1440) - 90,
          627,
          48,
          4,
        ),
        fillOf(p.col('ye')),
      );
    }
    _vehicle(c, p, t, sf, dir, true);
    _vehicle(c, p, t, sf, dir, false);
    c.restore();

    // Garlands and confetti.
    final swDt = clampD(t - _swT, 0, .05);
    _swT = t;
    _swV += (-_swA * 42 - _swV * 2.6 - _go.accel * 1.9) * swDt;
    _swA = clampD(_swA + _swV * swDt, -.75, .75);
    final sway = _swA + math.sin(t * (3 + sf * 9)) * (.02 + .05 * sf);
    _garlands(c, p, sway, night);
    _confetti(c, p, t, sf);

    // The flower: wheels spinning either side, then the open centre bloom.
    c.save();
    c.clipRect(const Rect.fromLTWH(0, 72, 1280, 568));
    for (final d in [-1.0, 1.0]) {
      c.save();
      c.translate(_x + d * 500, 444);
      c.rotate(d * _go.flow * .95 * dir);
      c.drawImageRect(
        _wheelImg(times.mode, night),
        const Rect.fromLTWH(0, 0, 352, 352),
        const Rect.fromLTWH(-176, -176, 352, 352),
        Paint(),
      );
      c.restore();
    }
    c.restore();

    _bloom(c, f, p, times, sf, t, night);
    _hang(c, p, sway, t, sf);
    _number(c, f, p, times);
    _cards(c, f, p);
    _sloganPlate(c, f, p, t, night);

    turnSignal(
      c,
      SignalStyle.petals,
      const Offset(322, _y),
      -1,
      f.turnLeft,
      t,
      58,
    );
    turnSignal(
      c,
      SignalStyle.petals,
      const Offset(958, _y),
      1,
      f.turnRight,
      t,
      58,
    );
  }

  /// The flower wheel for the lock screen's doors, [r] across its radius.
  void wheel(Canvas c, bool night, Offset at, double r, double turn) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn);
    c.drawImageRect(
      _wheelImg(RideMode.normal, night),
      const Rect.fromLTWH(0, 0, 352, 352),
      Rect.fromCircle(center: Offset.zero, radius: r),
      Paint()..filterQuality = FilterQuality.medium,
    );
    c.restore();
  }

  /// One painted rose.
  void rose(Canvas c, bool night, Offset at, double s, String colour) {
    final p = _palOf(RideMode.normal, night);
    _rose(c, at, s, p.col(colour), p);
  }

  /// One painted leaf.
  void leaf(Canvas c, bool night, Offset at, double a, double s) {
    final p = _palOf(RideMode.normal, night);
    _leaf(c, at, a, s, p.col('gr'), p.col('dk'));
  }

  void _vehicle(Canvas c, Pal p, double t, double sf, double dir, bool lorry) {
    final cx = lorry ? 296.0 : 846.0,
        sp = lorry ? 512.0 : 528.0,
        w = lorry ? 95.0 : 65.0;
    final j =
        (math.sin(t * (4 + sf * 15) + cx)).abs() *
        (1 + 2.4 * sf) *
        (_go.v > .5 ? 1 : 0);
    final dr = math.sin(t * .5 + cx) * 14 * clampD(sf * 3, 0, 1);
    final o = Offset(cx + dr, sp - j);
    c.save();
    c.translate(o.dx, o.dy);
    // A simple painted body.
    c.drawRRect(
      rrect(0, lorry ? 34 : 24, lorry ? 110 : 80, lorry ? 62 : 50, 6),
      fillOf(p.col('re')),
    );
    c.drawRRect(
      rrect(0, lorry ? 34 : 24, lorry ? 110 : 80, 18, 6),
      fillOf(p.col('ye')),
    );
    for (var i = 0; i < (lorry ? 3 : 2); i++) {
      c.drawRRect(
        rrect(14 + i * 34, lorry ? 42 : 32, 26, 26, 4),
        fillOf(p.col('wh')),
      );
    }
    c.restore();
    // Wheels.
    for (final wx in lorry ? [34.0, 100.0] : [26.0, 72.0]) {
      final o2 = Offset(cx + dr + wx, 622);
      c.drawCircle(o2, w * .17, fillOf(p.col('dk')));
      c.drawCircle(o2, w * .1, fillOf(p.col('wh')));
    }
  }

  void _garlands(Canvas c, Pal p, double sway, bool night) {
    final mar = [
      const Color(0xFFFF8E14),
      const Color(0xFFFFCE2C),
    ].map((cc) => shade(cc, lerpD(1, .86, night ? 1 : 0))).toList();
    for (var s = 0; s < 5; s++) {
      final x0 = 250 + s * 160.0, x1 = x0 + 160;
      for (var k = 0; k <= 13; k++) {
        final u = k / 13,
            bx = lerpD(x0, x1, u) + math.sin(u * math.pi) * sway * 34,
            by = 78 + math.sin(u * math.pi) * 32.0;
        final col = mar[(k + s) % 2];
        c.drawCircle(Offset(bx, by + 2), 8.4, fillOf(shade(col, .78)));
        c.drawCircle(Offset(bx, by), 8.4 * .42, fillOf(shade(col, 1.35)));
      }
    }
  }

  void _confetti(Canvas c, Pal p, double t, double sf) {
    final mar = [const Color(0xFFFF8E14), const Color(0xFFFFCE2C), p.col('pk')];
    for (final q in _conf) {
      final u = wrapD(q.$2 + _go.flow * .38 * q.$3 + t * .01, 1),
          r = lerpD(240, 820, u * u);
      final px = _x + math.cos(q.$1) * r, py = _y + math.sin(q.$1) * r * .8;
      if (py > 636 || py < 74) continue;
      c.save();
      c.translate(px, py);
      c.rotate(q.$4 + t * 2.4 * q.$3);
      final z = (3 + u * 11) * q.$3;
      c.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: z * 2,
          height: (z * .5 * math.sin(t * 3 + q.$4).abs() + 1) * 2,
        ),
        fillOf(withA(mar[q.$5], clampD(u * 6, 0, 1) * clampD(sf * 3, 0, 1))),
      );
      c.restore();
    }
  }

  void _bloom(
    Canvas c,
    RideFrame f,
    Pal p,
    LayoutTimes times,
    double sf,
    double t,
    bool night,
  ) {
    final open = lerpD(.8, .985, smoothD(sf * 1.1)) + .012 * math.sin(t * 2.2);
    // Petal rings that breathe, a ripple running round.
    void ringP(
      int n,
      double off,
      double r1,
      double a0,
      double z,
      double amp,
      double sp,
      Color col,
      double w,
    ) {
      // While one mode's colours blend into the next, drawn as shapes.
      final baked = times.modeK < 1
          ? null
          : _petalImg(r1, w, col, p.col('dk'), p.col('wh'));
      for (var k = 0; k < n; k++) {
        final u = k / n, zz = z * (1 + amp * math.sin(u * 6.283 * 3 - t * sp));
        c.save();
        c.translate(_x, _y);
        c.rotate(a0 + (k + off) / n * 2 * math.pi);
        c.scale(zz);
        if (baked == null) {
          _petal(c, 0, r1, w, col, p.col('dk'), p.col('wh'));
        } else {
          c.drawImageRect(
            baked,
            Offset.zero & Size(baked.width * 1.0, baked.height * 1.0),
            Rect.fromLTWH(
              -baked.width / 2,
              -r1 - 4,
              baked.width * 1.0,
              baked.height * 1.0,
            ),
            Paint()..filterQuality = FilterQuality.low,
          );
        }
        c.restore();
      }
    }

    final spin = _go.flow * .42 * (f.reverse ? -1 : 1), am = .022 + .05 * sf;
    ringP(16, .5, 286.0, spin, open * .93, am, 2 + sf * 8, p.col('gr'), 40.0);
    ringP(16, 0, 270.0, spin, open * .93, am, 2 + sf * 8, p.col('re'), 40.0);
    ringP(
      20,
      0,
      216,
      -spin,
      lerpD(.9, 1.02, sf),
      am * .8,
      -3 - sf * 8,
      p.col('ye'),
      25,
    );
    ringP(
      20,
      .5,
      197,
      -spin,
      lerpD(.9, 1.02, sf),
      am * .8,
      -3 - sf * 8,
      p.col('pk'),
      23,
    );
    // Centre board with running lamps.
    c.drawCircle(const Offset(_x, _y), 167, fillOf(p.col('dk')));
    c.drawCircle(const Offset(_x, _y), 163, fillOf(p.col('ye')));
    c.drawCircle(const Offset(_x, _y), 152, fillOf(p.col('dk')));
    c.drawCircle(
      const Offset(_x, _y),
      149,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(_x, _y - 40), 150, [
          shade(p.col('ct'), 1.1),
          shade(p.col('ct'), .78),
        ]),
    );
    for (var i = 0; i < 36; i++) {
      final a = i / 36 * 2 * math.pi - math.pi / 2,
          on = _go.v > .5 && i / 36 <= _go.v / 112;
      final mx = _x + math.cos(a) * 157.5, my = _y + math.sin(a) * 157.5;
      if (on) glow(c, Offset(mx, my), 15, p.col('ye'), .8);
      c.drawCircle(Offset(mx, my), 5.2, fillOf(p.col('dk')));
      c.drawCircle(
        Offset(mx, my),
        4,
        fillOf(on ? const Color(0xFFFFFDF0) : p.col('re')),
      );
    }
  }

  void _hang(Canvas c, Pal p, double sway, double t, double sf) {
    // Tassel on the left.
    c.save();
    c.translate(262, 74);
    c.rotate(sway);
    c.drawLine(Offset.zero, const Offset(0, 60), lineOf(p.col('dk'), 3));
    for (var k = 0; k < 3; k++) {
      c.drawCircle(
        Offset(0, 34 + k * 17),
        8,
        fillOf([p.col('ye'), p.col('pk'), p.col('gr')][k]),
      );
    }
    c.translate(0, 84);
    c.rotate(sway * .7);
    for (var k = -6; k <= 6; k++) {
      c.drawPath(
        Path()
          ..moveTo(k * 1.4, 0)
          ..quadraticBezierTo(
            k * 3 + sway * 20,
            36,
            k * 4.2 + sway * 44 + math.sin(t * 6 + k) * 2 * sf,
            74,
          ),
        lineOf(k.isOdd ? p.col('re') : shade(p.col('re'), 1.35), 5),
      );
    }
    c.drawRRect(rrect(-13, -8, 26, 15, 6), fillOf(p.col('ye')));
    c.restore();
    // Lemon and chillies on the right.
    c.save();
    c.translate(1018, 74);
    c.rotate(sway);
    c.drawLine(Offset.zero, const Offset(0, 60), lineOf(p.col('dk'), 3));
    for (var k = 0; k < 4; k++) {
      final y = 62 + k * 11.0, d = k.isOdd ? 1 : -1;
      for (final e in [d, -d]) {
        c.save();
        c.translate(0, y);
        c.rotate(e * 1.12 + sway * .3);
        c.drawPath(
          Path()
            ..moveTo(-5, 0)
            ..quadraticBezierTo(-7, 24, 5, 44)
            ..quadraticBezierTo(9, 20, 5, 0)
            ..close(),
          fillOf(const Color(0xFF0F5A24)),
        );
        c.restore();
      }
    }
    c.drawCircle(const Offset(0, 124), 18, fillOf(const Color(0xFFB88A00)));
    c.drawCircle(const Offset(-1, 122), 16, fillOf(const Color(0xFFFFDC1E)));
    c.restore();
  }

  void _number(Canvas c, RideFrame f, Pal p, LayoutTimes times) {
    final s = speedOrState(f), num = p.col('num');
    final z =
        1 +
        .07 *
            (1 - easeOut(clampD(_tenHold(f, times.now) / .35, 0, 1))) *
            clampD(f.speed / 10, 0, 1);
    c.save();
    c.translate(_x, _y + 2);
    c.scale(z);
    // Painted shadow then face.
    _text.cap(c, s, 7, 7, size: s.length > 2 ? 126 : 152, color: p.col('dk'));
    _text.cap(c, s, 0, 0, size: s.length > 2 ? 126 : 152, color: num);
    c.restore();
    _text.cap(c, modeWord(f.mode), _x, _y - 92, size: 29, color: p.col('ye'));
    final u = f.reverse
        ? '${f.speed.round()} km/h'
        : int.tryParse(s) == null
        ? unitWord(f)
        : 'km/h';
    _text.cap(c, u, _x, _y + 93, size: 26, color: num);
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

  void _cards(Canvas c, RideFrame f, Pal p) {
    final card = p.col('card'),
        ci = p.col('ci'),
        dk = p.col('dk'),
        ye = p.col('ye');
    var left = 0, right = 0;
    for (final r in readingsOf(f)) {
      final cx = r.left ? 140.0 : 1140.0,
          cy = const [386.0, 508.0][r.left ? left++ : right++],
          h = 100.0;
      c.save();
      c.translate(cx, cy);
      c.drawRRect(rrect(-90, -52, 180, h, 20), fillOf(dk));
      c.drawRRect(rrect(-86, -48, 172, h - 8, 17), fillOf(ye));
      c.drawRRect(rrect(-80, -42, 160, h - 20, 13), fillOf(card));
      _text.cap(
        c,
        r.value,
        0,
        r.share == null ? -14 : -19,
        size: 27,
        color: ci,
      );
      _text.cap(c, r.label, 0, r.share == null ? 16 : 9, size: 18, color: ci);
      if (r.share case final q?) {
        c.drawRRect(rrect(-56, 23, 112, 8, 4), fillOf(withA(ci, .24)));
        c.drawRRect(
          rrect(-56, 23, math.max(8, 112 * q), 8, 4),
          fillOf(r.low ? const Color(0xFFFF2A1A) : p.col('gr')),
        );
      }
      c.restore();
    }
  }

  void _sloganPlate(Canvas c, RideFrame f, Pal p, double t, bool night) {
    final s = _slogan(f, night);
    if (s != _slog) {
      _slog = s;
      _slogAt = t;
    }
    final e = clampD((t - _slogAt) / .55, 0, 1);
    c.save();
    c.clipRect(const Rect.fromLTWH(155, 660, 970, 92));
    _text.cap(
      c,
      s,
      _x +
          lerpD(640, 0, easeOut(e)) +
          (f.mode == RideMode.hyper ? math.sin(t * 38) * 1.6 : 0),
      706,
      size: 42,
      color: p.col('ye'),
    );
    c.restore();
  }

  void _leaf(Canvas c, Offset o, double a, double s, Color col, Color dk) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(a);
    c.scale(s);
    for (final (k, col2) in [
      (1.0, dk),
      (.8, shade(col, .8)),
      (.52, shade(col, 1.35)),
    ]) {
      c.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(12 * k, -14, 11 * k, -34 * k, 0, -46 * lerpD(1, k, .5))
          ..cubicTo(-11 * k, -34 * k, -12 * k, -14, 0, 0),
        fillOf(col2),
      );
    }
    c.restore();
  }

  void _rose(Canvas c, Offset o, double s, Color col, Pal p) {
    c.save();
    c.translate(o.dx, o.dy);
    c.scale(s);
    for (final (n, r, w, k) in [
      (8, 40.0, 17.0, .8),
      (8, 29.0, 13.0, 1.05),
      (6, 18.0, 10.0, 1.4),
    ]) {
      for (var i = 0; i < n; i++) {
        c.save();
        c.rotate(i * 2 * math.pi / n + r * .13);
        _petal(c, 2, r, w, shade(col, k), p.col('dk'), p.col('wh'));
        c.restore();
      }
    }
    c.drawCircle(Offset.zero, 7, fillOf(p.col('dk')));
    c.drawCircle(Offset.zero, 5, fillOf(p.col('ye')));
    c.restore();
  }
}

/// The Normal colours, for the lock screen.
Pal truckPal(bool night) => (night ? _night : _day)[RideMode.normal]!;
