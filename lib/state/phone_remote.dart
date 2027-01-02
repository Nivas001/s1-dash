import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../layouts/dash_layout.dart';
import '../models/vehicle_data.dart';
import '../providers/mock_provider.dart';
import '../services/analytics_logger.dart';
import '../services/prefs_service.dart';
import 'passcode_state.dart';
import 'prompt_surface.dart';

/// Requests from the rider's phone (`PhoneRemote.kt`). Each one that touches
/// the vehicle needs the scooter's PIN, checked by the scooter, and goes
/// through the same methods and the same stopped checks as the buttons here.
/// "Done" is only ever answered on the vehicle's own report.
final phoneRemoteProvider = NotifierProvider<PhoneRemote, void>(PhoneRemote.new);

class PhoneRemote extends Notifier<void> {
  static const channel = MethodChannel('in.abhijithvijayan.opendash.remote');

  /// The verify-only check spends none of the scooter's own attempts, so
  /// guesses from the phone are counted here, and kept across a restart.
  static const maxWrong = 5;
  static const pause = Duration(minutes: 5);
  static const unlockWait = Duration(seconds: 8);
  static const lockWait = Duration(seconds: 17);
  static const bootWait = Duration(seconds: 6);

  bool _busy = false;

  @override
  void build() {
    channel.setMethodCallHandler((call) async => switch (call.method) {
          'state' => stateNow(),
          'act' => await act(call.arguments as Map),
          _ => throw MissingPluginException(),
        });
    ref.onDispose(() => channel.setMethodCallHandler(null));
  }

  VehicleData get _v => ref.read(vehicleProvider);

  Map<String, Object?> stateNow() {
    final v = _v;
    return {
      'ok': true,
      'v': 1,
      'connected': v.hhmisConnected,
      'locked': v.locked,
      'stopped': v.provenStopped,
      'boot': v.trunkStateKnown ? (v.trunkOpen ? 'open' : 'closed') : null,
      'stand': v.sideStand,
      'layout': ref.read(dashLayoutProvider).name,
      'layouts': [for (final l in DashLayout.values) l.name],
      'paused': _pausedFor().inSeconds,
    };
  }

  Duration _pausedFor() {
    final left = DateTime.fromMillisecondsSinceEpoch(PrefsService.getInt(PrefsKeys.phoneRemotePause, 0))
        .difference(DateTime.now());
    // The head unit's clock can jump by years; never wait longer than one pause.
    return left.isNegative ? Duration.zero : (left > pause ? pause : left);
  }

  static Map<String, Object?> _no(String why, [Map<String, Object?> more = const {}]) => {'ok': false, 'why': why, ...more};

  Future<Map<String, Object?>> act(Map<Object?, Object?> a) async {
    final what = '${a['do']}';
    if (_busy) return _no('busy');
    _busy = true;
    try {
      final r = await _act(what, '${a['pin'] ?? ''}', '${a['arg'] ?? ''}');
      logEvent('safety', 'phone_remote', {'do': what, 'ok': r['ok'], 'why': r['why']});
      return {...stateNow(), ...r};
    } finally {
      _busy = false;
    }
  }

  Future<Map<String, Object?>> _act(String what, String pin, String arg) async {
    final v = _v;
    if (!v.hhmisConnected) return _no('no_vehicle');
    if (!v.provenStopped) return _no('moving');
    final vehicle = ref.read(vehicleProvider.notifier);
    switch (what) {
      case 'layout':
        final l = DashLayout.values.asNameMap()[arg];
        if (l == null) return _no('unknown');
        ref.read(dashLayoutProvider.notifier).select(l);
        return {'ok': true};
      case 'unlock':
        if (!v.locked) return {'ok': true};
        if (ref.read(passcodeProvider).lockedOut) return _no('paused');
        final no = await _checkPin(pin, () async {
          final (ok, left) = await vehicle.verifyPasscode(pin);
          return left == VehicleNotifier.passcodeNoAnswer ? null : ok;
        });
        if (no != null) return no;
        // The scooter also says "right" while its controller sleeps, and then
        // never unlocks.
        return await _until((v) => !v.locked, unlockWait) ? {'ok': true} : _no('unconfirmed');
      case 'lock':
      case 'boot':
        if (what == 'lock' && v.locked) return {'ok': true};
        if (what == 'boot' && v.locked) return _no('locked');
        if (what == 'boot' && v.trunkStateKnown && v.trunkOpen) return {'ok': true};
        if (!ref.read(promptSurfaceVisibleProvider)) return _no('screen');
        final no = await _checkPin(pin, () async => vehicle.checkPasscode(pin));
        if (no != null) return no;
        // The PIN check takes a moment; the scooter may have moved off.
        if (!_v.provenStopped) return _no('moving');
        if (what == 'lock') {
          vehicle.lockScooter();
          return await _until((v) => v.locked, lockWait) ? {'ok': true} : _no('unconfirmed');
        }
        if (_v.locked) return _no('locked');
        final known = _v.trunkStateKnown;
        vehicle.openTrunk();
        return await _until((v) => v.trunkStateKnown && v.trunkOpen, bootWait)
            ? {'ok': true}
            : _no(known ? 'unconfirmed' : 'sent');
    }
    return _no('unknown');
  }

  /// Null when the PIN is right, else the answer to give.
  Future<Map<String, Object?>?> _checkPin(String pin, Future<bool?> Function() check) async {
    if (_pausedFor() > Duration.zero) return _no('paused');
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) return _no('pin');
    final right = await check();
    if (right == null) return _no('no_answer');
    if (right) {
      PrefsService.setInt(PrefsKeys.phoneRemoteWrong, 0);
      return null;
    }
    final wrong = PrefsService.getInt(PrefsKeys.phoneRemoteWrong, 0) + 1;
    PrefsService.setInt(PrefsKeys.phoneRemoteWrong, wrong >= maxWrong ? 0 : wrong);
    if (wrong >= maxWrong) {
      PrefsService.setInt(PrefsKeys.phoneRemotePause, DateTime.now().add(pause).millisecondsSinceEpoch);
      return _no('paused');
    }
    return _no('pin', {'left': maxWrong - wrong});
  }

  Future<bool> _until(bool Function(VehicleData) test, Duration limit) {
    if (test(_v)) return Future.value(true);
    final done = Completer<bool>();
    final sub = ref.listen(vehicleProvider, (_, v) {
      if (test(v) && !done.isCompleted) done.complete(true);
    });
    final timer = Timer(limit, () {
      if (!done.isCompleted) done.complete(false);
    });
    return done.future.whenComplete(() {
      sub.close();
      timer.cancel();
    });
  }
}
