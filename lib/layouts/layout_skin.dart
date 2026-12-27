import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/mock_provider.dart';
import '../state/theme_state.dart';
import '../theme/tokens.dart';
import 'dash_layout.dart';
import 'dragon_painter.dart';
import 'layout_kit.dart';
import 'mixtape_painter.dart';
import 'ride_frame.dart';

enum KeyShape {
  /// A paper scroll between two wooden rods.
  scroll,

  /// A chunky tape-deck key that sinks when lit.
  deck,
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
    fontSize: size,
    height: 1,
    fontWeight: shape == KeyShape.scroll ? FontWeight.w700 : null,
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
    default:
      return null;
  }
}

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
    }
  }

  @override
  bool shouldRepaint(_KeyPainter old) => old.skin != skin || old.lit != lit;
}
