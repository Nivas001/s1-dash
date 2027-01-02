/// Follows the motor controller's own "cruise is holding" bit (CAN 0x113), for
/// when the scooter's service does not pass cruise on to the dash.
///
/// Only a change counts. The bit has not been compared with a ride yet, so one
/// that is set from the first frame and never moves says nothing, and cruise
/// cannot be holding a speed at a standstill or in reverse.
class CruiseSignal {
  bool? _prev;
  bool _shown = false;

  /// The cruise on screen came from this signal.
  bool get shown => _shown;

  /// True when cruise just took hold, false when it just let go of a cruise
  /// this signal had shown, null for no change.
  bool? onUpdate({required bool engaged, required int speed, required bool reverse}) {
    final on = engaged && speed > 0 && !reverse;
    final was = _prev;
    // Moving off or leaving reverse must not make a stuck bit look like a change.
    _prev = engaged;
    if (!_shown && on && was == false) {
      _shown = true;
      return true;
    }
    if (_shown && !on) {
      _shown = false;
      return false;
    }
    return null;
  }

  void reset() {
    _prev = null;
    _shown = false;
  }
}

/// Detects a cruise-control press that fails to engage, so the dash can tell
/// the rider why nothing happened. The press and engagement come from CAN
/// (`LiveInputs`); cruise itself is owned by the VCU, which OpenDash cannot
/// command. Timestamp-based, no timers: the caller runs [onUpdate] on each
/// vehicle update.
class CruiseWatch {
  static const armWindowMs = 1500;
  static const cooldownMs = 5000;

  bool _prevPressed = false;
  int? _pendingSinceMs;
  int _lastToastMs = -cooldownMs;

  /// Returns a toast message when a press has gone [armWindowMs] without
  /// engaging (and the cooldown has passed), otherwise null.
  String? onUpdate({
    required bool pressed,
    required bool engaged,
    int? availability,
    required int nowMs,
  }) {
    // While cruise is active a press means "turn it off" — never a failure.
    if (engaged) {
      _pendingSinceMs = null;
      _prevPressed = pressed;
      return null;
    }
    if (pressed && !_prevPressed) _pendingSinceMs = nowMs;
    _prevPressed = pressed;

    final since = _pendingSinceMs;
    if (since != null && nowMs - since >= armWindowMs) {
      _pendingSinceMs = null;
      if (nowMs - _lastToastMs >= cooldownMs) {
        _lastToastMs = nowMs;
        return _message(availability);
      }
    }
    return null;
  }

  String _message(int? availability) => switch (availability) {
        2 => 'Cruise not available in this mode',
        3 => 'Cruise: speed out of range',
        _ => 'Cruise unavailable',
      };
}
