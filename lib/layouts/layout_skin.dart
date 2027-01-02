import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../state/theme_state.dart';
import '../theme/tokens.dart';
import 'dash_layout.dart';
import 'departures_painter.dart';
import 'duck_painter.dart';
import 'dragon_painter.dart';
import 'layout_batch.dart' show rrect;
import 'layout_kit.dart';
import 'hole_painter.dart';
import 'mixtape_painter.dart';
import 'other_painter.dart';
import 'pinball_painter.dart';
import 'ride_frame.dart';
import 'roar_painter.dart';
import 'truck_painter.dart';
import 'turbo_painter.dart';
import 'wave_painter.dart';

enum KeyShape {
  /// A paper scroll between two wooden rods.
  scroll,

  /// A chunky tape-deck key that sinks when lit.
  deck,

  /// A card torn by claws.
  claw,

  /// Two halves of a split flap in a dark frame.
  flap,

  /// A box with stepped corners, from a 16-bit game.
  pixel,

  /// A printed seal with a second line inside its edge.
  seal,
}

/// How a layout dresses the dashboard's own keys (trunk, Android Auto), so
/// they look like part of it. Only the look: what a key does, and when it is
/// there, stays with the key.
@immutable
class LayoutSkin {
  const LayoutSkin({
    required this.shape,
    required this.family,
    required this.paper,
    required this.ink,
    required this.lit,
    required this.litInk,
    required this.trim,
  });

  final KeyShape shape;
  final String family;
  final Color paper, ink, lit, litInk, trim;

  Color inkFor(bool on) => on ? litInk : ink;

  TextStyle text(double size, {bool on = false}) => TextStyle(
    fontFamily: family,
    // The pixel face runs far wider than the rest.
    fontSize: shape == KeyShape.pixel ? size * .82 : size,
    height: 1,
    fontWeight: shape == KeyShape.scroll || shape == KeyShape.flap
        ? FontWeight.w700
        : null,
    fontVariations: faceAxes(family, size, FontWeight.w700),
    color: inkFor(on),
  );
}

/// [layout]'s dress for [mode], or null when it leaves the keys as they are.
LayoutSkin? layoutSkin(DashLayout layout, RideMode mode, bool night) {
  switch (layout) {
    case DashLayout.dragon:
      final i = dragonInk(mode, night);
      return LayoutSkin(
        shape: KeyShape.scroll,
        family: labelFont,
        paper: i.paper,
        ink: i.ink,
        lit: i.seal,
        litInk: i.sealInk,
        trim: i.seal,
      );
    case DashLayout.mixtape:
      final i = mixtapeInk(mode, night);
      return LayoutSkin(
        shape: KeyShape.deck,
        family: tapeFont,
        paper: i.card,
        ink: i.ink,
        lit: i.accent,
        litInk: const Color(0xFF17171A),
        trim: i.ink,
      );
    case DashLayout.roar:
      return _cardSkin(KeyShape.claw, roarFont, roarInk(mode, night));
    case DashLayout.departures:
      return _cardSkin(KeyShape.flap, boardFont, boardInk(mode, night));
    case DashLayout.turbo:
      return _cardSkin(KeyShape.pixel, pixelFont, turboInk(mode, night));
    case DashLayout.wave:
      return _cardSkin(KeyShape.seal, waveFont, waveInk(mode, night));
    case DashLayout.hole:
      return _cardSkin(KeyShape.seal, boardFont, holeInk(mode, night));
    case DashLayout.truck:
      return _cardSkin(KeyShape.scroll, truckFont, truckInk(mode, night));
    case DashLayout.pinball:
      return _cardSkin(KeyShape.pixel, roarFont, pinballInk(mode, night));
    case DashLayout.other:
      return _cardSkin(KeyShape.seal, headingFont, otherInk(mode, night));
    case DashLayout.duck:
      return _cardSkin(KeyShape.seal, waveFont, duckInk(mode, night));
    default:
      return null;
  }
}

LayoutSkin _cardSkin(
  KeyShape shape,
  String family,
  ({Color card, Color ink, Color lit, Color litInk}) i,
) => LayoutSkin(
  shape: shape,
  family: family,
  paper: i.card,
  ink: i.ink,
  lit: i.lit,
  litInk: i.litInk,
  trim: i.ink,
);

/// The current layout's skin, following the drive mode and day or night.
final layoutSkinProvider = Provider<LayoutSkin?>((ref) {
  final layout = ref.watch(dashLayoutProvider);
  final mode = ref.watch(vehicleProvider.select((v) => rideFrameOf(v).mode));
  final night = ref.watch(
    uiThemeProvider.select((t) => t.ink.computeLuminance() < .25),
  );
  return layoutSkin(layout, mode, night);
});

/// A key in a layout's own look, with the same press feedback as the rest.
class SkinnedKey extends StatefulWidget {
  const SkinnedKey({
    super.key,
    required this.skin,
    required this.width,
    required this.height,
    required this.onTap,
    required this.child,
    this.lit = false,
  });

  final LayoutSkin skin;
  final double width, height;
  final VoidCallback onTap;
  final Widget child;
  final bool lit;

  @override
  State<SkinnedKey> createState() => _SkinnedKeyState();
}

class _SkinnedKeyState extends State<SkinnedKey> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _set(true),
    onTapUp: (_) => _set(false),
    onTapCancel: () => _set(false),
    onTap: () {
      HapticFeedback.lightImpact();
      widget.onTap();
    },
    child: AnimatedScale(
      scale: _down ? .95 : 1,
      duration: DashMotion.fast,
      child: CustomPaint(
        painter: _KeyPainter(widget.skin, widget.lit),
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: Center(child: widget.child),
        ),
      ),
    ),
  );
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter(this.skin, this.lit);
  final LayoutSkin skin;
  final bool lit;

  @override
  void paint(Canvas c, Size size) {
    final r = Offset.zero & size;
    final face = Paint()..color = lit ? skin.lit : skin.paper;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = skin.inkFor(lit).withValues(alpha: .75);
    const shadow = Color(0x4D000000);
    switch (skin.shape) {
      case KeyShape.scroll:
        c.drawRect(r.shift(const Offset(3, 5)), Paint()..color = shadow);
        c.drawRect(r, face);
        c.drawRect(r.deflate(5), edge);
        final rod = Paint()
          ..color = Color.lerp(skin.trim, const Color(0xFF000000), .15)!;
        for (final y in [-4.0, size.height - 4]) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(-5, y, size.width + 10, 8),
              const Radius.circular(4),
            ),
            rod,
          );
        }
      case KeyShape.deck:
        RRect at(double dy) => RRect.fromRectAndRadius(
          r.shift(Offset(0, dy)),
          const Radius.circular(12),
        );
        c.drawRRect(
          at(lit ? 3 : 7),
          Paint()..color = Color.lerp(skin.ink, skin.paper, .35)!,
        );
        c.drawRRect(at(0), face);
        c.drawRRect(at(0).deflate(1), edge);
      case KeyShape.claw:
        final p = clawPath(0, 0, size.width, size.height);
        c.drawPath(p.shift(const Offset(4, 6)), Paint()..color = shadow);
        c.drawPath(p, face);
      case KeyShape.flap:
        c.drawRRect(
          RRect.fromRectAndRadius(r.inflate(5), const Radius.circular(14)),
          Paint()..color = Color.lerp(skin.paper, const Color(0xFF000000), .4)!,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(10)),
          face,
        );
        c.drawRect(
          Rect.fromLTWH(0, size.height / 2 - 1, size.width, 2),
          Paint()..color = const Color(0x66000000),
        );
      case KeyShape.pixel:
        c.drawPath(
          pixelBox(0, 0, size.width, size.height),
          Paint()..color = skin.inkFor(lit),
        );
        c.drawPath(pixelBox(4, 4, size.width - 8, size.height - 8), face);
      case KeyShape.seal:
        c.drawRRect(
          rrect(3, 5, size.width, size.height, 14),
          Paint()..color = shadow,
        );
        c.drawRRect(rrect(0, 0, size.width, size.height, 14), face);
        c.drawRRect(
          rrect(5, 5, size.width - 10, size.height - 10, 9),
          edge..color = skin.inkFor(lit).withValues(alpha: .5),
        );
    }
  }

  @override
  bool shouldRepaint(_KeyPainter old) => old.skin != skin || old.lit != lit;
}
