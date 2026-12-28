import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../services/analytics_logger.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';

/// Tools for the picture-heavy layouts: many small shapes in one draw call,
/// kept text, and pictures from `assets/layouts/`.

/// Thousands of flat rectangles, drawn together. No smoothing at the edges,
/// so whole-number corners stay sharp.
class RectBatch {
  RectBatch(int rects)
    : _xy = Float32List(rects * 12),
      _col = Int32List(rects * 6);

  Float32List _xy;
  Int32List _col;
  int _n = 0;

  int get length => _n;

  void ltrb(double l, double t, double r, double b, int argb) {
    if (r <= l || b <= t) return;
    if (_n * 6 == _col.length) {
      _xy = Float32List(_xy.length * 2)..setAll(0, _xy);
      _col = Int32List(_col.length * 2)..setAll(0, _col);
    }
    final p = _n * 12, q = _n * 6;
    _xy
      ..[p] = l
      ..[p + 1] = t
      ..[p + 2] = r
      ..[p + 3] = t
      ..[p + 4] = l
      ..[p + 5] = b
      ..[p + 6] = r
      ..[p + 7] = t
      ..[p + 8] = r
      ..[p + 9] = b
      ..[p + 10] = l
      ..[p + 11] = b;
    for (var i = 0; i < 6; i++) {
      _col[q + i] = argb;
    }
    _n++;
  }

  void rect(double x, double y, double w, double h, int argb) =>
      ltrb(x, y, x + w, y + h, argb);

  void flush(Canvas c) {
    if (_n == 0) return;
    final v = ui.Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_xy, 0, _n * 12),
      colors: Int32List.sublistView(_col, 0, _n * 6),
    );
    c.drawVertices(v, BlendMode.dst, Paint());
    v.dispose();
    _n = 0;
  }
}

/// Many round spots in one draw call, in the order they were added.
class DiscBatch {
  DiscBatch(int discs)
    : _tf = Float32List(discs * 4),
      _src = Float32List(discs * 4),
      _col = Int32List(discs);

  Float32List _tf, _src;
  Int32List _col;
  int _n = 0;

  static const _r = 31.0, _box = 64.0;
  static final ui.Image _spot = () {
    final rec = ui.PictureRecorder();
    Canvas(rec).drawCircle(
      const Offset(_box / 2, _box / 2),
      _r,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    return rec.endRecording().toImageSync(_box.toInt(), _box.toInt());
  }();

  void add(double x, double y, double r, int argb) {
    if (r < .5) return;
    if (_n == _col.length) {
      _tf = Float32List(_tf.length * 2)..setAll(0, _tf);
      _src = Float32List(_src.length * 2)..setAll(0, _src);
      _col = Int32List(_col.length * 2)..setAll(0, _col);
    }
    final s = r / _r, p = _n * 4;
    _tf
      ..[p] = s
      ..[p + 1] = 0
      ..[p + 2] = x - s * _box / 2
      ..[p + 3] = y - s * _box / 2;
    _src
      ..[p] = 0
      ..[p + 1] = 0
      ..[p + 2] = _box
      ..[p + 3] = _box;
    _col[_n] = argb;
    _n++;
  }

  void flush(Canvas c) {
    if (_n == 0) return;
    c.drawRawAtlas(
      _spot,
      Float32List.sublistView(_tf, 0, _n * 4),
      Float32List.sublistView(_src, 0, _n * 4),
      Int32List.sublistView(_col, 0, _n),
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.medium,
    );
    _n = 0;
  }
}

/// Laid-out text, kept between frames: the same letters come back again and
/// again on these layouts, and laying them out is the slow part.
class TextKeep {
  TextKeep(this.family, {this.weight = FontWeight.w400});
  final String family;
  final FontWeight weight;

  final _kept = <(String, double, int, double), TextPainter>{};

  TextPainter _get(String s, double size, Color color, double outline) {
    final key = (s, size, color.toARGB32(), outline);
    final hit = _kept[key];
    if (hit != null) return hit;
    if (_kept.length > 220) dispose();
    return _kept[key] = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: family,
          fontSize: size,
          fontWeight: weight,
          color: outline > 0 ? null : color,
          foreground: outline > 0
              ? (Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeJoin = StrokeJoin.miter
                  ..strokeWidth = outline
                  ..color = color)
              : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  double width(String s, double size) =>
      _get(s, size, const Color(0xFF000000), 0).width;

  /// [s] with its figures centred on ([x], [cy]).
  void cap(
    Canvas c,
    String s,
    double x,
    double cy, {
    required double size,
    required Color color,
    TextAlign align = TextAlign.center,
    double outline = 0,
  }) {
    final tp = _get(s, size, color, outline);
    final dx = switch (align) {
      TextAlign.center => x - tp.width / 2,
      TextAlign.right => x - tp.width,
      _ => x,
    };
    final base = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.paint(c, Offset(dx, cy + size * figureHeight(family) / 2 - base));
  }

  void dispose() {
    for (final t in _kept.values) {
      t.dispose();
    }
    _kept.clear();
  }
}

/// Pictures from `assets/layouts/`, fetched the first time they are asked
/// for. Until one arrives the layout draws without it.
class PictureKeep {
  final _have = <String, ui.Image?>{};
  bool _gone = false;

  ui.Image? operator [](String name) {
    if (!_have.containsKey(name)) {
      _have[name] = null;
      unawaited(_fetch(name));
    }
    return _have[name];
  }

  Future<void> _fetch(String name) async {
    try {
      final data = await rootBundle.load('assets/layouts/$name');
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      _gone ? image.dispose() : _have[name] = image;
    } on Object catch (e) {
      // The speed and readings never depend on a picture.
      logEvent('layout', 'picture_failed', {'name': name, 'error': '$e'});
    }
  }

  void dispose() {
    _gone = true;
    for (final i in _have.values) {
      i?.dispose();
    }
    _have.clear();
  }
}

/// A palette from hex colours in the order of [keys], both split on spaces.
Pal hexPal(String keys, String colours) {
  final k = keys.split(' '), v = colours.split(' ');
  assert(k.length == v.length, '${k.length} names, ${v.length} colours');
  return Pal({
    for (var i = 0; i < k.length; i++)
      k[i]: Color(0xFF000000 | int.parse(v[i], radix: 16)),
  });
}

/// [c] darker for [f] under 1, lighter up to 2.
Color shade(Color c, double f) => f <= 1
    ? Color.lerp(const Color(0xFF000000), c, f)!
    : Color.lerp(c, const Color(0xFFFFFFFF), f - 1)!;

Paint fillOf(Color c) => Paint()..color = c;

Paint lineOf(Color c, double w) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeWidth = w
  ..color = c;

RRect rrect(double x, double y, double w, double h, double r) =>
    RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

double wrapD(double x, double m) => ((x % m) + m) % m;

double smoothD(double x) {
  final t = clampD(x, 0, 1);
  return t * t * (3 - 2 * t);
}

/// The four small readings every one of these layouts carries.
class Reading {
  const Reading(this.left, this.value, this.label, [this.share]);
  final bool left;
  final String value, label;

  /// 0..1 for the readings that have a bar.
  final double? share;

  bool get low => left && share != null && share! < .2;
}

List<Reading> readingsOf(RideFrame f) => [
  Reading(
    true,
    f.batteryKnown ? '${f.battery}%' : '--',
    'Battery',
    f.batteryKnown ? clampD(f.battery / 100, 0, 1) : 0,
  ),
  Reading(true, f.rangeKnown ? '${f.range} km' : '--', 'Range'),
  Reading(
    false,
    '${f.powerKw < -.05 ? '-' : ''}${f.powerKw.abs().toStringAsFixed(1)} kW',
    f.regen ? 'Regen' : 'Power',
    clampD(f.powerFraction.abs(), 0, 1),
  ),
  Reading(false, '${f.tripKm.toStringAsFixed(1)} km', 'Trip'),
];

/// The words under the number.
String unitWord(RideFrame f) => f.reverse
    ? '${f.speed.round()} km/h'
    : f.hillHold
    ? 'Hold'
    : f.parked && f.speed == 0
    ? 'Parked'
    : 'km/h';

/// How a layout's scene moves: everything grows with the wheel, never with
/// the clock alone, so a stopped scooter has a calm screen.
class Motion {
  double v = -1, flow = 0, swim = 0, dist = 0, accel = 0;
  double _tensAt = -9;
  int _tens = 0;

  void step(RideFrame f, double now, double dt) {
    if (v < 0) {
      v = f.speed;
      _tens = v ~/ 10;
    }
    final next = lerpD(v, f.speed, math.min(1, dt * 5));
    if (dt > 0) {
      accel = lerpD(accel, (next - v) / dt, math.min(1, dt * 4));
    }
    v = next;
    final dir = f.reverse ? -1 : 1;
    flow += dir * (.12 + v * .016) * dt;
    swim += (2.2 + v * .085) * dt;
    dist += dir * v * dt / 3.6;
    final tens = f.speed ~/ 10;
    if (tens != _tens) {
      _tens = tens;
      _tensAt = now;
    }
  }

  /// 0..1 towards the scooter's top speed.
  double get share => clampD(v / 108, 0, 1);

  /// Seconds since the speed crossed a ten.
  double sinceTen(double now) => now - _tensAt;
}

/// How much of [mode]'s look is on screen while modes change over.
double modeShare(LayoutTimes t, RideMode mode) =>
    (t.mode == mode ? t.modeK : 0) + (t.prevMode == mode ? 1 - t.modeK : 0);

String modeWord(RideMode m) => switch (m) {
  RideMode.eco => 'Eco',
  RideMode.normal => 'Normal',
  RideMode.sport => 'Sport',
  RideMode.hyper => 'Hyper',
  RideMode.reverse => 'Reverse',
};

/// Whether to show the first [dur] seconds of a start-up on the readings.
/// Never on the move: a layout also starts when the rider comes back to it
/// from Android Auto, and the speed has to be there at once.
bool startsUp(RideFrame f, LayoutTimes times, double dur) =>
    f.speed < 1 && times.booting(dur);
