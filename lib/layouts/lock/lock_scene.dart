import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../theme/dash_theme.dart';
import '../../theme/typography.dart';
import '../layout_batch.dart';
import '../layout_kit.dart';

/// Where a lock scene puts its main figure: between the clock and the
/// battery, clear of the keypad on the right.
const lockStage = Offset(400, 384);

/// The middle of the keypad, and of the whole screen.
const lockPad = Offset(960, 408), lockMid = Offset(640, 384);

/// How a scene dresses the words and keys on top of it.
@immutable
class LockLook {
  const LockLook({
    required this.ink,
    required this.accent,
    required this.plate,
    required this.dark,
    Color? low,
    Color? dots,
    Color? keyInk,
    this.family = DashText.family,
    this.keyFamily,
    this.clock = 138,
    this.keySize = 46,
    this.spacing = 0,
  }) : low = low ?? ink,
       dots = dots ?? ink,
       keyInk = keyInk ?? ink;

  /// The clock and date, and the battery line lower down, which may sit on
  /// another part of the picture.
  final Color ink, low;

  /// Filled passcode dots, and the rim of the empty ones.
  final Color accent, dots;

  /// Behind the Emergency key, so its red always reads.
  final Color plate;
  final Color keyInk;
  final String family;
  final String? keyFamily;
  final double clock, keySize, spacing;

  /// Whether the words sit on something dark: picks the warning colours.
  final bool dark;

  DashTheme get base => dark ? DashTheme.dark : DashTheme.light;

  TextStyle text(double size, Color color, {String? face, double? track}) {
    final f = face ?? family;
    return TextStyle(
      fontFamily: f,
      fontSize: size,
      height: 1,
      letterSpacing: track ?? 0,
      color: color,
      fontWeight: f == boardFont ? FontWeight.w700 : null,
      fontVariations: f == DashText.family
          ? const [FontVariation('wght', 560), FontVariation('wdth', 108)]
          : faceAxes(f, size, FontWeight.w600),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

/// One theme's lock screen, and how it comes apart when the scooter unlocks.
///
/// It only draws. The passcode, its attempts and its lockout stay with the
/// lock screen; a scene is told how many digits are in, never which.
abstract class LockScene {
  /// Seconds on the scene's own clock, carried from the lock screen into the
  /// unlock so nothing jumps.
  double t = 0;

  /// How many digits are in, eased, so 2.4 is on its way to 3.
  double digits = 0;
  int _want = 0;

  /// Seconds since the last digit, and since a wrong passcode.
  double sinceDigit = 99, sinceWrong = 99;

  /// The screen as it stood when the scooter unlocked, keys and all; null
  /// when it could not be taken.
  ui.Image? shot;

  /// Seconds since the last frame, for the painters that keep time.
  double dt = 0;

  void setDigits(int n) {
    if (n > _want) sinceDigit = 0;
    _want = n;
  }

  void wrong() => sinceWrong = 0;

  void advance(double seconds) {
    dt = clampD(seconds, 0, .1);
    t += dt;
    sinceDigit += dt;
    sinceWrong += dt;
    digits = lerpD(digits, _want.toDouble(), math.min(1, dt * 9));
  }

  /// A beat that starts at 1 with every digit and dies away.
  double get beat => math.exp(-sinceDigit * 4.5);

  /// 0 to 1 as the six digits go in.
  double get share => clampD(digits / 6, 0, 1);

  /// When the dashboard starts to show, in seconds: the layout starts up
  /// then, where the rider can see it.
  double get opensAt => 1.25;

  LockLook look(bool night);

  /// Fills the 1280 by 768 canvas.
  void draw(Canvas c, bool night);

  /// The unlock, [u] seconds in, over the dashboard. Whatever it leaves
  /// undrawn shows through.
  void open(Canvas c, bool night, double u);

  /// One key's face in a [s] by [s] box.
  void key(Canvas c, double s, bool down, bool night);

  /// The passcode dot's shape in a 24 by 24 box.
  Path get dot => _dot;
  static final _dot = Path()..addOval(const Rect.fromLTWH(1, 1, 22, 22));

  final _baked = <String, ui.Image>{};

  /// A picture made once and kept until the scene closes.
  ui.Image bake(String name, double w, double h, void Function(Canvas) paint) =>
      _baked[name] ??= () {
        final rec = ui.PictureRecorder();
        paint(Canvas(rec));
        final pic = rec.endRecording();
        final img = pic.toImageSync(w.ceil(), h.ceil());
        pic.dispose();
        return img;
      }();

  /// The lock screen as one picture, to tear, fold or swallow: the real one
  /// with its keys, or the bare scene when there is none.
  ui.Image still(bool night) => shot ?? bake('still', 1280, 768, (c) => draw(c, night));

  /// The keys and words fading off the live scene as the unlock begins.
  void fadeKeys(Canvas c, double u, [double over = .35]) {
    final s = shot;
    if (s == null || u >= over) return;
    c.drawImageRect(
      s,
      Offset.zero & Size(s.width.toDouble(), s.height.toDouble()),
      Offset.zero & layoutSize,
      Paint()
        ..filterQuality = FilterQuality.low
        ..color = withA(const Color(0xFF000000), 1 - u / over),
    );
  }

  @mustCallSuper
  void dispose() {
    for (final i in _baked.values) {
      i.dispose();
    }
    _baked.clear();
    shot?.dispose();
    shot = null;
  }
}

const lockRect = Rect.fromLTWH(0, 0, 1280, 768);

/// How far [u] is from [a] to [b], 0 to 1.
double part(double u, double a, double b) => clampD((u - a) / (b - a), 0, 1);

/// A steady random number for [n].
double hash1(num n) {
  final x = math.sin(n * 127.1 + 31.7) * 43758.5453;
  return x - x.floorToDouble();
}

double hash2(num a, num b) => hash1(a * 57.3 + b * 131.9);

/// Everything but [hole].
Path outside(Path hole) => Path()
  ..fillType = PathFillType.evenOdd
  ..addRect(lockRect.inflate(40))
  ..addPath(hole, Offset.zero);

/// Pieces of one picture, each bent and shaded its own way, in one draw.
class PieceBatch {
  PieceBatch(int pieces)
    : _at = Float32List(pieces * 12),
      _from = Float32List(pieces * 12),
      _col = Int32List(pieces * 6);

  final Float32List _at, _from;
  final Int32List _col;
  int _n = 0;

  /// [src] of the 1280 by 768 picture onto the corners [a] to [d], clockwise
  /// from the top left. [light] 1 leaves it as it is, 0 is black.
  void add(
    Rect src,
    Offset a,
    Offset b,
    Offset d,
    Offset e, [
    double light = 1,
    double alpha = 1,
  ]) {
    if (alpha <= 0 || (_n + 1) * 6 > _col.length) return;
    final p = _n * 12, q = _n * 6;
    void put(int i, Offset to, double x, double y) {
      _at
        ..[p + i * 2] = to.dx
        ..[p + i * 2 + 1] = to.dy;
      _from
        ..[p + i * 2] = x
        ..[p + i * 2 + 1] = y;
    }

    put(0, a, src.left, src.top);
    put(1, b, src.right, src.top);
    put(2, e, src.left, src.bottom);
    put(3, b, src.right, src.top);
    put(4, d, src.right, src.bottom);
    put(5, e, src.left, src.bottom);
    final v = (clampD(light, 0, 1) * 255).round();
    final argb = ((clampD(alpha, 0, 1) * 255).round() << 24) | v << 16 | v << 8 | v;
    for (var i = 0; i < 6; i++) {
      _col[q + i] = argb;
    }
    _n++;
  }

  /// [src] put down as [to], unbent.
  void rect(Rect src, Rect to, [double light = 1, double alpha = 1]) =>
      add(src, to.topLeft, to.topRight, to.bottomRight, to.bottomLeft, light, alpha);

  /// Draws them from [img], which may be smaller than 1280 by 768.
  void flush(Canvas c, ui.Image img) {
    if (_n == 0) return;
    final m = Float64List(16)
      ..[0] = 1280 / img.width
      ..[5] = 768 / img.height
      ..[10] = 1
      ..[15] = 1;
    final shader = ui.ImageShader(
      img,
      TileMode.clamp,
      TileMode.clamp,
      m,
      filterQuality: FilterQuality.low,
    );
    final v = ui.Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_at, 0, _n * 12),
      textureCoordinates: Float32List.sublistView(_from, 0, _n * 12),
      colors: Int32List.sublistView(_col, 0, _n * 6),
    );
    c.drawVertices(v, BlendMode.modulate, Paint()..shader = shader);
    v.dispose();
    shader.dispose();
    _n = 0;
  }
}

/// A padlock about [s] across, its shackle lifting with [open].
void padlock(Canvas c, Offset p, double s, double open, Color col, Color hole) {
  c.drawRRect(
    rrect(p.dx - .36 * s, p.dy - .06 * s, .72 * s, .56 * s, .1 * s),
    fillOf(col),
  );
  final lift = open * .2 * s;
  c.drawPath(
    Path()
      ..moveTo(p.dx - .22 * s, p.dy - .06 * s - lift)
      ..lineTo(p.dx - .22 * s, p.dy - .3 * s - lift)
      ..arcTo(
        Rect.fromCircle(
          center: Offset(p.dx, p.dy - .3 * s - lift),
          radius: .22 * s,
        ),
        math.pi,
        math.pi,
        false,
      )
      ..lineTo(p.dx + .22 * s, p.dy - (open > 0 ? .2 : .06) * s - lift),
    lineOf(col, .11 * s),
  );
  c.drawCircle(Offset(p.dx, p.dy + .18 * s), .07 * s, fillOf(hole));
}

/// A round key: face, rim, and how far it sinks when pressed.
void roundKey(Canvas c, double s, Color face, Color rim, [double w = 2]) {
  c.drawCircle(Offset(s / 2, s / 2), s / 2 - 1, fillOf(face));
  c.drawCircle(Offset(s / 2, s / 2), s / 2 - 1 - w / 2, lineOf(rim, w));
}
