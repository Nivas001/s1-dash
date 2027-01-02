import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/analytics_logger.dart';
import '../../state/passcode_state.dart';
import '../../state/theme_state.dart';
import '../dash_layout.dart';
import '../layout_kit.dart';
import 'lock_scene.dart';
import 'lock_scenes.dart';

/// Takes the lock screen's picture as the scooter unlocks, for the unlock
/// animation to take apart.
abstract final class LockShot {
  static BuildContext? _screen;

  static void _enter(BuildContext c) => _screen = c;
  static void _leave(BuildContext c) {
    if (identical(_screen, c)) _screen = null;
  }

  static ui.Image? take() {
    final c = _screen;
    if (c == null || !c.mounted) return null;
    final box = c.findRenderObject();
    if (box is! RenderRepaintBoundary || !box.hasSize) return null;
    try {
      // The head unit's own screen is 800 across: no need for all 1280.
      return box.toImageSync(pixelRatio: 1000 / box.size.width);
    } on Object catch (e) {
      // Not painted yet: the animation draws the bare scene instead.
      logEvent('layout', 'lock_shot_failed', {'error': e.runtimeType.toString()});
      return null;
    }
  }
}

/// The boundary [LockShot] takes its picture of.
class LockShotArea extends StatelessWidget {
  const LockShotArea({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: _Mark(child: child));
}

class _Mark extends StatefulWidget {
  const _Mark({required this.child});
  final Widget child;

  @override
  State<_Mark> createState() => _MarkState();
}

class _MarkState extends State<_Mark> {
  BuildContext? _area;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.visitAncestorElements((e) {
      _area = e;
      return false;
    });
    if (_area case final a?) LockShot._enter(a);
  }

  @override
  void dispose() {
    if (_area case final a?) LockShot._leave(a);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The layout's scene behind the lock screen's words and keys. Drawn at half
/// pace, and at rest after a while with nobody there: a locked scooter on a
/// charger must not spend the night animating.
class LockBackdrop extends ConsumerStatefulWidget {
  const LockBackdrop({super.key});

  static const restAfter = Duration(minutes: 2);

  @override
  ConsumerState<LockBackdrop> createState() => LockBackdropState();
}

class LockBackdropState extends ConsumerState<LockBackdrop>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<int>(0);
  LockScene? _scene;
  Duration _last = Duration.zero, _awake = Duration.zero;
  Timer? _nap;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  void _tick(Duration now) {
    final gone = now - _last;
    _last = now;
    _awake += gone;
    _scene?.advance(gone.inMicroseconds / 1e6);
    _frame.value++;
    if (_awake > LockBackdrop.restAfter) {
      _ticker.stop();
      return;
    }
    // Sit the next frame out; the ticker's clock runs on meanwhile. The head
    // unit draws about 76 times a second and wakes some 6 ms late: 20 ms
    // skipped three frames there as often as one, and 6 ms often none.
    _ticker.muted = true;
    _nap?.cancel();
    _nap = Timer(const Duration(milliseconds: 13), () {
      if (mounted) _ticker.muted = !TickerMode.valuesOf(context).enabled;
    });
  }

  /// Someone is there: carry on.
  void wake() {
    _awake = Duration.zero;
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  @override
  void dispose() {
    _nap?.cancel();
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scene = ref.watch(
      lockSceneProvider(ref.watch(dashLayoutProvider)),
    );
    final night = ref.watch(
      uiThemeProvider.select((t) => t.ink.computeLuminance() < .25),
    );
    _scene = scene;
    scene.setDigits(ref.watch(passcodeProvider.select((p) => p.enteredDigits.length)));
    ref.listen(passcodeProvider.select((p) => p.enteredDigits.length), (_, _) => wake());
    ref.listen(passcodeProvider.select((p) => p.failures), (_, _) => scene.wrong());
    return RepaintBoundary(
      child: CustomPaint(
        size: layoutSize,
        painter: _ScenePainter(scene, night, _frame),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.scene, this.night, Listenable frame) : super(repaint: frame);
  final LockScene scene;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / layoutSize.width, size.height / layoutSize.height);
    scene.draw(canvas, night);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene || old.night != night;
}
