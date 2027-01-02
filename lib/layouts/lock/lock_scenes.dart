import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dash_layout.dart';
import 'lock_scene.dart';
import 'lock_scenes_light.dart';
import 'lock_scenes_story.dart';
import 'lock_scenes_world.dart';

/// A fresh lock screen for [layout].
LockScene lockSceneFor(DashLayout layout) => switch (layout) {
  DashLayout.standard => DialLock(),
  DashLayout.ember => EmberLock(),
  DashLayout.pulse => PulseLock(),
  DashLayout.blades => BladesLock(),
  DashLayout.ribbon => RibbonLock(),
  DashLayout.warp => WarpLock(),
  DashLayout.terrain => TerrainLock(),
  DashLayout.dragon => DragonLock(),
  DashLayout.mixtape => MixtapeLock(),
  DashLayout.roar => RoarLock(),
  DashLayout.departures => DeparturesLock(),
  DashLayout.turbo => TurboLock(),
  DashLayout.wave => WaveLock(),
  DashLayout.hole => HoleLock(),
  DashLayout.truck => TruckLock(),
  DashLayout.pinball => PinballLock(),
  DashLayout.other => OtherLock(),
  DashLayout.duck => DuckLock(),
};

/// The scene on the lock screen, handed over to the unlock animation, and
/// let go of once neither is showing.
final lockSceneProvider = Provider.autoDispose
    .family<LockScene, DashLayout>((ref, layout) {
      final scene = lockSceneFor(layout);
      ref.onDispose(scene.dispose);
      return scene;
    });
