import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'layout_kit.dart';

/// Every layout's own turn signal. They all keep to the same rules, so any of
/// them reads at a glance: green, pointing the way, flashing at one rate, and
/// ending in a solid arrowhead. Only how the arrow arrives differs.
enum SignalStyle {
  /// Ember: chevrons that catch fire one after another, throwing sparks.
  flame,

  /// Pulse: dots that swell in a wave until they make an arrow.
  dots,

  /// RS Blades: glass blades that swing in, the last one an arrowhead.
  blades,

  /// Ribbon: strands of light that run together into a point.
  strands,

  /// Warp: star streaks that stop dead as an arrowhead.
  streaks,

  /// Terrain: ridgelines that roll outward.
  ridges,

  /// Dragon Gate: an arrow that swims, its tail fin sweeping behind it.
  fish,

  /// Mixtape: level bars that jump into a fast-forward sign.
  bars,

  /// Roar: three claw marks torn across, then the point.
  claws,

  /// Departures: flaps that turn over one by one.
  flaps,

  /// Turbo: big pixels that fill in column by column.
  pixels,

  /// Big Wave: an arrow that fills with water and throws spray.
  water,

  /// Black Hole: shells of light thrown off the hole, a comet riding ahead.
  comet,

  /// Horn OK: a painter's arrow whose leaves open along the stem.
  petals,

  /// Multiball: a lane of lamps lights up and a chrome ball shoots along it.
  lane,

  /// Other Side: fireflies stream in and settle into an arrow.
  fireflies,

  /// Duck Dash: a needle runs round and sews an arrow on.
  needle,
}

const signalGreen = Color(0xFF1FCB5B),
    _deep = Color(0xFF07602C),
    _bright = Color(0xFFB9FFD0),
    _white = Color(0xFFFFFFFF);

/// Lit for the first [_lit] of each beat, as the rest of the dash flashes.
const _rate = 1.6, _lit = .62;

bool signalLit(double t) => (t * _rate) % 1 < _lit;

/// Draws [style] centred on [at], [size] tall, pointing [dir] (-1 left, 1
/// right). Nothing when [on] is false, or only the faint outline [dim].
void turnSignal(
  Canvas c,
  SignalStyle style,
  Offset at,
  int dir,
  bool on,
  double t,
  double size, {
  Color? dim,
}) {
  final ph = (t * _rate) % 1;
  final lit = on && ph < _lit;
  // A flap board never vanishes: between flashes its cards are blank.
  if (on && !lit && style == SignalStyle.flaps) {
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(dir * size, size);
    _flaps(c, 0);
    c.restore();
    return;
  }
  if (!lit && dim == null) return;
  c.save();
  c.translate(at.dx, at.dy);
  c.scale(dir * size, size);
  if (!lit) {
    c.drawPath(_arrow, _line(dim!, math.max(.045, 1.3 / size)));
  } else {
    // 0 to 1 over the lit part: the arrow has arrived by .45 and holds.
    final p = ph / _lit;
    c.drawCircle(
      Offset.zero,
      1.05,
      Paint()
        ..color = withA(signalGreen, .3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .32),
    );
    switch (style) {
      case SignalStyle.flame:
        _flame(c, p, t);
      case SignalStyle.dots:
        _dots(c, p);
      case SignalStyle.blades:
        _blades(c, p);
      case SignalStyle.strands:
        _strands(c, p, t);
      case SignalStyle.streaks:
        _streaks(c, p);
      case SignalStyle.ridges:
        _ridges(c, p);
      case SignalStyle.fish:
        _fish(c, p, t);
      case SignalStyle.bars:
        _bars(c, p, t);
      case SignalStyle.claws:
        _claws(c, p);
      case SignalStyle.flaps:
        _flaps(c, p);
      case SignalStyle.pixels:
        _pixels(c, p);
      case SignalStyle.water:
        _water(c, p, t);
      case SignalStyle.comet:
        _comet(c, p);
      case SignalStyle.petals:
        _petals(c, p);
      case SignalStyle.lane:
        _lane(c, p);
      case SignalStyle.fireflies:
        _fireflies(c, p);
      case SignalStyle.needle:
        _needle(c, p);
    }
  }
  c.restore();
}

// ---- Pieces. One unit is the signal's height; everything points right.

final _arrow = _poly(const [
  (.68, 0),
  (.06, -.52),
  (.06, -.21),
  (-.62, -.21),
  (-.62, .21),
  (.06, .21),
  (.06, .52),
]);

Path _poly(List<(double, double)> pts) =>
    polyPath([for (final (x, y) in pts) Offset(x, y)]);

Path _chevron(double x, double h, double w) => _poly([
  (x, -h),
  (x + w, -h),
  (x + w + h * .8, 0),
  (x + w, h),
  (x, h),
  (x + h * .8, 0),
]);

Paint _fill(Color c) => Paint()..color = c;
Paint _line(Color c, double w) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round
  ..strokeWidth = w
  ..color = c;

/// Eased 0..1 as [p] runs from [a] to [b].
double _in(double p, double a, double b) =>
    easeOut(clampD((p - a) / (b - a), 0, 1));

void _solid(Canvas c, Path p, [double a = 1]) {
  c.drawPath(p, _line(withA(_deep, a), .13));
  c.drawPath(p, _fill(withA(signalGreen, a)));
}

void _flame(Canvas c, double p, double t) {
  for (var i = 0; i < 3; i++) {
    final k = _in(p, i * .13, i * .13 + .2);
    if (k <= 0) continue;
    final x = -.72 + i * .4, h = .5 * k, f = .05 * math.sin(t * 34 + i * 2);
    // Tongues of flame lean back off each chevron.
    final body = Path()
      ..moveTo(x + .2 + h * .8, 0)
      ..quadraticBezierTo(x + .16, -h * .5, x + .06, -h)
      ..quadraticBezierTo(x - .02, -h * .72, x - .22 - f, -h * .78)
      ..quadraticBezierTo(x + .02, -h * .4, x - .14 + f, -.12)
      ..quadraticBezierTo(x + .06, 0, x - .14 - f, .12)
      ..quadraticBezierTo(x + .02, h * .4, x - .22 + f, h * .78)
      ..quadraticBezierTo(x - .02, h * .72, x + .06, h)
      ..quadraticBezierTo(x + .16, h * .5, x + .2 + h * .8, 0)
      ..close();
    _solid(c, body, .5 + i * .25);
    c.drawPath(
      _poly([
        (x + .2 + h * .5, 0),
        (x + .08, -h * .45),
        (x + .12, 0),
        (x + .08, h * .45),
      ]),
      _fill(withA(const Color(0xFFFFE27A), k)),
    );
  }
  for (var i = 0; i < 7; i++) {
    final u = (p * 1.3 + i * .37) % 1;
    c.drawCircle(
      Offset(-.3 - u * .9, math.sin(i * 2.4) * .5 - u * .25),
      .05 * (1 - u),
      _fill(withA(const Color(0xFFFFC24A), 1 - u)),
    );
  }
}

const _dotRows = [
  (-.62, [-.12, .12]),
  (-.38, [-.12, .12]),
  (-.14, [-.12, .12]),
  (.1, [-.48, -.24, 0.0, .24, .48]),
  (.32, [-.3, -.08, .14, .3]),
  (.52, [-.12, .12]),
  (.7, [0.0]),
];

void _dots(Canvas c, double p) {
  for (var i = 0; i < _dotRows.length; i++) {
    final (x, ys) = _dotRows[i];
    final since = (p - i * .06) / .22, k = clampD(since, 0, 1);
    final pop = since > 0 && since < 2
        ? math.sin(clampD(since / 2, 0, 1) * math.pi)
        : 0.0;
    for (final y in ys) {
      c.drawCircle(Offset(x, y), .05 + .055 * k + .05 * pop, _fill(_deep));
      c.drawCircle(
        Offset(x, y),
        .03 + .055 * k + .05 * pop,
        _fill(Color.lerp(signalGreen, _bright, pop * .8)!),
      );
    }
  }
}

void _blades(Canvas c, double p) {
  for (var i = 0; i < 4; i++) {
    final k = _in(p, i * .09, i * .09 + .22);
    if (k <= 0) continue;
    final x = -.78 + i * .27, h = .2 + i * .075;
    c.save();
    c.translate(x, 0);
    c.scale(math.max(.02, k), 1);
    final blade = i < 3
        ? _poly([
            (0, -h),
            (.17, -h),
            (.17 + h * .5, 0),
            (.17, h),
            (0, h),
            (h * .5, 0),
          ])
        : _poly([(.02, -.54), (.72, 0), (.02, .54), (.3, 0)]);
    _solid(c, blade, .45 + i * .18);
    // The glint that runs down each blade as it lands.
    c.drawPath(
      i < 3
          ? _poly([
              (.02, -h + .02),
              (.1, -h + .02),
              (.1 + h * .5, 0),
              (.02 + h * .5, 0),
            ])
          : _poly([(.09, -.45), (.66, 0), (.32, 0)]),
      _fill(withA(_white, .15 + .55 * (1 - _in(p, i * .09 + .1, .8)))),
    );
    c.restore();
  }
}

void _strands(Canvas c, double p, double t) {
  final k = _in(p, 0, .42);
  for (var i = -2; i <= 2; i++) {
    final path = Path()..moveTo(-.95, i * .23);
    for (var s = 1; s <= 14; s++) {
      final u = s / 14;
      if (u > k) break;
      path.lineTo(
        -.95 + 1.15 * u,
        i * .23 * (1 - u * u) + .05 * math.sin(u * 7 + t * 9 + i) * (1 - u),
      );
    }
    c.drawPath(path, _line(_deep, .13));
    c.drawPath(path, _line(i.isEven ? signalGreen : _bright, .06));
  }
  final h = _in(p, .26, .5);
  if (h > 0) {
    _solid(
      c,
      _poly([(.12, -.5 * h), (.12 + .62 * h, 0), (.12, .5 * h), (.26, 0)]),
    );
  }
}

void _streaks(Canvas c, double p) {
  final k = _in(p, 0, .34);
  for (var i = 0; i < 9; i++) {
    final y = -.5 + i * .125, tip = .62 - y.abs() * 1.12;
    final x1 = lerpD(-1.5, tip, k), len = lerpD(1.1, .62 + (i * 7 % 4) * .1, k);
    c.drawLine(Offset(x1 - len, y), Offset(x1, y), _line(_deep, .125));
    c.drawLine(
      Offset(x1 - len, y),
      Offset(x1, y),
      _line(Color.lerp(_white, signalGreen, k)!, .075),
    );
  }
  final flash = 1 - _in(p, .3, .7);
  if (p > .28 && flash > 0) {
    c.drawPath(
      _chevron(.02 + .25 * (1 - flash), .56, .06),
      _line(withA(_bright, flash), .05),
    );
  }
}

void _ridges(Canvas c, double p) {
  for (var i = 0; i < 4; i++) {
    final k = _in(p, i * .1, i * .1 + .24);
    if (k <= 0) continue;
    final x = -.86 + i * .31 + .1 * k, h = .3 + i * .075;
    final path = Path();
    for (var s = 0; s <= 16; s++) {
      final y = -h + 2 * h * s / 16;
      // A rough line, as the layout's hills are drawn.
      final px =
          x + (h - y.abs()) * .95 * k + .035 * math.sin(s * 2.3 + i * 1.7);
      s == 0 ? path.moveTo(px, y) : path.lineTo(px, y);
    }
    c.drawPath(path, _line(_deep, .19));
    c.drawPath(path, _line(withA(signalGreen, .55 + .15 * i), .115));
  }
}

void _fish(Canvas c, double p, double t) {
  final k = _in(p, 0, .4), swim = math.sin(t * 13);
  c.translate(lerpD(-.45, 0, k), 0);
  double bend(double x) =>
      x > .1 ? 0 : .16 * math.sin(t * 13 + x * 4) * (.1 - x);
  // The tail: two long fins that sweep.
  final tail = Path()
    ..moveTo(-.42, bend(-.42))
    ..quadraticBezierTo(-.7, -.1 + swim * .1, -1.02, -.4 + swim * .16)
    ..quadraticBezierTo(-.86, 0, -1.02, .36 + swim * .16)
    ..quadraticBezierTo(-.7, .1 + swim * .1, -.42, bend(-.42))
    ..close();
  _solid(c, tail, .8);
  final body = Path()..moveTo(.72, 0);
  body
    ..quadraticBezierTo(.42, -.34, .04, -.52)
    ..quadraticBezierTo(.12, -.3, .02, -.2)
    ..quadraticBezierTo(-.2, -.18 + bend(-.2), -.5, bend(-.5) - .05)
    ..lineTo(-.5, bend(-.5) + .05)
    ..quadraticBezierTo(-.2, .18 + bend(-.2), .02, .2)
    ..quadraticBezierTo(.12, .3, .04, .52)
    ..quadraticBezierTo(.42, .34, .72, 0)
    ..close();
  _solid(c, body);
  for (var i = 0; i < 3; i++) {
    c.drawArc(
      Rect.fromCircle(
        center: Offset(.2 - i * .19, bend(.2 - i * .19)),
        radius: .11,
      ),
      -math.pi / 2,
      math.pi,
      false,
      _line(withA(_bright, .85), .035),
    );
  }
  c.drawCircle(const Offset(.46, -.1), .05, _fill(_white));
}

void _bars(Canvas c, double p, double t) {
  for (var i = 0; i < 4; i++) {
    final full = .16 + i * .075;
    final jump =
        (.5 + .5 * math.sin(t * 22 + i * 1.9)) * .2 * (1 - _in(p, .3, .75));
    final h = (full + jump) * _in(p, i * .05, i * .05 + .16),
        x = -.98 + i * .185;
    if (h <= .01) continue;
    final r = RRect.fromLTRBR(x, -h, x + .125, h, const Radius.circular(.03));
    c.drawRRect(r, _line(_deep, .07));
    c.drawRRect(r, _fill(signalGreen));
    c.drawRect(Rect.fromLTRB(x, -h, x + .125, -h + .06), _fill(_bright));
  }
  for (var i = 0; i < 2; i++) {
    final k = _in(p, .2 + i * .1, .42 + i * .1);
    if (k <= 0) continue;
    _solid(
      c,
      _poly([
        (-.2 + i * .44, -.5 * k),
        (-.2 + i * .44 + .48 * k, 0),
        (-.2 + i * .44, .5 * k),
      ]),
    );
  }
}

void _claws(Canvas c, double p) {
  for (var i = 0; i < 3; i++) {
    final k = _in(p, i * .06, i * .06 + .2);
    if (k <= 0) continue;
    final y = -.34 + i * .34,
        x0 = -.95 + (i - 1).abs() * .12,
        x1 = lerpD(x0, .22, k);
    final cut = Path()
      ..moveTo(x0, y + .05)
      ..quadraticBezierTo((x0 + x1) / 2, y - .16, x1, y * .6)
      ..quadraticBezierTo((x0 + x1) / 2, y + .1, x0, y + .05)
      ..close();
    _solid(c, cut);
  }
  final h = _in(p, .2, .4);
  if (h > 0) {
    _solid(
      c,
      _poly([
        (.04, -.56 * h),
        (.78 * h, 0),
        (.04, .56 * h),
        (.24, .1),
        (.14, 0),
        (.24, -.1),
      ]),
    );
    c.drawPath(
      _poly([(.16, -.38 * h), (.66 * h, 0), (.3, -.05)]),
      _fill(withA(_bright, .75)),
    );
  }
}

void _flaps(Canvas c, double p) {
  for (var i = 0; i < 3; i++) {
    final x = -.94 + i * .64, k = clampD((p - i * .12) / .2, 0, 1);
    final card = RRect.fromLTRBR(
      x,
      -.52,
      x + .58,
      .52,
      const Radius.circular(.07),
    );
    c.drawRRect(card, _fill(const Color(0xFF15110D)));
    void face(double a) {
      c.drawRRect(
        card.deflate(.03),
        _fill(Color.lerp(const Color(0xFF2B231C), signalGreen, a)!),
      );
      if (a > 0) c.drawPath(_chevron(x + .1, .32, .12), _fill(_white));
    }

    // Top half shows the new card at once; the flap falls over the old.
    c.save();
    c.clipRect(Rect.fromLTRB(x, -.52, x + .58, 0));
    face(k > 0 ? 1 : 0);
    c.restore();
    c.save();
    c.clipRect(Rect.fromLTRB(x, 0, x + .58, .52));
    face(k >= 1 ? 1 : 0);
    c.restore();
    if (k > 0 && k < 1) {
      final fall = math.cos(k * math.pi);
      c.save();
      c.scale(1, fall.abs());
      c.clipRect(
        fall > 0
            ? Rect.fromLTRB(x, -.52, x + .58, 0)
            : Rect.fromLTRB(x, 0, x + .58, .52),
      );
      face(fall > 0 ? 0 : 1);
      c.drawRect(
        Rect.fromLTRB(x, -.52, x + .58, .52),
        _fill(withA(const Color(0xFF000000), .35 * (1 - fall.abs()))),
      );
      c.restore();
    }
    c.drawLine(
      Offset(x, 0),
      Offset(x + .58, 0),
      _line(const Color(0xFF15110D), .035),
    );
  }
}

const _pixelRows = [
  '....#.....',
  '....##....',
  '....###...',
  '########..',
  '#########.',
  '########..',
  '....###...',
  '....##....',
  '....#.....',
];

void _pixels(Canvas c, double p) {
  const s = .135;
  final cols = (p * 26).floor();
  for (final (e, col) in [(.05, const Color(0xFF05331A)), (0.0, signalGreen)]) {
    for (var y = 0; y < _pixelRows.length; y++) {
      for (var x = 0; x < 10 && x <= cols; x++) {
        if (_pixelRows[y][x] != '#') continue;
        // The newest column is white, and a bright one runs on after it.
        final hot = e == 0 && (x == cols || x == cols - 12);
        c.drawRect(
          Rect.fromLTWH(
            (x - 4.6) * s - e,
            (y - 4.5) * s - e,
            s + e * 2,
            s + e * 2,
          ),
          Paint()
            ..isAntiAlias = false
            ..color = hot
                ? _white
                : e == 0 && y < 4
                ? const Color(0xFF56F08A)
                : col,
        );
      }
    }
  }
}

void _water(Canvas c, double p, double t) {
  c.drawPath(_arrow, _line(_deep, .17));
  c.drawPath(_arrow, _fill(const Color(0xFFEFFFF4)));
  c.save();
  c.clipPath(_arrow);
  final x = lerpD(-.8, .95, _in(p, 0, .5));
  final wave = Path()..moveTo(-.9, -.7);
  for (var i = 0; i <= 12; i++) {
    final y = -.7 + 1.4 * i / 12;
    wave.lineTo(x + .09 * math.sin(y * 9 + t * 16), y);
  }
  wave
    ..lineTo(-.9, .7)
    ..close();
  c.drawPath(wave, _fill(signalGreen));
  for (var i = 0; i < 2; i++) {
    final crest = Path();
    for (var s = 0; s <= 14; s++) {
      final u = -.7 + s * .1,
          y = -.08 + i * .16 + .045 * math.sin(u * 11 - t * 14 + i * 2);
      s == 0 ? crest.moveTo(u, y) : crest.lineTo(u, y);
    }
    c.drawPath(crest, _line(withA(_white, .75), .045));
  }
  c.restore();
  final u = clampD((p - .3) / .6, 0, 1);
  if (u > 0 && u < 1) {
    for (var i = 0; i < 6; i++) {
      final a = -1.1 + i * .44;
      c.drawCircle(
        Offset(.62 + math.cos(a) * .5 * u, math.sin(a) * .62 * u + .3 * u * u),
        .07 * (1 - u) + .02,
        _fill(withA(i.isEven ? _white : signalGreen, 1 - u * u)),
      );
    }
  }
}

// ---- The five themes added in the 0.4.1 layouts.

void _comet(Canvas c, double p) {
  for (var i = 0; i < 3; i++) {
    final k = _in(p, i * .1, i * .1 + .25);
    if (k <= 0) continue;
    final r = .34 + i * .1, x = -1.05 + i * .3 + .16 * k;
    for (final (w, col) in [
      (.2, _deep),
      (.12, i == 2 ? signalGreen : _bright),
    ]) {
      c.drawArc(
        Rect.fromCenter(center: Offset(x, 0), width: r * 1.1, height: r * 2.7),
        -1.15,
        2.3,
        false,
        _line(withA(col, k * (.45 + i * .25)), w),
      );
    }
  }
  final h = _in(p, .12, .4), x = lerpD(-.7, .12, h);
  _solid(
    c,
    _poly([(x + .6, 0), (x - .02, -.5 * h), (x + .14, 0), (x - .02, .5 * h)]),
  );
  c.drawCircle(Offset(x + .2, 0), .1 * h, _fill(_white));
}

void _petals(Canvas c, double p) {
  c.drawLine(const Offset(-.78, 0), const Offset(.2, 0), _line(_deep, .12));
  for (var i = 0; i < 4; i++) {
    final k = _in(p, i * .08, i * .08 + .2);
    if (k <= 0) continue;
    for (final e in [-1, 1]) {
      c.save();
      c.translate(-.72 + i * .24, 0);
      c.rotate(e * .75);
      c.scale(math.max(.02, k), math.max(.02, k));
      final leaf = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(.16, -.15, .42, 0)
        ..quadraticBezierTo(.16, .15, 0, 0)
        ..close();
      c.drawPath(leaf, _fill(signalGreen));
      c.drawPath(leaf, _line(_deep, .05));
      c.restore();
    }
  }
  final h = _in(p, .26, .5);
  if (h > 0) {
    _solid(c, _poly([(.86, 0), (.16, -.6 * h), (.32, 0), (.16, .6 * h)]));
    for (final e in [-.3, 0.0, .3]) {
      c.drawCircle(
        Offset(.5 - e.abs() * .55, e * h * .8),
        .055 * h,
        _fill(const Color(0xFFFFD22E)),
      );
    }
  }
}

const _lanePins = [
  (-.8, 0.0),
  (-.54, 0.0),
  (-.28, 0.0),
  (-.02, 0.0),
  (.24, 0.0),
  (.36, -.33),
  (.36, .33),
  (.5, 0.0),
  (.56, -.16),
  (.56, .16),
  (.76, 0.0),
];

void _lane(Canvas c, double p) {
  c.drawPath(
    _poly([
      (.98, 0),
      (.24, -.62),
      (.24, -.3),
      (-.98, -.3),
      (-.98, .3),
      (.24, .3),
      (.24, .62),
    ]),
    _fill(const Color(0xFF20242C)),
  );
  c.drawPath(
    _poly([
      (.98, 0),
      (.24, -.62),
      (.24, -.3),
      (-.98, -.3),
      (-.98, .3),
      (.24, .3),
      (.24, .62),
    ]),
    _line(const Color(0xFFDFE4EC), .06),
  );
  final q = lerpD(-1.1, 1.3, p);
  for (final (x, y) in _lanePins) {
    final on = x < q;
    c.drawCircle(
      Offset(x, y),
      .105,
      _fill(on ? signalGreen : const Color(0xFF0C3A20)),
    );
    if (on) {
      c.drawCircle(
        Offset(x - .03, y - .035),
        .04,
        _fill(const Color(0xFFEAFFF0)),
      );
    }
  }
  if (q < .9) {
    c.drawCircle(Offset(q, 0), .17, _fill(const Color(0xFFC8CED8)));
    c.drawCircle(Offset(q - .05, -.05), .07, _fill(_white));
  }
}

void _fireflies(Canvas c, double p) {
  final k = _in(p, 0, .42);
  const n = 26;
  for (var i = 0; i < n; i++) {
    final a = i / n * 6.999, j = a.floor(), u = a - j;
    final pa = _arrowPts[j % 7], pb = _arrowPts[(j + 1) % 7];
    final hx = lerpD(pa.$1, pb.$1, u), hy = lerpD(pa.$2, pb.$2, u);
    final x = lerpD(-1.3 - (i * 7 % 5) * .12, hx, k),
        y = lerpD(math.sin(i * 2.3) * .75, hy, k);
    c.drawCircle(Offset(x, y), .085, _fill(_deep));
    c.drawCircle(
      Offset(x, y),
      .055,
      _fill(i.isEven ? signalGreen : const Color(0xFFEAFFF0)),
    );
  }
  if (k > .7) {
    c.drawPath(_arrow, _fill(withA(signalGreen, (k - .7) / .3)));
    c.drawPath(_arrow, _line(withA(_bright, (k - .7) / .3), .05));
  }
}

const _arrowPts = [
  (.68, 0.0),
  (.06, -.52),
  (.06, -.21),
  (-.62, -.21),
  (-.62, .21),
  (.06, .21),
  (.06, .52),
];

void _needle(Canvas c, double p) {
  final per = <double>[0];
  for (var i = 0; i < 7; i++) {
    final a = _arrowPts[i], b = _arrowPts[(i + 1) % 7];
    per.add(per[i] + (Offset(b.$1, b.$2) - Offset(a.$1, a.$2)).distance);
  }
  final k = clampD(p / .55, 0, 1), len = k * per[7];
  var i = 0;
  while (i < 6 && per[i + 1] < len) {
    i++;
  }
  final u = (len - per[i]) / (per[i + 1] - per[i]);
  final a = _arrowPts[i], b = _arrowPts[(i + 1) % 7];
  final nx = lerpD(a.$1, b.$1, u), ny = lerpD(a.$2, b.$2, u);
  final pop = _in(p, .4, .62);
  if (pop > 0) {
    c.save();
    c.scale(lerpD(.6, 1.1, pop), lerpD(.6, 1.1, pop));
    _solid(c, _arrow);
    c.restore();
  }
  final stitched = Path()..moveTo(_arrowPts[0].$1, _arrowPts[0].$2);
  for (var j = 1; j <= i; j++) {
    stitched.lineTo(_arrowPts[j].$1, _arrowPts[j].$2);
  }
  stitched.lineTo(nx, ny);
  c.drawPath(_dash(stitched, .11, .08), _line(pop > .5 ? _white : _deep, .07));
  if (k < 1) {
    final h = math.atan2(b.$2 - a.$2, b.$1 - a.$1);
    c.save();
    c.translate(nx, ny);
    c.rotate(h);
    c.drawLine(
      const Offset(-.05, 0),
      const Offset(.34, 0),
      _line(const Color(0xFFEEF2F8), .07),
    );
    c.restore();
  }
}

/// A dashed copy of [src] (dash [on], gap [off]).
Path _dash(Path src, double on, double off) {
  final out = Path();
  for (final metric in src.computeMetrics()) {
    var d = 0.0;
    while (d < metric.length) {
      out.addPath(
        metric.extractPath(d, math.min(d + on, metric.length)),
        Offset.zero,
      );
      d += on + off;
    }
  }
  return out;
}
