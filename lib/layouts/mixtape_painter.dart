import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Mixtape: a cassette. Its reels turn with the wheel, the sound bars and the
/// stripes keep a beat that quickens with speed, and the tape left on the
/// first reel is the charge left in the battery. A mode change swaps the
/// tape; reverse rewinds it. The speed stays on screen through every swap.
Pal _pal(
  int bg,
  int s1,
  int s2,
  int s3,
  int shell,
  int label,
  int lt,
  int card,
  int ink,
) => Pal({
  'bg': Color(0xFF000000 | bg),
  's1': Color(0xFF000000 | s1),
  's2': Color(0xFF000000 | s2),
  's3': Color(0xFF000000 | s3),
  'shell': Color(0xFF000000 | shell),
  'label': Color(0xFF000000 | label),
  'lt': Color(0xFF000000 | lt),
  'card': Color(0xFF000000 | card),
  'ink': Color(0xFF000000 | ink),
});

final _day = {
  RideMode.eco: _pal(
    0xB4E6CF,
    0xFF8A5C,
    0xFFF6DF,
    0x1F7A5C,
    0xFBF5E6, //
    0x1F7A5C,
    0xFFF6DF,
    0xFFF9EA,
    0x0F3D2E,
  ),
  RideMode.normal: _pal(
    0xF9B3CB,
    0xFFD44A,
    0xFFFFFF,
    0x2A4BD0,
    0x2A4BD0, //
    0xFFFFFF,
    0x1B2F86,
    0xFFFFFF,
    0x1B2F86,
  ),
  RideMode.sport: _pal(
    0xFF8566,
    0xFFC233,
    0xFFF0DC,
    0xA3180F,
    0x17171A, //
    0xFFE9CF,
    0x17171A,
    0xFFF0DC,
    0x2A0D08,
  ),
  RideMode.hyper: _pal(
    0xD6FF2F,
    0x18B9CC,
    0xFFFFFF,
    0xFF3F8E,
    0x2B2C33, //
    0x141417,
    0xD6FF2F,
    0x17171A,
    0xD6FF2F,
  ),
  RideMode.reverse: _pal(
    0xD8D2C4,
    0xFFB52E,
    0xF7F3E8,
    0x55524A,
    0x55524A, //
    0xFFB52E,
    0x2A2720,
    0xF7F3E8,
    0x2A2720,
  ),
};

final _night = {
  RideMode.eco: _pal(
    0x0C211A,
    0xD96A40,
    0xCFC6AD,
    0x1F7A5C,
    0x1F4336, //
    0x0C1E17,
    0xA9F2D2,
    0x132F26,
    0xC9F5E1,
  ),
  RideMode.normal: _pal(
    0x131C44,
    0xE0B536,
    0xE58AA8,
    0x2A4BD0,
    0x2340A8, //
    0x0D1430,
    0xFFD9E6,
    0x1A2555,
    0xFFE3EC,
  ),
  RideMode.sport: _pal(
    0x2B0706,
    0xE6951A,
    0xD9B48F,
    0x8C120E,
    0x1B1B1F, //
    0x3A0C09,
    0xFFCFAE,
    0x3F100C,
    0xFFDCC2,
  ),
  RideMode.hyper: _pal(
    0x0D0D10,
    0xD6FF2F,
    0x18D3E8,
    0xFF3F8E,
    0x2A2B33, //
    0x111209,
    0xD6FF2F,
    0x1A1B20,
    0xD6FF2F,
  ),
  RideMode.reverse: _pal(
    0x1F1C17,
    0xD9942A,
    0xB5AD9A,
    0x55524A,
    0x3A3831, //
    0x221D11,
    0xFFC766,
    0x2A2721,
    0xFFDCA0,
  ),
};

/// The trunk and Android Auto keys are cut from the same card.
({Color card, Color ink, Color accent}) mixtapeInk(RideMode mode, bool night) {
  final p = (night ? _night : _day)[mode]!;
  return (card: p.col('card'), ink: p.col('ink'), accent: p.col('s1'));
}

const _titles = {
  RideMode.eco: 'Eco mix',
  RideMode.normal: 'Normal mix',
  RideMode.sport: 'Sport mix',
  RideMode.hyper: 'Hyper mix',
  RideMode.reverse: 'Rewind',
};

class MixtapeArt extends LayoutArt {
  double _v = -1, _flow = 0, _reel = 0, _beat = 0;

  static const _cx = 640.0, _cy = 350.0;

  static Paint _fill(Color c) => Paint()..color = c;
  static Paint _line(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = w
    ..color = c;
  static RRect _rr(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final pals = n ? _night : _day, m = blendMode(pals, times);
    if (_v < 0) _v = f.speed;
    _v = lerpD(_v, f.speed, math.min(1, dt * 5));
    final v = _v, dir = f.reverse ? -1 : 1, sf = clampD(v / 108, 0, 1);
    _flow += dir * (.12 + v * .016) * dt;
    _reel += dir * math.min(6, v * .055) * dt;
    _beat += (v < .5 ? .25 : 1 + v * .02) * dt;
    final pulse = math.exp(-((_beat * 2) % 1) * 5) * clampD(v / 10, 0, 1);

    c.drawRect(Offset.zero & layoutSize, _fill(m.col('bg')));
    _stripes(c, m, sf);
    _bars(c, m, sf, pulse);

    // The old tape ejects downward while the next drops in from above.
    final boot = times.booting(1.1) ? times.bootT() + .28 : null;
    final mt = boot ?? (times.changed ? times.modeT : 9.0);
    final out = clampD(mt / .32, 0, 1), inn = clampD((mt - .28) / .55, 0, 1);
    void tape(RideMode mode, double dy, double turn) {
      c.save();
      c.translate(_cx, _cy + dy);
      c.rotate(turn);
      c.scale(1 + pulse * .01);
      _cassette(c, pals[mode]!, mode, f, n);
      c.restore();
    }

    if (boot == null && out < 1) {
      final e = out * out * out;
      tape(times.prevMode, e * 760, e * .25);
    }
    if (inn >= 1) {
      tape(times.mode, 0, 0);
    } else if (inn > 0) {
      tape(times.mode, (1 - easeBack(inn)) * -760, (1 - inn) * -.2);
    }

    _number(c, f, m, settled: inn >= 1, moving: mt < .84 && out > .05);
    _meters(c, f, m, pulse, n);
    turnSignal(
      c,
      SignalStyle.bars,
      const Offset(144, 580),
      -1,
      f.turnLeft,
      times.now,
      46,
    );
    turnSignal(
      c,
      SignalStyle.bars,
      const Offset(1124, 580),
      1,
      f.turnRight,
      times.now,
      46,
    );
  }

  /// The lock screen: the room behind the tape.
  void room(Canvas c, bool n, double dt, double rush) {
    final m = (n ? _night : _day)[RideMode.normal]!;
    _flow += (.1 + rush * .5) * dt;
    _reel += (.5 + rush * 3) * dt;
    _beat += (.5 + rush * 1.5) * dt;
    c.drawRect(Offset.zero & layoutSize, _fill(m.col('bg')));
    _stripes(c, m, .12 + rush * .2);
    _bars(c, m, .06 + rush * .2, 0);
  }

  /// The lock screen's tape at the origin, [words] on its label.
  void tape(Canvas c, bool n, String words, double wound) {
    _words = words;
    _cassette(
      c,
      (n ? _night : _day)[RideMode.normal]!,
      RideMode.normal,
      RideFrame(battery: (wound * 100).round(), batteryKnown: true),
      n,
    );
    _words = null;
  }

  String? _words;

  void _stripes(Canvas c, Pal m, double sf) {
    for (var i = 0; i < 3; i++) {
      final p = Path();
      for (var x = -20.0; x <= 1300; x += 20) {
        final y =
            322 +
            i * 34 +
            math.sin(x / 190 - _flow * 3.2) * (26 + 70 * sf) +
            math.sin(x / 83 - _flow * 5) * (4 + 20 * sf);
        x < 0 ? p.moveTo(x, y) : p.lineTo(x, y);
      }
      c.drawPath(p, _line(m.col('s${i + 1}'), 34)..strokeCap = StrokeCap.butt);
    }
  }

  void _bars(Canvas c, Pal m, double sf, double pulse) {
    const count = 40, w = 1280 / count;
    final low = Path(), mid = Path(), high = Path();
    for (var i = 0; i < count; i++) {
      final q =
          .3 +
          .7 *
              (math.sin(_beat * (2.3 + (i % 5) * .37) + i * 1.7) *
                      math.cos(i * .9 + _beat * 1.3))
                  .abs();
      final blocks = math.max(
        1,
        ((1 + sf * 15) * q * (1 + pulse * .25)).round(),
      );
      for (var k = 0; k < blocks; k++) {
        (k > 10 ? high : (k > 5 ? mid : low)).addRect(
          Rect.fromLTWH(i * w + 3, 752 - k * 15, w - 6, 11),
        );
      }
    }
    c.drawPath(low, _fill(m.col('s3')));
    c.drawPath(mid, _fill(m.col('s2')));
    c.drawPath(high, _fill(m.col('s1')));
  }

  void _cassette(Canvas c, Pal p, RideMode mode, RideFrame f, bool n) {
    final shell = p.col('shell'), label = p.col('label'), lt = p.col('lt');
    c.drawRRect(_rr(-364, -212, 740, 444, 28), _fill(const Color(0x4D000000)));
    c.drawRRect(
      _rr(-370, -222, 740, 444, 28),
      _fill(Color.lerp(shell, const Color(0xFF000000), .22)!),
    );
    c.drawRRect(_rr(-370, -222, 740, 436, 28), _fill(shell));
    c.drawRRect(
      _rr(-362, -214, 724, 420, 22),
      _line(withA(const Color(0xFFFFFFFF), n ? .14 : .3), 3),
    );
    for (final x in const [-346.0, 346.0]) {
      for (final y in const [-198.0, 194.0]) {
        c.drawCircle(Offset(x, y), 8, _fill(const Color(0x59000000)));
        c.drawLine(
          Offset(x - 4, y - 4),
          Offset(x + 4, y + 4),
          _line(const Color(0x99FFFFFF), 2),
        );
      }
    }
    c.drawRRect(_rr(-322, -192, 644, 264, 14), _fill(label));
    if (n) c.drawRRect(_rr(-321, -191, 642, 262, 13), _line(withA(lt, .35), 2));
    for (var i = 0; i < 3; i++) {
      c.drawRect(
        Rect.fromLTWH(-322, 26 + i * 13, 644, 13),
        _fill(p.col('s${i + 1}')),
      );
    }
    c.drawRect(const Rect.fromLTWH(-300, -134, 600, 2), _fill(withA(lt, .35)));
    capText(
      c,
      _words ?? _titles[mode]!,
      -300,
      -162,
      size: 34,
      color: lt,
      family: markerFont,
      align: TextAlign.left,
    );
    c.drawRRect(_rr(262, -183, 40, 40, 6), _fill(lt));
    capText(
      c,
      mode == RideMode.reverse ? 'B' : 'A',
      282,
      -163,
      size: 28,
      color: label,
      family: tapeFont,
    );

    // The window. Tape moves from the left reel to the right as charge goes.
    c.drawRRect(_rr(-250, 86, 500, 98, 49), _fill(const Color(0xFF0E0E10)));
    c.save();
    c.clipRRect(_rr(-244, 92, 488, 86, 43));
    final charge = f.batteryKnown ? f.battery / 100 : .5;
    for (final (x, q) in [(-150.0, charge), (150.0, 1 - charge)]) {
      final r = 44 + 66 * q;
      c.drawCircle(Offset(x, 135), r, _fill(const Color(0xFF5B3A26)));
      for (var k = 50.0; k < r; k += 9) {
        c.drawCircle(Offset(x, 135), k, _line(const Color(0xFF744D35), 2));
      }
    }
    c.drawPath(
      polyPath(const [
        Offset(-60, 86),
        Offset(-10, 86),
        Offset(-60, 190),
        Offset(-110, 190),
      ]),
      _fill(withA(const Color(0xFFFFFFFF), n ? .07 : .13)),
    );
    c.restore();
    final hub = n ? const Color(0xFFD9D3C2) : const Color(0xFFF4EFE2);
    for (final x in const [-150.0, 150.0]) {
      c.save();
      c.translate(x, 135);
      c.rotate(_reel * 2.6);
      c.drawCircle(Offset.zero, 37, _fill(hub));
      c.drawCircle(Offset.zero, 27, _fill(const Color(0xFF0E0E10)));
      for (var k = 0; k < 6; k++) {
        c.rotate(math.pi / 3);
        c.drawRect(const Rect.fromLTWH(14, -4.5, 15, 9), _fill(hub));
      }
      c.drawRect(const Rect.fromLTWH(29, -3, 7, 6), _fill(p.col('s1')));
      c.restore();
    }
    c.drawPath(
      polyPath(const [
        Offset(-236, 214),
        Offset(-212, 192),
        Offset(212, 192),
        Offset(236, 214),
      ]),
      _fill(const Color(0x33000000)),
    );
    for (final x in const [-150.0, -70.0, 70.0, 150.0]) {
      c.drawCircle(Offset(x, 203), 6, _fill(const Color(0x8C000000)));
    }
  }

  /// Drawn over the tapes and on its own plate while they change, so the
  /// speed is never off the screen.
  void _number(
    Canvas c,
    RideFrame f,
    Pal m, {
    required bool settled,
    required bool moving,
  }) {
    final s = speedOrState(f), size = s.length > 2 ? 160.0 : 176.0;
    const y = _cy - 54;
    if (moving && !settled) {
      final w = textWidth(s, size: size, family: tapeFont) + 56;
      c.drawRRect(_rr(_cx - w / 2, y - 82, w, 164, 18), _fill(m.col('label')));
    }
    capText(c, s, _cx, y, size: size, color: m.col('lt'), family: tapeFont);
    if (settled) {
      capText(
        c,
        f.reverse
            ? '${f.speed.round()} km/h'
            : f.hillHold
            ? 'Hold'
            : f.parked && f.speed == 0
            ? 'Parked'
            : 'km/h',
        874,
        y + 44,
        size: 27,
        color: withA(m.col('lt'), .85),
        family: tapeFont,
      );
    }
  }

  void _meters(Canvas c, RideFrame f, Pal m, double pulse, bool n) {
    final card = m.col('card'), ink = m.col('ink');
    const red = Color(0xFFE5392B);
    void plate(double x, double y, double h) {
      c.drawRRect(
        _rr(x + 4, y + 6, 176, h, 14),
        _fill(const Color(0x47000000)),
      );
      c.drawRRect(_rr(x, y, 176, h, 14), _fill(card));
      if (n) {
        c.drawRRect(
          _rr(x + 1, y + 1, 174, h - 2, 13),
          _line(withA(ink, .22), 1.6),
        );
      }
    }

    void meter(double x, double share, String a, String b, bool hot) {
      plate(x, 300, 122);
      final o = Offset(x + 88, 404);
      Offset on(double k, double r) {
        final q = -.82 * math.pi + .64 * math.pi * k;
        return o + Offset(math.cos(q) * r, math.sin(q) * r);
      }

      final marks = <(Offset, Offset)>[], warn = <(Offset, Offset)>[];
      for (var i = 0; i <= 12; i++) {
        (hot ? i > 9 : i < 3)
            ? warn.add((on(i / 12, 70), on(i / 12, i % 3 == 0 ? 84 : 78)))
            : marks.add((on(i / 12, 70), on(i / 12, i % 3 == 0 ? 84 : 78)));
      }
      strokeLines(c, marks, ink, 3);
      strokeLines(c, warn, red, 3.4);
      final k = clampD(share + (hot ? pulse * .04 : 0), 0, 1);
      c.drawLine(on(k, 54), on(k, 76), _line(m.col('s1'), 5));
      capText(c, a, o.dx, 383, size: 27, color: ink, family: tapeFont);
      capText(
        c,
        b,
        o.dx,
        407,
        size: 17,
        color: withA(ink, .8),
        family: tapeFont,
      );
    }

    void counter(double x, String a, String b) {
      plate(x, 440, 76);
      capText(c, a, x + 88, 467, size: 28, color: ink, family: tapeFont);
      capText(
        c,
        b,
        x + 88,
        497,
        size: 17,
        color: withA(ink, .8),
        family: tapeFont,
      );
    }

    meter(
      56,
      f.batteryKnown ? f.battery / 100 : 0,
      f.batteryKnown ? '${f.battery}%' : '--',
      'Battery',
      false,
    );
    counter(56, f.rangeKnown ? '${f.range} km' : '--', 'Range');
    meter(
      1036,
      f.powerFraction,
      '${f.powerKw < -.05 ? '−' : ''}${f.powerKw.abs().toStringAsFixed(1)} kW',
      f.regen ? 'Regen' : 'Power',
      true,
    );
    counter(1036, '${f.tripKm.toStringAsFixed(1)} km', 'Trip');
  }
}

/// The Normal colours, for the lock screen.
Pal mixtapePal(bool night) => (night ? _night : _day)[RideMode.normal]!;
