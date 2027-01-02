import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../layouts/layout_skin.dart';
import '../../state/apps_state.dart';
import '../../state/theme_state.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import 'trunk_button.dart';

/// Android Auto on a full layout: always there, parked or riding, so the
/// rider can switch to navigation or music and come back. Phone projection is
/// the one thing the app lets open on the move, and its own screens are made
/// for driving; [AppManagerNotifier.openProjection] keeps everything else
/// for a stop.
class ProjectionKey extends ConsumerWidget {
  const ProjectionKey({super.key});

  static const height = 60.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(layoutSkinProvider);
    final theme = ref.watch(uiThemeProvider);
    final app = ref.watch(appManagerProvider.select(projectionApp));
    final name = app?.name ?? 'Android Auto';
    final ink = skin?.ink ?? theme.bone;
    // Scales down rather than overflow, whatever the name or the font.
    final label = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(size: const Size(22, 24), painter: _RoadPainter(ink)),
            const SizedBox(width: 9),
            Text(
              name.replaceFirst(' ', '\n'),
              style: (skin?.text(17) ?? DashText.value(17, color: theme.bone))
                  .copyWith(height: 1.12),
            ),
          ],
        ),
      ),
    );
    void open() => ref.read(appManagerProvider.notifier).openProjection();
    if (skin != null) {
      return SkinnedKey(
        key: const ValueKey('dash-projection'),
        skin: skin,
        width: TrunkButton.width,
        height: height,
        onTap: open,
        child: label,
      );
    }
    return GestureDetector(
      key: const ValueKey('dash-projection'),
      behavior: HitTestBehavior.opaque,
      onTap: open,
      child: Container(
        width: TrunkButton.width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.inkLift.withValues(alpha: .75),
          borderRadius: BorderRadius.circular(DashRadius.button),
          border: Border.all(color: theme.slate, width: 1.5),
        ),
        child: label,
      ),
    );
  }
}

/// A road running to the horizon. Not Google's mark, which is not ours.
class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.color);
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(
      Path()
        ..moveTo(1, s.height - 1)
        ..lineTo(s.width / 2, 2)
        ..lineTo(s.width - 1, s.height - 1),
      p,
    );
    c.drawLine(
      Offset(s.width / 2, s.height * .5),
      Offset(s.width / 2, s.height * .62),
      p,
    );
    c.drawLine(
      Offset(s.width / 2, s.height * .82),
      Offset(s.width / 2, s.height - 1),
      p,
    );
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.color != color;
}
