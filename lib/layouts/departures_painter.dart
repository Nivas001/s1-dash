import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'layout_batch.dart';
import 'layout_kit.dart';
import 'ride_frame.dart';
import 'turn_signals.dart';

/// Departures: a railway split-flap board. The speed clacks over on giant
/// flaps, and the wall behind is over fifteen hundred small ones painting a
/// landscape that rolls by, with a little train that never stops.
const _keys = 'case flap ink acc bar';

final _day = {
  RideMode.eco: hexPal(_keys, '14291c 1c3726 fbffe8 b8e04a dcefc0'),
  RideMode.normal: hexPal(_keys, '3a1a10 4c2416 fff3d6 ffb63c ffe3b4'),
  RideMode.sport: hexPal(_keys, '2a0709 3d0c0e fff0e0 ff7a2c ffc9a4'),
  RideMode.hyper: hexPal(_keys, '1a0a34 280f4e ffffff ff5cb8 e2ccff'),
  RideMode.reverse: hexPal(_keys, '262421 34312d fffaee e8b45c ece4d2'),
};
final _night = {
  RideMode.eco: hexPal(_keys, '08140d 12241a e8f2d2 b8e04a 08140d'),
  RideMode.normal: hexPal(_keys, '1c0c0a 2e1512 f8e4c0 ffa928 1c0c0a'),
  RideMode.sport: hexPal(_keys, '140304 280809 ffe0cc ff6a24 140304'),
  RideMode.hyper: hexPal(_keys, '0a0418 190a34 ffffff ff5cb8 0a0418'),
  RideMode.reverse: hexPal(_keys, '131210 232120 f0e8d8 e8b45c 131210'),
};

/// The wall's paints: 0-2 sky from the top, 3 sun, 4 far, 5 middle, 6 near,
/// 7 dark detail, 8 train, 9 light.
List<int> _paints(String s) => [
  for (final h in s.split(' ')) 0xFF000000 | int.parse(h, radix: 16),
];
final _wallDay = {
  RideMode.eco: _paints(
    '8ed0a8 c4e6b4 f4f4cc ffd34a a6d27a 6cb45a 3f8f4a 1f5c34 e8502c fff3c0',
  ),
  RideMode.normal: _paints(
    'ff9a52 ffbe6a ffe09a fff4c4 e8894a c8603a 8c3a2c 5a2018 b02a24 fff0b8',
  ),
  RideMode.sport: _paints(
    'c8281c e84a22 ff8434 ffe27a b03420 8c2218 5e1414 3a0c0e ffd23c fff0c0',
  ),
  RideMode.hyper: _paints(
    '32107c 6a1cae d23ca4 ffe27a 5a1a94 3a1074 220850 140438 28e0f0 ffd84a',
  ),
  RideMode.reverse: _paints(
    'c4bca8 d8d0bc ece6d4 fffaf0 b4ab96 968c78 726a5a 4c463c c07a2c fff3d0',
  ),
};
final _wallNight = {
  RideMode.eco: _paints(
    '0c2a26 154038 24584a f0e8b0 1f5a3e 18482f 113a24 0a2616 c8442a ffd860',
  ),
  RideMode.normal: _paints(
    '2a1430 5a2238 a4442c ffc86a 6a2a34 481c28 32121e 1e0a14 e8622c ffd878',
  ),
  RideMode.sport: _paints(
    '2c0610 5a0e14 961f18 ffb44a 5c1216 420c12 2c080c 1a0406 ffb02c ffe08a',
  ),
  RideMode.hyper: _paints(
    '080420 1c0a48 5c1684 ffe8c0 260c58 180840 10052c 080218 28e0f0 ffd84a',
  ),
  RideMode.reverse: _paints(
    '181714 24221e 34302a d8d0bc 2c2924 24211d 1c1a16 100f0d c88434 ffe0a0',
  ),
};

const _places = {
  RideMode.eco: 'GREEN VALLEY',
  RideMode.normal: 'GOLDEN COAST',
  RideMode.sport: 'RED CANYON',
  RideMode.hyper: 'NEON CITY',
  RideMode.reverse: 'BACKING UP',
};

({Color card, Color ink, Color lit, Color litInk}) boardInk(
  RideMode mode,
  bool night,
) {
  final p = (night ? _night : _day)[mode]!;
  return (
    card: p.col('flap'),
    ink: p.col('ink'),
    lit: p.col('acc'),
    litInk: const Color(0xFF1A1408),
  );
}

/// One letter's flap: what it shows, what it turned from, and when.
class _Flap {
  _Flap(this.now) : from = now, want = now;
  String now, from, want;
  double at = -9;
  int spins = 0;
}

class DeparturesArt extends LayoutArt {
  static const _cw = 24.0, _cols = 54, _rows = 29, _y0 = 72.0;
  static const _count = _cols * _rows;
  static const _turn = .15;

  final _go = Motion();
  final _bold = TextKeep(boardFont, weight: FontWeight.w700);
  final _semi = TextKeep(boardFont, weight: FontWeight.w600);
  final _rects = RectBatch(_count * 3);
  final _flaps = <String, _Flap>{};

  final _now = Uint8List(_count), _from = Uint8List(_count);
  final _modeOf = Uint8List(_count);
  final _at = Float64List(_count)..fillRange(0, _count, -9);
  final _reach = Float64List(_count);
  int _q = -1 << 30, _s = 0;
  bool _swept = false;
  ui.Image? _shine;

  DeparturesArt() {
    for (var i = 0; i < _count; i++) {
      final x = i % _cols - 26.5, y = i ~/ _cols - 14.0;
      _reach[i] = math.sqrt(x * x + y * y) * .02;
    }
  }

  @override
  void dispose() {
    _bold.dispose();
    _semi.dispose();
    _shine?.dispose();
    _shine = null;
  }

  static double _hash(num n) {
    final x = math.sin(n * 127.1 + 31.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  /// The train, three cars and an engine, or -1 where it is not.
  static int _train(int i, int j) {
    final x = i - 13, y = j - 24;
    if (x < 0 || x > 29 || y < 0 || y > 3) return -1;
    final k = x % 10;
    if (y == 3) return x % 3 == 1 && k != 9 ? 7 : -1;
    if (k == 9) return y == 2 ? 7 : -1;
    if (y == 0) return x >= 20 && k > 6 ? -1 : 8;
    if (y == 1) return k.isOdd ? 9 : 8;
    return 8;
  }

  /// The paint for flap ([i], [j]) of [m]'s picture, [q] steps along.
  static int _picture(RideMode m, int i, int j, int q, int s, double t) {
    final train = _train(i, j);
    if (train >= 0) return train;
    if (j >= 27) return j == 27 ? 7 : ((i - s) % 3 != 0 ? 6 : 7);
    final x = i + q, odd = (i + j) & 1;
    final sky = j < 5
        ? 0
        : j < 7
        ? odd
        : j < 10
        ? 1
        : j < 12
        ? 1 + odd
        : 2;
    double hyp(double a, double b) => math.sqrt(a * a + b * b);
    switch (m) {
      case RideMode.normal:
        // A low sun, its road of light on the sea, palms going by.
        final d = (x % 19 - 5).toDouble();
        if (j > 8 && j < 23 && (d - (j < 15 ? 1 : 0)).abs() < .6) return 7;
        if (j > 5 && j < 11) {
          final r = hyp(d - 1, (j - 9) * 1.35);
          if (r > 1.2 &&
              r < 4.4 &&
              math.sin(math.atan2(j - 9.5, d - 1) * 7) > -.15) {
            return 7;
          }
        }
        if (j < 13) {
          if (hyp(i - 7.5, j - 9.6) < 4.2) return 3;
          return j == 12 && wrapD(i + q * .4, 31) > 21 ? 4 : sky;
        }
        if (j < 22) {
          final w = (i * 3 + j * 7 + s) % 9;
          if ((i - 7.5).abs() < 2 + (j - 13) * .35 && w < 6) return 3;
          return w < 2
              ? 2
              : j % 3 != 0
              ? 4
              : 5;
        }
        return (i + j + q) % 7 < 1 ? 5 : 6;
      case RideMode.sport:
        // Mesas far and near, cactus beside the line.
        if (hyp(i - 46, j - 8) < 3.6) return 3;
        final c = (x + 3) % 14;
        if ((c == 4 && j > 15 && j < 23) ||
            (j == 18 && c >= 2 && c <= 6) ||
            ((c == 2 || c == 6) && j > 15 && j < 19)) {
          return 7;
        }
        if (j >= 22) return 6;
        final n = x % 17,
            b = n < 6
                ? 16
                : n < 8
                ? 18
                : 21;
        if (j >= b) return 5;
        final f = wrapD(i + q * .4 + 4, 26),
            a = f < 9
                ? 8
                : f < 11
                ? 12
                : f < 18
                ? 17
                : f < 20
                ? 11
                : 18;
        return j >= a ? ((j - a) % 4 == 1 ? 5 : 4) : sky;
      case RideMode.hyper:
        // Towers with their lights on, under a moon.
        if (hyp(i - 8, j - 6) < 2.7) return 3;
        final n = (x / 6).floor(), k = x % 6;
        final b = 11 + (_hash(n + 50) * 9).floor();
        if (j >= b && k < 5) {
          if (k > 0 &&
              k < 4 &&
              (j - b).isOdd &&
              _hash(n * 31 + k * 7 + j + (t * .4).floor()) > .45) {
            return _hash(n + j) > .8 ? 8 : 9;
          }
          return 6;
        }
        final f = ((i + q * .4) / 4).floor(), h = 5 + (_hash(f) * 9).floor();
        if (j >= h && wrapD(i + q * .4, 4) >= .6) {
          return (j - h) % 3 == 1 && _hash(f * 9 + j) > .6 ? 9 : 4;
        }
        return j >= 22 ? 5 : sky;
      case RideMode.eco || RideMode.reverse:
        // Three rows of hills with trees on the nearest.
        if (hyp(i - 7, j - 6) < 3.3) return 3;
        double near(num at) => 20.5 + 1.1 * math.sin(at * .24 + 2);
        final n = (x / 8).floor(), off = x - n * 8 - 4;
        final root = near(n * 8 + 4).round(), tall = 4 + (_hash(n) * 4).floor();
        if (_hash(n + 9) > .25 &&
            j <= root &&
            j > root - tall &&
            off.abs() <= (j - (root - tall)) * .55) {
          return 7;
        }
        if (j >= near(x)) return (x + j * 2) % 11 < 1 ? 5 : 6;
        if (j >= 16.5 + 1.8 * math.sin((i + q * .65) * .2 + 1)) return 5;
        final a =
            13 +
            2.2 * math.sin((i + q * .35) * .17) +
            1.1 * math.sin((i + q * .35) * .41);
        return j >= a ? 4 : sky;
    }
  }

  @override
  void draw(Canvas c, RideFrame f, LayoutTimes times, bool n, double dt) {
    final m = blendMode(n ? _night : _day, times), t = times.now;
    _go.step(f, t, dt);
    _wall(c, m, times, n);
    _board(c, f, m, times);
    _sides(c, f, m, t);
    // The arrows sit on plates: the wall behind them is never still.
    for (final (x, dir, on) in [
      (232.0, -1, f.turnLeft),
      (1030.0, 1, f.turnRight),
    ]) {
      if (!on) continue;
      turnSignal(c, SignalStyle.flaps, Offset(x, 204), dir, true, t, 48);
    }
  }

  void _wall(Canvas c, Pal m, LayoutTimes times, bool n) {
    final t = times.now, paints = n ? _wallNight : _wallDay;
    c.drawRect(Offset.zero & layoutSize, fillOf(m.col('case')));
    c.drawRect(const Rect.fromLTWH(0, 0, 1280, 72), fillOf(m.col('bar')));

    // The picture is only worked out again when it moves on a step, or
    // while a new mode's is spreading out from the middle.
    final q = (_go.flow * 9).floor();
    final since = times.changed ? times.modeT : 99.0;
    final sweeping = since < 1;
    final fresh = q != _q || sweeping || !_swept;
    if (fresh) {
      _q = q;
      _s = (_go.flow * 14).floor();
      _swept = !sweeping;
    }
    for (var i = 0; i < _count; i++) {
      final x = i % _cols, y = i ~/ _cols;
      if (fresh && t - _at[i] > _turn) {
        final mode = since > _reach[i] ? times.mode : times.prevMode;
        final p = _picture(mode, x, y, _q, _s, t);
        if (p != _now[i] || mode.index != _modeOf[i]) {
          _from[i] = _now[i];
          _now[i] = p;
          _modeOf[i] = mode.index;
          _at[i] = t + (x * 7 + y * 13) % 5 * .009;
        }
      }
      final cols = paints[RideMode.values[_modeOf[i]]]!;
      final l = x * _cw + .75, top = _y0 + y * _cw + .75, r = l + _cw - 1.5;
      const h = (_cw - 1.5) / 2;
      final mid = top + h, bot = mid + h;
      final k = (t - _at[i]) / _turn;
      if (k >= 1 || k < 0) {
        _rects.ltrb(l, top, r, bot, cols[k < 0 ? _from[i] : _now[i]]);
        continue;
      }
      final a = cols[_now[i]], b = cols[_from[i]];
      final z = h * math.cos(k * math.pi).abs();
      if (k < .5) {
        _rects
          ..ltrb(l, top, r, mid - z, a)
          ..ltrb(l, mid - z, r, mid, _mix(b, 0, k * .8))
          ..ltrb(l, mid, r, bot, b);
      } else {
        _rects
          ..ltrb(l, top, r, mid, a)
          ..ltrb(l, mid, r, mid + z, _mix(a, 0xFFFFFF, (1 - k) * .6))
          ..ltrb(l, mid + z, r, bot, b);
      }
    }
    _rects.flush(c);
    c.drawImage(_shine ??= _makeShine(), const Offset(0, _y0), Paint());
  }

  /// The lock screen's wall, its train running by.
  void wall(Canvas c, bool n, double t, double dt, double rush) {
    _go.flow += (.12 + rush * .9) * dt;
    _wall(
      c,
      (n ? _night : _day)[RideMode.normal]!,
      LayoutTimes(
        now: t,
        mode: RideMode.normal,
        prevMode: RideMode.normal,
        modeAt: -99,
        bootAt: -99,
      ),
      n,
    );
  }

  /// One letter of the lock screen's board.
  void letter(Canvas c, bool n, Rect r, String id, String ch, double t) {
    final m = (n ? _night : _day)[RideMode.normal]!;
    _flap(
      c,
      r,
      id,
      ch,
      r.height * .82,
      m.col('flap'),
      m.col(ch == '*' ? 'acc' : 'ink'),
      t,
      spins: 3,
      turn: .09,
    );
  }

  static int _mix(int a, int b, double k) {
    int ch(int s) {
      final p = (a >> s) & 255, q = (b >> s) & 255;
      return (p + (q - p) * k).round() << s;
    }

    return 0xFF000000 | ch(16) | ch(8) | ch(0);
  }

  /// Every flap catches light on its top half and falls into shade below
  /// the hinge. The same for all, so it is one picture laid over the wall.
  static ui.Image _makeShine() {
    final rec = ui.PictureRecorder(), c = Canvas(rec);
    for (var j = 0; j < _rows; j++) {
      final y = j * _cw;
      c.drawRect(
        Rect.fromLTWH(0, y + .75, 1296, _cw - 1.5),
        Paint()
          ..shader = linearV(
            y,
            y + _cw,
            const [
              Color(0x33FFFFFF),
              Color(0x08FFFFFF),
              Color(0x4D000000),
              Color(0x0F000000),
              Color(0x29000000),
            ],
            const [0, .49, .5, .58, 1],
          ),
      );
    }
    return rec.endRecording().toImageSync(1280, 696);
  }

  static const _abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  /// One letter. When it changes it tumbles through [spins] others first.
  void _flap(
    Canvas c,
    Rect r,
    String id,
    String ch,
    double size,
    Color bg,
    Color ink,
    double t, {
    int spins = 0,
    double turn = .13,
  }) {
    final e = _flaps[id] ??= _Flap(ch);
    if (ch != e.want) {
      e
        ..want = ch
        ..spins = spins;
    }
    if (t - e.at >= turn && e.now != e.want) {
      e.from = e.now;
      if (e.spins > 0 && ch != ' ') {
        e.spins--;
        e.now = _abc[((t * 97).floor() + id.hashCode + e.spins * 5) % 36];
      } else {
        e.now = e.want;
      }
      e.at = t;
    }
    final k = clampD((t - e.at) / turn, 0, 1), o = r.center;
    final face = RRect.fromRectAndRadius(
      r,
      Radius.circular(math.min(12, r.width * .1)),
    );
    void letter(String s) {
      if (s == ' ') return;
      if (s == '.') {
        c.drawCircle(
          o + Offset(0, r.height * .27),
          r.height * .075,
          fillOf(ink),
        );
      } else {
        _bold.cap(c, s, o.dx, o.dy, size: size, color: ink);
      }
    }

    final low = Rect.fromLTRB(r.left, o.dy, r.right, r.bottom),
        high = Rect.fromLTRB(r.left, r.top, r.right, o.dy);
    void half(Rect clip, String s, double squash, double dark, double light) {
      c.save();
      c.translate(0, o.dy);
      c.scale(1, math.max(.001, squash));
      c.translate(0, -o.dy);
      c.clipRect(clip);
      c.drawRRect(face, fillOf(bg));
      letter(s);
      if (dark > 0) {
        c.drawRRect(face, fillOf(Color.fromRGBO(0, 0, 0, dark)));
      }
      if (light > 0) {
        c.drawRRect(face, fillOf(Color.fromRGBO(255, 255, 255, light)));
      }
      c.restore();
    }

    if (k >= 1) {
      c.drawRRect(face, fillOf(bg));
      letter(e.now);
    } else {
      half(high, e.now, 1, 0, 0);
      half(low, e.from, 1, .35 * k, 0);
      k < .5
          ? half(high, e.from, 1 - 2 * k, k * .9, 0)
          : half(low, e.now, 2 * k - 1, 0, (1 - k) * .25);
    }
    c.save();
    c.clipRRect(face);
    c.drawRect(high, fillOf(const Color(0x0EFFFFFF)));
    c.drawRect(low, fillOf(const Color(0x1A000000)));
    final hinge = r.height > 100 ? 3.0 : 1.4;
    c.drawRect(
      Rect.fromCenter(center: o, width: r.width, height: hinge),
      fillOf(const Color(0x8C000000)),
    );
    c.restore();
    if (r.height > 100) {
      final pin = fillOf(withA(ink, .35));
      c.drawRect(Rect.fromLTWH(r.left + 2, o.dy - 9, 5, 18), pin);
      c.drawRect(Rect.fromLTWH(r.right - 7, o.dy - 9, 5, 18), pin);
    }
  }

  void _board(Canvas c, RideFrame f, Pal m, LayoutTimes times) {
    final t = times.now;
    final flap = m.col('flap'), ink = m.col('ink'), acc = m.col('acc');
    const x = 294.0, w = 692.0;
    c.drawRRect(rrect(x + 8, 108, w, 500, 20), fillOf(const Color(0x66000000)));
    c.drawRRect(rrect(x, 98, w, 500, 20), fillOf(m.col('case')));
    _semi.cap(
      c,
      '${modeWord(f.mode)} line',
      x + 28,
      127,
      size: 30,
      color: acc,
      align: TextAlign.left,
    );
    _semi.cap(
      c,
      unitWord(f),
      x + w - 28,
      127,
      size: 30,
      color: ink,
      align: TextAlign.right,
    );
    // Starting up, the whole board clears and clacks back.
    final blank = startsUp(f, times, .45);
    final big = boardFigures(f, blank: blank);
    for (var i = 0; i < 3; i++) {
      _flap(
        c,
        Rect.fromLTWH(x + 22 + i * 220, 154, 208, 268),
        'd$i',
        big[i],
        296,
        flap,
        ink,
        t,
      );
    }
    final place = (blank ? '' : _places[f.mode]!).padRight(12);
    for (var i = 0; i < 12; i++) {
      _flap(
        c,
        Rect.fromLTWH(x + 22 + i * 54.2, 432, 51, 66),
        't$i',
        place[i],
        54,
        flap,
        ink,
        t,
        spins: 3 + i % 4 + (i >> 1),
        turn: .07,
      );
    }
    // The line: a stop every 20 km/h, lit as the speed passes them.
    const l = x + 52, r = x + w - 52, y = 532.0;
    final at = lerpD(l, r, clampD(_go.v / 120, 0, 1));
    c.drawLine(
      const Offset(l, y),
      const Offset(r, y),
      lineOf(withA(ink, .2), 8),
    );
    c.drawLine(const Offset(l, y), Offset(at, y), lineOf(acc, 8));
    for (var i = 0; i <= 6; i++) {
      final sx = lerpD(l, r, i / 6), on = i * 20 <= _go.v + .5;
      c.drawCircle(
        Offset(sx, y),
        11,
        fillOf(on ? acc : Color.lerp(m.col('case'), ink, .3)!),
      );
      c.drawCircle(Offset(sx, y), 5, fillOf(m.col('case')));
      _semi.cap(c, '${i * 20}', sx, 566, size: 24, color: ink);
    }
    final p = Offset(at, y);
    c.drawCircle(p, 19 + 2 * math.sin(t * 4), fillOf(withA(acc, .28)));
    c.drawCircle(p, 13, fillOf(ink));
    c.drawCircle(p, 6, fillOf(acc));
  }

  void _sides(Canvas c, RideFrame f, Pal m, double t) {
    final ink = m.col('ink');
    var left = 0, right = 0;
    for (final r in readingsOf(f)) {
      final x = r.left ? 56.0 : 1036.0,
          i = r.left ? left++ : right++,
          y = const [318.0, 456.0][i],
          h = r.share == null ? 104.0 : 122.0;
      c.drawRRect(
        rrect(x + 5, y + 7, 188, h, 12),
        fillOf(const Color(0x52000000)),
      );
      c.drawRRect(rrect(x, y, 188, h, 12), fillOf(m.col('case')));
      final word = flapFigures(r.value);
      for (var k = 0; k < 6; k++) {
        _flap(
          c,
          Rect.fromLTWH(x + 9 + k * 28.6, y + 10, 27, 48),
          '${r.left ? 'l' : 'r'}$i$k',
          word[k],
          38,
          m.col('flap'),
          ink,
          t,
          turn: .1,
        );
      }
      _semi.cap(c, r.label, x + 94, y + 80, size: 24, color: ink);
      if (r.share case final q?) {
        c.drawRRect(rrect(x + 12, y + 100, 164, 9, 4), fillOf(withA(ink, .2)));
        c.drawRRect(
          rrect(x + 12, y + 100, math.max(9, 164 * q), 9, 4),
          fillOf(r.low ? const Color(0xFFFF4A30) : m.col('acc')),
        );
      }
    }
  }
}

/// [value] on six flaps. A number too long for them loses its decimals,
/// never its first digits.
String flapFigures(String value) {
  var s = value.replaceAll(' ', '').toUpperCase();
  if (s.length > 6) {
    s = s.replaceFirstMapped(RegExp(r'\.\d+'), (_) => '');
  }
  if (s.length > 6) s = s.replaceAll(RegExp('[A-Z]+'), '');
  return s.length > 6 ? s.substring(0, 6) : s.padLeft(6);
}

/// The three big flaps.
String boardFigures(RideFrame f, {bool blank = false}) {
  if (blank) return '   ';
  final s = speedOrState(f);
  return int.tryParse(s) == null ? ' $s ' : s.padLeft(3);
}

/// The Normal colours, for the lock screen.
Pal boardPal(bool night) => (night ? _night : _day)[RideMode.normal]!;
