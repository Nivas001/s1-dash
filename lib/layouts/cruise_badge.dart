import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'dash_layout.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';

/// Tells the rider cruise is holding the speed: a green plate with the speed
/// it was set at, in the open space nearest each layout's number. Every full
/// layout gets it from [LayoutHost], so none can be without it. The colour
/// and the word are the same everywhere; the place, letters and corners are
/// the layout's own.
class CruisePlate {
  const CruisePlate(
    this.at, {
    this.font = headingFont,
    this.size = 23,
    this.corner = 21,
  });
  final Offset at;
  final String font;
  final double size, corner;
}

CruisePlate cruisePlateOf(DashLayout l) => switch (l) {
  DashLayout.standard ||
  DashLayout.ember => const CruisePlate(Offset(640, 262)),
  DashLayout.pulse => const CruisePlate(Offset(640, 522)),
  DashLayout.blades => const CruisePlate(Offset(640, 180), size: 20, corner: 6),
  DashLayout.ribbon => const CruisePlate(Offset(640, 596)),
  DashLayout.warp => const CruisePlate(Offset(640, 434), size: 20),
  DashLayout.terrain => const CruisePlate(Offset(218, 402), corner: 6),
  DashLayout.dragon => const CruisePlate(Offset(640, 590)),
  DashLayout.mixtape => const CruisePlate(
    Offset(738, 190),
    font: tapeFont,
    corner: 10,
  ),
  DashLayout.roar => const CruisePlate(
    Offset(144, 268),
    font: roarFont,
    size: 20,
    corner: 4,
  ),
  DashLayout.departures => const CruisePlate(
    Offset(640, 135),
    font: boardFont,
    size: 27,
    corner: 6,
  ),
  DashLayout.turbo => const CruisePlate(
    Offset(640, 438),
    font: pixelFont,
    size: 17,
    corner: 0,
  ),
  DashLayout.wave => const CruisePlate(
    Offset(640, 480),
    font: waveFont,
    size: 24,
  ),
  DashLayout.hole => const CruisePlate(
    Offset(640, 586),
    font: boardFont,
    size: 23,
    corner: 20,
  ),
  DashLayout.truck => const CruisePlate(
    Offset(640, 586),
    font: truckFont,
    size: 20,
    corner: 12,
  ),
  DashLayout.pinball => const CruisePlate(
    Offset(640, 522),
    font: roarFont,
    size: 20,
    corner: 14,
  ),
  DashLayout.other => const CruisePlate(Offset(640, 590), size: 23, corner: 20),
  DashLayout.duck => const CruisePlate(
    Offset(640, 508),
    font: waveFont,
    size: 20,
    corner: 12,
  ),
};

String cruiseWords(RideFrame f) =>
    f.cruiseSet > 0 ? 'CRUISE ${f.cruiseSet}' : 'CRUISE ON';

const _green = Color(0xFF0B8A43),
    _light = Color(0xFF7CFFB0),
    _white = Color(0xFFFFFFFF);

/// [since] is seconds since cruise took hold.
void drawCruiseBadge(
  Canvas c,
  DashLayout layout,
  RideFrame f,
  double now,
  double since,
) {
  if (!f.cruise) return;
  final p = cruisePlateOf(layout), words = cruiseWords(f);
  final h = p.size * 1.75, dial = p.size * .62;
  final tw = textWidth(
    words,
    size: p.size,
    family: p.font,
    weight: FontWeight.w700,
    spacing: .5,
  );
  final w = tw + dial * 2 + p.size * 1.5;
  final pop = easeBack(clampD(since / .35, 0, 1));
  c.save();
  c.translate(p.at.dx, p.at.dy);
  c.scale(lerpD(.7, 1, pop));
  final plate = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: w, height: h),
    Radius.circular(math.min(p.corner, h / 2)),
  );
  // A ring goes out once, as it takes hold.
  if (since < .9) {
    final u = clampD(since / .9, 0, 1);
    c.drawRRect(
      plate.inflate(26 * easeOut(u)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * (1 - u) + .5
        ..color = withA(_light, 1 - u),
    );
  }
  c.drawRRect(
    plate.shift(const Offset(0, 4)),
    Paint()..color = const Color(0x40000000),
  );
  c.drawRRect(plate, Paint()..color = _green);
  c.drawRRect(
    plate.deflate(1.5),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = _white,
  );
  // The usual cruise sign: a dial with its needle held on a mark.
  final d = Offset(-w / 2 + p.size * .55 + dial, dial * .22);
  c.drawArc(
    Rect.fromCircle(center: d, radius: dial * .92),
    math.pi * .9,
    math.pi * 1.2,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = _white,
  );
  final a = -math.pi * .3 + .05 * math.sin(now * 5);
  c.drawLine(
    d,
    d + Offset(math.cos(a), math.sin(a)) * dial * .72,
    Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = _light,
  );
  c.drawCircle(d, 3.2, Paint()..color = _white);
  capText(
    c,
    words,
    d.dx + dial + p.size * .4,
    0,
    size: p.size,
    color: _white,
    family: p.font,
    align: TextAlign.left,
    weight: FontWeight.w700,
    spacing: .5,
  );
  c.restore();
}

/// Lays the badge over a layout, scaled to the widget as the layout is.
class CruisePainter extends CustomPainter {
  CruisePainter(this.layout, this.frame, this.now, this.since);
  final DashLayout layout;
  final RideFrame frame;
  final double now, since;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / layoutSize.width,
      size.height / layoutSize.height,
    );
    drawCruiseBadge(canvas, layout, frame, now, since);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CruisePainter old) => true;
}
