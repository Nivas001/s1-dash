import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Turbo: a 16-bit racing game. The road is drawn line by line on a 320 x
/// 192 screen, four times smaller than the dashboard, and the car steers
/// into its bends. Every mode is a new stage with new paint on the car.
const _keys =
    'sky1 sky2 sun far near ga gb road roadb rum rumb line num shadow box boxi';

final _day = {
  RideMode.eco: hexPal(
    _keys,
    '86d4b4 f6f6d2 fff6c4 a4d49a 5cb070 6cc24e 5cb244 8f9488 868b80 ffffff f0643a fffbe0 ffffff 14533c 123c28 e2ffc4',
  ),
  RideMode.normal: hexPal(
    _keys,
    'ff9466 ffe6ae fff8dc f0a468 d0704a f5d490 eec67e 94806c 8d7965 ffffff f0552c fff0b0 ffffff 6a2414 44180e ffe6b4',
  ),
  RideMode.sport: hexPal(
    _keys,
    'f0603c ffb45a fff0b4 a83428 6c1a1e d4582e c84e28 5c4448 543e42 fff0dc e8281c ffe9b0 ffffff 4a0a14 360810 ffdcb0',
  ),
  RideMode.hyper: hexPal(
    _keys,
    'd88cff ff8ac4 ffe45a 7a28b8 48188c 2c1480 261070 40308c 3a2a82 40f0ff ff3c98 ffffff ffffff 2a0860 1c0a50 7af6ff',
  ),
  RideMode.reverse: hexPal(
    _keys,
    'f0b84a fff0c8 ffffff d8a060 b07c48 a8a090 9e9686 787478 706c70 ffffff 404048 ffd23c ffffff 6a3c08 3c2810 ffe8b0',
  ),
};
final _night = {
  RideMode.eco: hexPal(
    _keys,
    '06221e 1c5a48 e4f6dc 144034 0c2c22 1a4a2a 154024 333c38 2d3531 b8ccc0 9a3a2c d8ecd8 ffffff 02120c 071c12 b6f0b0',
  ),
  RideMode.normal: hexPal(
    _keys,
    '2a1236 a8483e ffe0a8 6a2c44 401a30 5c3c34 523430 3c2f32 372a2d ecd0b0 a83c22 f0d8a0 ffffff 14060e 200c12 ffd898',
  ),
  RideMode.sport: hexPal(
    _keys,
    '18041c 7a1a30 ffd0a0 4a1028 2c0818 5a2222 501e1e 32242a 2d2025 d8b8b0 981c1c e8c898 ffffff 10020a 20060c ffd2a0',
  ),
  RideMode.hyper: hexPal(
    _keys,
    '060218 4a1080 ff5ab0 2a0c58 180638 0e0634 0b042a 1a1244 17103e 28e0f8 f82c88 e8f8ff ffffff 000000 0a0428 5cf0ff',
  ),
  RideMode.reverse: hexPal(
    _keys,
    '1a1420 4a3a48 f0e0c0 382c38 281f2a 3c3a3c 363436 2a2a30 26262b a8a8a8 28282e d8a830 ffffff 08040a 1a1218 f0d49c',
  ),
};

({Color card, Color ink, Color lit, Color litInk}) turboInk(
  RideMode mode,
  bool night,
) {
  final p = (night ? _night : _day)[mode]!;
  return (
    card: p.col('box'),
    ink: p.col('boxi'),
    lit: const Color(0xFFFFD83A),
    litInk: const Color(0xFF1C1C24),
  );
}

/// What stands beside each stage's road: picture and size. The two without a
/// file, `tower` and `sign`, are drawn in code.
const _roadside = {
  RideMode.eco: [
    ('tree_small_02', 1.7),
    ('island_tree_01', 1.6),
    ('othonna_cerarioides', 1.2),
    ('fir_tree_01', 1.8),
  ],
  RideMode.normal: [
    ('quiver_tree_02', 1.8),
    ('quiver_tree_02', 1.5),
    ('jacaranda_tree', 1.4),
    ('namaqualand_boulder_02', 1.1),
  ],
  RideMode.sport: [
    ('quiver_tree_01', 1.7),
    ('boulder_01', 1.4),
    ('namaqualand_boulder_02', 1.5),
    ('boulder_01', 1.0),
  ],
  RideMode.hyper: [
    ('sign', 1.5),
    ('tower', 1.6),
    ('street_lamp_01', 1.6),
    ('tower', 1.3),
  ],
  RideMode.reverse: [
    ('concrete_road_barrier', 1.3),
    ('street_lamp_01', 1.6),
    ('concrete_road_barrier', 1.1),
    ('fir_tree_01', 1.5),
  ],
};

/// The outline of a stepped, pixel-cornered box.
Path pixelBox(double x, double y, double w, double h, [double s = 4]) =>
    polyPath([
      Offset(x + s, y),
      Offset(x + w - s, y),
      Offset(x + w - s, y + s),
      Offset(x + w, y + s),
      Offset(x + w, y + h - s),
      Offset(x + w - s, y + h - s),
      Offset(x + w - s, y + h),
      Offset(x + s, y + h),
      Offset(x + s, y + h - s),
      Offset(x, y + h - s),
      Offset(x, y + s),
      Offset(x + s, y + s),
    ]);

class TurboArt extends LayoutArt {
  final _go = Motion();
  final _text = TextKeep(pixelFont);
  final _pics = PictureKeep();
  final _px = RectBatch(4000);

  /// Roadside pictures already shrunk to a size, so every pixel on screen is
  /// the same size and nothing is scaled twice.
  final _small = <(String, int, bool), ui.Image>{};
  final _neon = <String, ui.Image>{};
  double _turn = 0;

  static const _w = 320.0, _h = 192.0, _hor = 97.0;

  @override
  void dispose() {
    _text.dispose();
    _pics.dispose();
    for (final i in [..._small.values, ..._neon.values]) {
      i.dispose();
    }
    _small.clear();
    _neon.clear();
  }

  static int _i(Color c) => c.toARGB32();
  static double _r(double x) => x.roundToDouble();

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final m = blendMode(n ? _night : _day, times), t = times.now;
    _go.step(f, t, dt);
    final v = _go.v, sf = _go.share, d = _go.dist;
    final hyper = modeShare(times, RideMode.hyper);

    // The road bends by itself, and leans the way the signal points.
    final bend = math.sin(d * .0045) * .8 + math.sin(d * .0021 + 1) * .7;
    final want =
        bend * clampD(v / 25, 0, 1) +
        (f.turnLeft && !f.turnRight
            ? -.9
            : f.turnRight && !f.turnLeft
            ? .9
            : 0);
    _turn = lerpD(_turn, want, math.min(1, dt * 3.6));

    c.save();
    c.scale(4);
    c.clipRect(const Rect.fromLTWH(0, 0, _w, _h));
    _sky(m, times, n, t);
    _skyline(m, times, hyper, t);
    _road(m);
    _px.flush(c);
    _trackside(c, f, n);
    if (sf > .55) {
      final a = withA(const Color(0xFFFFFFFF), (sf - .55) * 1.3);
      for (var i = 0; i < 14; i++) {
        final q = wrapD(i * .37 + t * 2.6, 1), an = i * 2.4, r = 70 + q * 150;
        _px.rect(
          _r(160 + math.cos(an) * r),
          _r(110 + math.sin(an) * r * .6),
          _r(4 + q * 20 * sf),
          1,
          _i(a),
        );
      }
    }
    _car(c, f, times, hyper, t);
    c.restore();
    _hud(c, f, m, times);
  }

  /// The lock screen's stage, on the game's own 320 by 192 screen, moving at
  /// [speed]. The car is drawn apart, by [racer].
  void stage(Canvas c, bool n, double t, double dt, double speed) {
    final m = (n ? _night : _day)[RideMode.normal]!;
    final times = LayoutTimes(
      now: t,
      mode: RideMode.normal,
      prevMode: RideMode.normal,
      modeAt: -99,
      bootAt: -99,
    );
    _go.dist += speed * dt / 3.6;
    _sky(m, times, n, t);
    _skyline(m, times, 0, t);
    _road(m);
    _px.flush(c);
    _trackside(c, const RideFrame(), n);
  }

  /// The car from behind in a 143 by 82 box at the origin.
  void racer(Canvas c, bool brake, double steer) {
    for (var k = 0; k < 5; k++) {
      final e = (k - 2).abs() * 4.0;
      _px.rect(20 + e, 62.0 + k, 103 - e * 2, 1, 0x800A0410);
    }
    _px.flush(c);
    final im = _pics['turbo_car_normal.png'];
    if (im == null) return;
    final i = (6 + steer * 8).round().clamp(0, 12);
    c.drawImageRect(
      im,
      Rect.fromLTWH(i * 143.0, brake ? 82 : 0, 143, 82),
      const Rect.fromLTWH(0, 0, 143, 82),
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  void _sky(Pal m, LayoutTimes times, bool n, double t) {
    final a = m.col('sky1'), b = m.col('sky2');
    for (var k = 0; k < 9; k++) {
      final q = k / 8;
      _px.rect(
        0,
        (k * _hor / 9).floorToDouble(),
        _w,
        12,
        _i(Color.lerp(a, b, q * q)!),
      );
    }
    final hyper = modeShare(times, RideMode.hyper),
        sport = modeShare(times, RideMode.sport);
    final stars = math.max(n ? 1.0 : 0.0, hyper * .5);
    if (stars > .05) {
      final white = _i(withA(const Color(0xFFFFFFFF), stars * .9));
      for (var i = 0; i < 60; i++) {
        if ((i + (t * 2).floor()) % 9 == 0) continue;
        _px.rect(
          (i * 73 % 320).toDouble(),
          (i * 37 % 70).toDouble(),
          1,
          1,
          white,
        );
      }
    }
    // The sun, or a crescent moon at night; in Hyper it is cut into slats.
    final sx = _r(248 - _turn * 14),
        r = (15 + 17 * hyper + 9 * sport).round(),
        sy = _r(lerpD(62, 80, clampD(sport + hyper, 0, 1)));
    final sun = _i(m.col('sun')), moon = n && hyper < .4 && sport < .4;
    for (var y = -r; y <= r; y++) {
      if (hyper > .3 && y > 0 && y % 6 < 2) continue;
      final w = _r(math.sqrt(r * r - y * y));
      var right = sx + w;
      if (moon) {
        final dy = y + 4.0, q = (r - 3) * (r - 3) - dy * dy;
        if (q > 0) right = math.min(right, _r(sx + 7 - math.sqrt(q)));
      }
      _px.ltrb(sx - w, sy + y, right, sy + y + 1, sun);
    }
    final cloud = _i(
      withA(const Color(0xFFFFFFFF), (1 - hyper) * (n ? .22 : .95)),
    );
    if (hyper < .9) {
      for (final (x0, y, w) in const [
        (20.0, 28.0, 34.0),
        (120.0, 36.0, 26.0),
        (210.0, 26.0, 40.0),
        (300.0, 42.0, 30.0),
      ]) {
        final x = _r(wrapD(x0 - _turn * 20 - t * 1.5, _w + 70) - 50);
        _px
          ..rect(x + 10, y - 6, w - 24, 3, cloud)
          ..rect(x + 5, y - 3, w - 14, 3, cloud)
          ..rect(x, y, w, 3, cloud)
          ..rect(x - 5, y + 3, w + 12, 2, cloud);
      }
    }
  }

  static double _hill(RideMode m, double x) => switch (m) {
    RideMode.eco => 16 + 7 * math.sin(x * .035) + 4 * math.sin(x * .09 + 1),
    RideMode.normal => math.max(
      3,
      12 * math.sin(x * .018 + 2) + 5 * math.sin(x * .05),
    ),
    RideMode.sport => switch (wrapD(x, 120)) {
      > 26 && < 72 => 27,
      > 20 && < 80 => 15,
      > 90 && < 112 => 19,
      _ => 6,
    },
    RideMode.hyper =>
      10.0 + ((x / 11).floor() * 7919 % 31).abs() + (wrapD(x, 11) < 2 ? -6 : 0),
    RideMode.reverse => switch (wrapD(x, 44)) {
      < 15 && final k => 12 + k * .7,
      < 30 && final k => 12 + (30 - k) * .7,
      _ => 7,
    },
  };

  void _skyline(Pal m, LayoutTimes times, double hyper, double t) {
    final k = times.modeK, moving = k < 1;
    double hill(double x) {
      final b = _hill(times.mode, x);
      return moving ? lerpD(_hill(times.prevMode, x), b, k) : b;
    }

    final pan = _go.dist * .05 + math.sin(_go.dist * .0021) * 90;
    final far = _i(m.col('far')), near = _i(m.col('near'));
    // Runs of equal height become one rectangle.
    void row(double Function(int) height, int col) {
      var from = 0;
      var was = height(0);
      for (var x = 1; x <= _w; x++) {
        final h = x < _w ? height(x) : double.nan;
        if (h == was) continue;
        _px.ltrb(from.toDouble(), _hor - was, x.toDouble(), _hor, col);
        from = x;
        was = h;
      }
    }

    row((x) => _r(hill(x * .8 + pan * .5 + 400) * 1.25 + 5), far);
    row((x) => _r(hill(x + pan) * .7), near);
    if (hyper > .3) {
      for (var i = 0; i < 90; i++) {
        final x = (i * 47 % 320).toDouble(), y = i * 13 % 30;
        if (y >= hill(x + pan) * .7 - 3) continue;
        _px.rect(
          x,
          _hor - y - 2,
          1,
          1,
          _i(
            withA(
              i % 3 == 0 ? const Color(0xFF40F0FF) : const Color(0xFFFFD84A),
              hyper,
            ),
          ),
        );
      }
    }
  }

  /// The road's middle at depth [p]. Things beside the car sit just past 1,
  /// where the bend is spent.
  double _centre(double p) =>
      160 + _turn * math.pow(math.max(0, 1 - p), 2.6) * 105;
  static double _half(double p) => 5 + p * 128;

  void _road(Pal m) {
    const rows = 95, band = 11.0;
    final ga = _i(m.col('ga')),
        gb = _i(m.col('gb')),
        ra = _i(m.col('road')),
        rb = _i(m.col('roadb')),
        ka = _i(m.col('rum')),
        kb = _i(m.col('rumb')),
        line = _i(m.col('line'));
    for (var i = 0; i < rows; i++) {
      final p = (i + .5) / rows, w = 9 / (p + .045) + _go.dist;
      final odd = (w / band).floor().isOdd, kerb = (w / band * 2).floor().isOdd;
      final o = _centre(p), r = _half(p), y = _hor + i, q = r * .13 + 1;
      _px
        ..rect(0, y, _w, 1, odd ? ga : gb)
        ..ltrb(_r(o - r - q), y, _r(o + r + q), y + 1, kerb ? ka : kb)
        ..ltrb(_r(o - r), y, _r(o + r), y + 1, odd ? ra : rb);
      if (!odd) continue;
      final lw = math.max(1.0, _r(r * .028));
      for (final s in const [-.34, .34]) {
        _px.rect(_r(o + s * r - lw / 2), y, lw, 1, line);
      }
    }
  }

  ui.Image _drawn(String name) => _neon[name] ??= () {
    final rec = ui.PictureRecorder(), c = Canvas(rec), b = RectBatch(80);
    const pink = 0xFFFF3C98, cyan = 0xFF40F0FF, gold = 0xFFFFD84A;
    if (name == 'tower') {
      b
        ..rect(4, 6, 32, 86, 0xFF140A3C)
        ..rect(4, 6, 3, 86, cyan)
        ..rect(4, 4, 32, 3, pink);
      for (var y = 14; y < 86; y += 10) {
        for (var x = 11; x < 32; x += 8) {
          b.rect(x + .0, y + .0, 5, 5, (x + y) % 3 == 0 ? pink : gold);
        }
      }
    } else {
      b
        ..rect(20, 20, 4, 36, cyan)
        ..rect(0, 0, 44, 24, pink);
      for (var k = 0; k < 3; k++) {
        for (var y = 0; y < 16; y++) {
          b.rect(
            5.0 + k * 13 + (y < 8 ? y : 15 - y),
            4.0 + y,
            4,
            1,
            0xFFFFFFFF,
          );
        }
      }
    }
    b.flush(c);
    return rec.endRecording().toImageSync(44, 92);
  }();

  /// [name] at [h] pixels tall, or null until its picture has loaded.
  ui.Image? _sized(String name, int h, bool night) {
    final neon = name == 'tower' || name == 'sign';
    final src = neon ? _drawn(name) : _pics['turbo_$name.png'];
    if (src == null) return null;
    final dark = night && !neon && name != 'street_lamp_01';
    return _small[(name, h, dark)] ??= () {
      final sh = name == 'sign' ? 56.0 : src.height.toDouble();
      final w = math.max(1, (src.width * h / sh).round());
      final rec = ui.PictureRecorder();
      Canvas(rec).drawImageRect(
        src,
        Rect.fromLTWH(0, 0, src.width.toDouble(), sh),
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        Paint()
          ..filterQuality = FilterQuality.none
          ..colorFilter = dark
              ? const ColorFilter.mode(Color(0x80100622), BlendMode.srcATop)
              : null,
      );
      return rec.endRecording().toImageSync(w, h);
    }();
  }

  static const _tall = {
    'tree_small_02': 105,
    'island_tree_01': 105,
    'jacaranda_tree': 100,
    'fir_tree_01': 115,
    'quiver_tree_02': 110,
    'quiver_tree_01': 115,
    'boulder_01': 40,
    'namaqualand_boulder_02': 40,
    'othonna_cerarioides': 45,
    'street_lamp_01': 115,
    'concrete_road_barrier': 35,
    'tower': 92,
    'sign': 56,
  };

  void _trackside(Canvas c, RideFrame f, bool night) {
    const gap = 13.0;
    final o = wrapD(_go.dist, gap), n0 = (_go.dist / gap).floor();
    final set = _roadside[f.mode]!;
    for (var n = 16; n >= 0; n--) {
      final z = n * gap - o + 9;
      if (z < 8.4) continue;
      final p = 9 / z - .045;
      if (p <= .012) continue;
      final id = n0 + n, side = id.isOdd ? 1 : -1;
      final (name, size) = set[id * 7 % 4];
      // Steps of about 6%: small enough not to show, few enough to keep.
      final want = _tall[name]! * p * size * .72;
      if (want < 1) continue;
      final h = math
          .pow(1.06, (math.log(want) / math.log(1.06)).round())
          .round()
          .clamp(1, 160);
      final im = _sized(name, h, night);
      if (im == null) continue;
      final x =
          _centre(p) +
          side * (_half(p) * 1.27 + im.width / 2 + 3 * p + id * 31 % 7 * p * 4);
      c.drawImage(
        im,
        Offset(_r(x - im.width / 2), _r(_hor + p * 95 - im.height + 1)),
        Paint()..filterQuality = FilterQuality.none,
      );
    }
  }

  /// 13 steering angles, with and without brake lights.
  void _car(Canvas c, RideFrame f, LayoutTimes times, double hyper, double t) {
    const w = 143.0, h = 82.0;
    final turn = clampD(_turn * .5, -.72, .72);
    final bump = _go.v > 1 ? _r(math.sin(_go.dist * 1.1) * .7) : 0.0;
    // It rolls in from below as the layout starts up.
    final roll = _r((1 - easeOut(times.bootK(.8))) * 80);
    final x = _r(160 - w / 2 + turn * 13), y = 113 + bump + roll;
    final still = f.parked && f.speed == 0;
    final brake = still || _go.accel < -2;
    // The car's back swings out as it turns, and its lamps go with it.
    final near = 1 - turn.abs() * .2;
    final mid = x + w / 2, lean = turn * 13;
    for (var k = 0; k < 5; k++) {
      final e = (k - 2).abs() * 4.0;
      _px.rect(x + 20 + e, y + 62 + k, 103 - e * 2, 1, 0x800A0410);
    }
    if (hyper > .05 && (t * 20).floor() % 3 != 0) {
      _px
        ..rect(
          x + 18,
          y + 64,
          107,
          2,
          _i(withA(const Color(0xFFFF3CA8), hyper)),
        )
        ..rect(
          x + 26,
          y + 66,
          91,
          1,
          _i(withA(const Color(0xFFFFD0F0), hyper)),
        );
    }
    _px.flush(c);
    // New paint flickers in, as games did it.
    final old = times.changed && times.modeT < .45 && (t * 16).floor().isOdd;
    final now = _pics['turbo_car_${f.mode.name}.png'];
    final im = old ? _pics['turbo_car_${times.prevMode.name}.png'] ?? now : now;
    if (im != null) {
      final i = (6 + turn * 8).round().clamp(0, 12);
      c.drawImageRect(
        im,
        Rect.fromLTWH(i * w, brake ? h : 0, w, h),
        Rect.fromLTWH(x, y, w, h),
        Paint()..filterQuality = FilterQuality.none,
      );
    }
    for (final s in const [-1, 1]) {
      if (brake) {
        final bx = _r(mid + s * 23 * near + lean);
        _px
          ..rect(bx - 10, y + 28, 20, 3, 0x8CFF2814)
          ..rect(bx - 7, y + 27, 14, 5, 0x59FF4628);
      }
      if ((s < 0 ? f.turnLeft : f.turnRight) && t * 1.6 % 1 < .62) {
        final bx = _r(mid + s * 29 * near + lean);
        _px
          ..rect(bx - 6, y + 25, 12, 8, 0x66FFBE28)
          ..rect(bx - 4, y + 27, 8, 4, 0xFFFFD02A);
      }
      final fire = hyper * clampD(_go.v / 60, 0, 1);
      if (fire < .05) continue;
      final bx = _r(mid + s * 31 * near + lean);
      for (var k = 0; k < 5; k++) {
        final l = _r(
          (6 + 12 * math.sin(t * 31 + k * 2 + s).abs()) *
              fire *
              (1 - (k - 2).abs() * .22),
        );
        _px.rect(
          bx + k - 2,
          y + 59,
          1,
          l,
          k % 4 == 0 ? 0xFFFF7A1E : 0xFFFFE45A,
        );
        if (k == 2) _px.rect(bx, y + 59, 1, _r(l * .6), 0xFFFFFFFF);
      }
    }
    _px.flush(c);
  }

  void _outlined(
    Canvas c,
    String s,
    double y,
    double size,
    Color col,
    Color edge,
    double o,
  ) {
    // A pixel face carries its spacing on the right of every letter.
    final x = 640 + size * .06;
    _text.cap(c, s, x, y + o, size: size, color: edge, outline: o * 2);
    _text.cap(c, s, x, y, size: size, color: edge, outline: o * 2);
    _text.cap(c, s, x, y, size: size, color: col);
  }

  void _hud(Canvas c, RideFrame f, Pal m, LayoutTimes times) {
    final shadow = m.col('shadow'), num = m.col('num'), t = times.now;
    _outlined(
      c,
      modeWord(f.mode).toUpperCase(),
      128,
      26,
      m.col('sun'),
      shadow,
      4,
    );
    final hop = _go.sinceTen(t) < .16 && _go.v > 5 ? -8.0 : 0.0;
    _outlined(c, speedOrState(f), 243 + hop, 144, num, shadow, 8);

    c.drawRect(const Rect.fromLTWH(424, 336, 432, 30), fillOf(shadow));
    // The rev bar fills once on starting up, then follows the speed.
    final show = startsUp(f, times, 1.1)
        ? math.sin(times.bootK(1.1) * math.pi) * 110
        : _go.v;
    final lit = (clampD(show / 110, 0, 1) * 20).round();
    for (var k = 0; k < 20; k++) {
      _px.rect(
        430.0 + k * 21,
        342,
        17,
        18,
        k >= lit
            ? 0x33FFFFFF
            : k < 11
            ? 0xFF5CF060
            : k < 16
            ? 0xFFFFD83A
            : 0xFFFF4A2A,
      );
    }
    _outlined(c, unitWord(f).toUpperCase(), 394, 22, num, shadow, 4);

    final box = m.col('box'), ink = m.col('boxi');
    var left = 0, right = 0;
    for (final r in readingsOf(f)) {
      final x = r.left ? 56.0 : 1036.0,
          y = const [344.0, 470.0][r.left ? left++ : right++],
          h = r.share == null ? 84.0 : 114.0;
      c.drawPath(pixelBox(x, y, 188, h), fillOf(ink));
      c.drawPath(pixelBox(x + 4, y + 4, 180, h - 8), fillOf(box));
      _text.cap(
        c,
        r.value.toUpperCase(),
        x + 95,
        y + 31,
        // Seven letters are as many as fit at the full size.
        size: r.value.length > 7 ? 20 : 24,
        color: ink,
      );
      _text.cap(c, r.label.toUpperCase(), x + 95, y + 60, size: 15, color: ink);
      if (r.share case final q?) {
        for (var k = 0; k < 10; k++) {
          _px.rect(
            x + 16 + k * 16,
            y + 80,
            12,
            18,
            k >= (q * 10).round()
                ? 0x2EFFFFFF
                : !r.left
                ? 0xFFFFD83A
                : r.low
                ? 0xFFFF4A2A
                : 0xFF5CF060,
          );
        }
      }
    }
    _px.flush(c);
    turnSignal(
      c,
      SignalStyle.pixels,
      const Offset(296, 243),
      -1,
      f.turnLeft,
      t,
      82,
    );
    turnSignal(
      c,
      SignalStyle.pixels,
      const Offset(984, 243),
      1,
      f.turnRight,
      t,
      82,
    );
  }
}

/// Kept for tests: every picture the layout can ask for.
Iterable<String> get turboPictures => {
  for (final m in RideMode.values) 'turbo_car_${m.name}.png',
  for (final set in _roadside.values)
    for (final (name, _) in set)
      if (name != 'tower' && name != 'sign') 'turbo_$name.png',
};

/// The Normal colours, for the lock screen.
Pal turboPal(bool night) => (night ? _night : _day)[RideMode.normal]!;
