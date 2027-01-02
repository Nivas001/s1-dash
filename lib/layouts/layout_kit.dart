import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/rendering.dart';

import '../theme/typography.dart';
import 'ride_frame.dart';

/// Shared pieces for the full layouts: timing for mode changes and start-up,
/// palette blending, text, the capsule tick ring and the turn arrow.
/// Every layout paints on a 1280x768 canvas.
const layoutSize = Size(1280, 768);

double clampD(double v, double a, double b) => v < a ? a : (v > b ? b : v);
double lerpD(double a, double b, double t) => a + (b - a) * t;
double easeIO(double x) =>
    x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;
double easeOut(double x) => 1 - math.pow(1 - x, 3).toDouble();
double easeBack(double x) {
  const c = 1.7;
  return 1 + (c + 1) * math.pow(x - 1, 3) + c * math.pow(x - 1, 2);
}

/// When the mode last changed and when the layout last started up, on the
/// layout's own clock (seconds).
class LayoutTimes {
  LayoutTimes({
    required this.now,
    required this.mode,
    required this.prevMode,
    required this.modeAt,
    required this.bootAt,
  });

  final double now;
  final RideMode mode;
  final RideMode prevMode;
  final double modeAt;
  final double bootAt;

  /// Seconds since the mode changed; large when it never did.
  double get modeT => now - modeAt;

  /// The mode change eased over 0.9 s: 0 old look, 1 new look.
  double get modeK => easeIO(clampD(modeT / .9, 0, 1));

  /// A mode change has happened since the layout opened.
  bool get changed => modeAt > 0;

  double bootT() => now - bootAt;
  double bootK(double dur) => clampD(bootT() / dur, 0, 1);
  bool booting(double dur) => bootT() >= 0 && bootT() < dur;
}

/// One look of a layout: named colours and numbers, blended between modes.
class Pal {
  const Pal(this.c, [this.n = const {}]);

  final Map<String, Color> c;
  final Map<String, double> n;

  Color col(String k) => c[k]!;
  double num(String k) => n[k]!;

  static Pal blend(Pal a, Pal b, double k) => Pal(
    {
      for (final e in b.c.entries)
        e.key: Color.lerp(a.c[e.key] ?? e.value, e.value, k)!,
    },
    {
      for (final e in b.n.entries)
        e.key: lerpD(a.n[e.key] ?? e.value, e.value, k),
    },
  );
}

/// The palette for [times], blending the previous mode's into the current's.
Pal blendMode(Map<RideMode, Pal> pals, LayoutTimes times) => Pal.blend(
  pals[times.prevMode] ?? pals[RideMode.normal]!,
  pals[times.mode]!,
  times.modeK,
);

Color withA(Color c, double a) => c.withValues(alpha: clampD(a, 0, 1));

/// Text at a baseline (or centred on [y] when [middle]).
void drawText(
  Canvas canvas,
  String s,
  double x,
  double y, {
  required double size,
  required Color color,
  FontWeight weight = FontWeight.w400,
  TextAlign align = TextAlign.left,
  double spacing = 0,
  bool middle = false,
  List<Shadow>? shadows,
  bool italic = false,
  String family = DashText.family,
  bool narrow = false,
}) {
  final tp = _kept(
    s,
    size: size,
    color: color,
    weight: weight,
    spacing: spacing,
    shadows: shadows,
    italic: italic,
    family: family,
    narrow: narrow,
  );
  var dx = x;
  if (align == TextAlign.center) dx -= tp.width / 2;
  if (align == TextAlign.right) dx -= tp.width;
  final dy = middle
      ? y - tp.height / 2
      : y - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  tp.paint(canvas, Offset(dx, dy));
}

/// Text laid out for the layouts and kept between frames, oldest use first.
/// Laying out every word on every frame was most of the older layouts' work,
/// and each one held native memory until the garbage collector came round.
final _texts = <Object, TextPainter>{};
const _maxTexts = 160;

@visibleForTesting
int get keptTexts => _texts.length;

TextPainter _kept(
  String s, {
  required double size,
  Color? color,
  FontWeight weight = FontWeight.w400,
  double spacing = 0,
  List<Shadow>? shadows,
  bool italic = false,
  String family = DashText.family,
  bool narrow = false,
}) {
  final key = (
    s,
    size,
    color?.toARGB32(),
    weight,
    spacing,
    italic,
    family,
    narrow,
    shadows == null ? 0 : Object.hashAll(shadows),
  );
  final hit = _texts.remove(key);
  if (hit != null) return _texts[key] = hit;
  if (_texts.length >= _maxTexts) {
    _texts.remove(_texts.keys.first)!.dispose();
  }
  return _texts[key] = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight,
        fontVariations: faceAxes(family, size, weight, narrow: narrow),
        color: color,
        letterSpacing: spacing,
        shadows: shadows,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
}

double textWidth(
  String s, {
  required double size,
  FontWeight weight = FontWeight.w400,
  double spacing = 0,
  String family = DashText.family,
  bool narrow = false,
}) {
  // Measured without tabular figures, as it always was.
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight,
        fontVariations: faceAxes(family, size, weight, narrow: narrow),
        letterSpacing: spacing,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

/// Starts a block drawn at [alpha]; end it with [Canvas.restore]. Fully solid,
/// it needs no layer: a full-screen one costs the scooter's graphics chip as
/// much as repainting the screen.
void fadeLayer(Canvas c, double alpha) => alpha >= 1
    ? c.save()
    : c.saveLayer(
        Offset.zero & layoutSize,
        Paint()..color = withA(const Color(0xFF000000), alpha),
      );

/// Display faces the layouts bundle beside the app's own Archivo.
const headingFont = 'BricolageGrotesque',
    labelFont = 'Inter',
    tapeFont = 'Righteous',
    markerFont = 'PermanentMarker',
    roarFont = 'BowlbyOne',
    boardFont = 'BarlowCondensed',
    pixelFont = 'PressStart2P',
    waveFont = 'LilitaOne',
    truckFont = 'Shrikhand';

/// The variable faces' axes. [narrow] is for the big speed figures, which are
/// tall and condensed so three of them still fit a dial.
List<FontVariation>? faceAxes(
  String family,
  double size,
  FontWeight weight, {
  bool narrow = false,
}) => switch (family) {
  headingFont => [
    FontVariation('opsz', size.clamp(12, 96)),
    const FontVariation('wght', 800),
    FontVariation('wdth', narrow ? 75 : 100),
  ],
  labelFont => [
    FontVariation('opsz', size.clamp(14, 32)),
    FontVariation('wght', weight.value.toDouble()),
  ],
  _ => null,
};

/// Twice the height of the middle of each face's figures above the baseline,
/// as a share of the font size: how tall they are, for faces that sit on it.
double figureHeight(String family) => _figureHeight[family] ?? .7;

const _figureHeight = {
  headingFont: .673,
  labelFont: .727,
  tapeFont: .704,
  markerFont: .718,
  roarFont: .737,
  boardFont: .705,
  pixelFont: 1.125,
  waveFont: .698,
  truckFont: .66,
  DashText.family: .686,
};

/// One line centred on ([x], [cy]) by its figures. A display face's line box
/// is rarely centred on what it draws, so centring the box sits numbers low.
void capText(
  Canvas canvas,
  String s,
  double x,
  double cy, {
  required double size,
  required Color color,
  required String family,
  double spacing = 0,
  TextAlign align = TextAlign.center,
  FontWeight weight = FontWeight.w400,
  bool narrow = false,
}) => drawText(
  canvas,
  s,
  align == TextAlign.center ? x + spacing / 2 : x,
  cy + size * _figureHeight[family]! / 2,
  size: size,
  color: color,
  family: family,
  spacing: spacing,
  align: align,
  weight: weight,
  narrow: narrow,
);

/// A stadium (capsule) of width [w] and height [h] centred on [c].
Path stadiumPath(Offset c, double w, double h) {
  final r = h / 2, a = math.max(0.0, (w - h) / 2);
  return Path()
    ..moveTo(c.dx - a, c.dy - r)
    ..lineTo(c.dx + a, c.dy - r)
    ..arcTo(
      Rect.fromCircle(center: Offset(c.dx + a, c.dy), radius: r),
      -math.pi / 2,
      math.pi,
      false,
    )
    ..lineTo(c.dx - a, c.dy + r)
    ..arcTo(
      Rect.fromCircle(center: Offset(c.dx - a, c.dy), radius: r),
      math.pi / 2,
      math.pi,
      false,
    )
    ..close();
}

/// The point [s] along the stadium's edge, starting at the top centre and
/// going clockwise, with the outward normal.
(Offset, Offset) stadiumPoint(Offset c, double w, double h, double s) {
  final r = h / 2,
      a = math.max(0.0, (w - h) / 2),
      len = 4 * a + 2 * math.pi * r;
  s = ((s % len) + len) % len;
  if (s < a) return (Offset(c.dx + s, c.dy - r), const Offset(0, -1));
  s -= a;
  if (s < math.pi * r) {
    final an = -math.pi / 2 + s / r;
    return (
      Offset(c.dx + a + math.cos(an) * r, c.dy + math.sin(an) * r),
      Offset(math.cos(an), math.sin(an)),
    );
  }
  s -= math.pi * r;
  if (s < 2 * a) return (Offset(c.dx + a - s, c.dy + r), const Offset(0, 1));
  s -= 2 * a;
  if (s < math.pi * r) {
    final an = math.pi / 2 + s / r;
    return (
      Offset(c.dx - a + math.cos(an) * r, c.dy + math.sin(an) * r),
      Offset(math.cos(an), math.sin(an)),
    );
  }
  s -= math.pi * r;
  return (Offset(c.dx - a + s, c.dy - r), const Offset(0, -1));
}

double stadiumLength(double w, double h) =>
    4 * math.max(0.0, (w - h) / 2) + math.pi * h;

/// Strokes [lines] (pairs of points) in one path, with an optional glow.
void strokeLines(
  Canvas canvas,
  List<(Offset, Offset)> lines,
  Color color,
  double width, {
  double glow = 0,
}) {
  if (lines.isEmpty) return;
  final path = Path();
  for (final (a, b) in lines) {
    path
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
  }
  if (glow > 0) {
    canvas.drawPath(
      path,
      Paint()
        ..color = withA(color, color.a * .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 2.2
        ..strokeCap = StrokeCap.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, glow / 2),
    );
  }
  canvas.drawPath(
    path,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round,
  );
}

ui.Gradient linearV(
  double y0,
  double y1,
  List<Color> colors, [
  List<double>? stops,
]) => ui.Gradient.linear(Offset(0, y0), Offset(0, y1), colors, stops);

/// One layout's drawing and the state it keeps between frames (scroll
/// phases, smoothed values, particles). Draws on the 1280x768 canvas.
abstract class LayoutArt {
  double _last = -1;

  void draw(Canvas c, RideFrame f, LayoutTimes times, bool night, double dt);

  /// Lets go of pictures and kept text when the layout closes.
  void dispose() {}
}

/// Paints a [LayoutArt] scaled to the widget, handing it the time since its
/// last frame.
class ArtPainter extends CustomPainter {
  ArtPainter({
    required this.art,
    required this.frame,
    required this.times,
    required this.night,
  });

  final LayoutArt art;
  final RideFrame frame;
  final LayoutTimes times;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final dt = art._last < 0 ? 0.0 : clampD(times.now - art._last, 0, .05);
    art._last = times.now;
    canvas.save();
    canvas.scale(
      size.width / layoutSize.width,
      size.height / layoutSize.height,
    );
    art.draw(canvas, frame, times, night, dt);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ArtPainter old) => true;
}

/// A stroked circular arc from [a0] through [sweep] radians.
void strokeArc(
  Canvas c,
  Offset center,
  double r,
  double a0,
  double sweep,
  double width,
  Color color, {
  double glow = 0,
  bool round = true,
}) {
  final rect = Rect.fromCircle(center: center, radius: r);
  if (glow > 0) {
    c.drawArc(
      rect,
      a0,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 2
        ..strokeCap = round ? StrokeCap.round : StrokeCap.butt
        ..color = withA(color, color.a * .7)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, glow / 2),
    );
  }
  c.drawArc(
    rect,
    a0,
    sweep,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = round ? StrokeCap.round : StrokeCap.butt
      ..color = color,
  );
}

void fillCircle(Canvas c, Offset center, double r, Color color) =>
    c.drawCircle(center, r, Paint()..color = color);

Path polyPath(List<Offset> pts) {
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (final o in pts.skip(1)) {
    p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

/// Fills [rect] with a radial glow of [color] fading out by [radius].
void radialGlow(
  Canvas c,
  Rect rect,
  Offset center,
  double radius,
  Color color,
  double alpha, {
  double inner = 0,
}) {
  if (alpha <= 0) return;
  c.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.radial(
        center,
        radius,
        [withA(color, alpha), withA(color, 0)],
        [inner, 1],
      ),
  );
}

/// The mode's name flying in after a change, as every layout shows it.
void modeSplash(
  Canvas c,
  LayoutTimes times,
  String label,
  double x,
  double y,
  double size,
  Color color, {
  FontWeight weight = FontWeight.w600,
  double from = 40,
  double to = 12,
}) {
  final mt = times.modeT;
  if (!times.changed || mt < 0 || mt > 1.8) return;
  final al = mt < .22 ? mt / .22 : (mt > 1.2 ? (1.8 - mt) / .6 : 1.0);
  final sc = 1 + .28 * math.pow(1 - math.min(1, mt / .5), 3);
  c.save();
  c.translate(x, y);
  c.scale(sc.toDouble());
  drawText(
    c,
    label,
    0,
    0,
    size: size,
    weight: weight,
    color: withA(color, clampD(al, 0, 1)),
    align: TextAlign.center,
    spacing: lerpD(from, to, easeOut(math.min(1, mt / .7))),
    middle: true,
  );
  c.restore();
}

/// The big readout: the speed, or P, R or H when the scooter is parked, in
/// reverse or held on a slope.
String speedOrState(RideFrame f) {
  if (f.reverse) return 'R';
  if (f.hillHold) return 'H';
  if (f.parked && f.speed == 0) return 'P';
  return f.speed.round().toString();
}

/// The unit under the readout: empty when the readout is a letter, but with
/// the speed in reverse, where R has taken the number's place.
String unitFor(RideFrame f, String unit) => f.reverse
    ? '${f.speed.round()} $unit'
    : int.tryParse(speedOrState(f)) == null
    ? ''
    : unit;
