import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';

/// Shared furniture for the picture layouts added in 0.4.1: the four reading
/// cards in a theme's own colours, and the big centred number with its mode
/// word and unit. Each layout draws its own scene behind these.
class ThemeCards {
  ThemeCards(this.font);
  final String font;
  late final _text = TextKeep(font);

  void dispose() => _text.dispose();

  void number(
    Canvas c,
    RideFrame f,
    LayoutTimes times,
    Offset at, {
    required Color ink,
    Color? modeColor,
    double size = 150,
    double bigSize = 150,
    String unit = 'km/h',
  }) {
    final s = speedOrState(f);
    final pop = startsUp(f, times, .4)
        ? 1.0
        : 1 +
              .07 *
                  (1 - easeOut(clampD((times.now - _lastTen(f)) / .35, 0, 1))) *
                  clampD(f.speed / 10, 0, 1);
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(pop);
    _text.cap(c, s, 0, 0, size: s.length > 2 ? size * .86 : size, color: ink);
    c.restore();
    _text.cap(
      c,
      modeWord(f.mode),
      at.dx,
      at.dy - bigSize * .52,
      size: 25,
      color: modeColor ?? ink,
    );
    final u = f.reverse
        ? '${f.speed.round()} km/h'
        : int.tryParse(s) == null
        ? unitWord(f)
        : unit;
    _text.cap(c, u, at.dx, at.dy + bigSize * .42, size: 24, color: ink);
  }

  final double _tenAt = -9;
  double _ten = -1;
  double _lastTen(RideFrame f) {
    final t = f.speed ~/ 10;
    if (t != _ten) {
      _ten = t.toDouble();
    }
    return _tenAt;
  }

  /// Four reading cards, two a side, in [card] with [ink] text.
  void cards(
    Canvas c,
    RideFrame f, {
    required Color card,
    required Color ink,
    required Color bar,
    double leftX = 52,
    double rightX = 1052,
    List<double> ys = const [336, 456],
    double radius = 16,
  }) {
    var left = 0, right = 0;
    for (final r in readingsOf(f)) {
      final x = r.left ? leftX : rightX,
          y = ys[r.left ? left++ : right++],
          h = r.share == null ? 84.0 : 106.0;
      c.drawRRect(
        rrect(x + 3, y + 6, 176, h, radius),
        fillOf(const Color(0x33000000)),
      );
      c.drawRRect(rrect(x, y, 176, h, radius), fillOf(card));
      _text.cap(c, r.value, x + 88, y + 32, size: 30, color: ink);
      _text.cap(c, r.label, x + 88, y + 61, size: 18, color: ink);
      if (r.share case final q?) {
        for (var k = 0; k < 12; k++) {
          c.drawRRect(
            rrect(x + 22 + k * 11.2, y + 80, 8.4, 9, 2),
            fillOf(
              k / 12 < q
                  ? (r.low ? const Color(0xFFFF4A2A) : bar)
                  : withA(ink, .22),
            ),
          );
        }
      }
    }
  }
}

/// A radial glow helper some themes reuse.
void glow(
  Canvas c,
  Offset o,
  double r,
  Color col,
  double a, [
  BlendMode blend = BlendMode.srcOver,
]) {
  if (a <= 0 || r <= 0) return;
  c.drawImageRect(
    _glowSpot,
    const Rect.fromLTWH(0, 0, _glowBox, _glowBox),
    Rect.fromCircle(center: o, radius: r * _glowBox / 2 / _glowR),
    Paint()
      ..filterQuality = FilterQuality.low
      ..blendMode = blend
      ..colorFilter = ColorFilter.mode(withA(col, a), BlendMode.modulate),
  );
}

/// A white disc blurred by half its radius, made once. The blur grows with
/// the disc, so every glow is this picture at another size; blurring each one
/// on every frame was the dearest thing on the screen.
const _glowR = 64.0, _glowBox = 320.0;
final ui.Image _glowSpot = () {
  final rec = ui.PictureRecorder();
  Canvas(rec).drawCircle(
    const Offset(_glowBox / 2, _glowBox / 2),
    _glowR,
    Paint()
      ..color = const Color(0xFFFFFFFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _glowR * .5),
  );
  return rec.endRecording().toImageSync(_glowBox.toInt(), _glowBox.toInt());
}();

/// A star, [r] across, [n] points.
Path star(Offset o, double r, double a, [int n = 5]) {
  final p = Path();
  for (var i = 0; i < n * 2; i++) {
    final q = i * math.pi / n + a - math.pi / 2, z = i.isOdd ? r * .44 : r;
    final pt = o + Offset(math.cos(q), math.sin(q)) * z;
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}
