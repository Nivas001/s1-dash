import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/state/cruise_watch.dart';

void main() {
  test('a press that does not engage toasts after the arm window', () {
    final w = CruiseWatch();
    expect(w.onUpdate(pressed: false, engaged: false, availability: 4, nowMs: 0), isNull);
    expect(w.onUpdate(pressed: true, engaged: false, availability: 4, nowMs: 0), isNull);
    expect(w.onUpdate(pressed: true, engaged: false, availability: 4, nowMs: 1499), isNull);
    expect(w.onUpdate(pressed: true, engaged: false, availability: 4, nowMs: 1500), 'Cruise unavailable');
  });

  test('message is reason-aware per availability ordinal', () {
    String? fire(int? a) {
      final w = CruiseWatch();
      w.onUpdate(pressed: true, engaged: false, availability: a, nowMs: 0);
      return w.onUpdate(pressed: true, engaged: false, availability: a, nowMs: 1500);
    }

    expect(fire(2), 'Cruise not available in this mode');
    expect(fire(3), 'Cruise: speed out of range');
    expect(fire(4), 'Cruise unavailable');
    expect(fire(null), 'Cruise unavailable');
  });

  test('cruise engaging within the window cancels the toast', () {
    final w = CruiseWatch();
    w.onUpdate(pressed: true, engaged: false, availability: 0, nowMs: 0);
    expect(w.onUpdate(pressed: true, engaged: true, availability: 1, nowMs: 800), isNull);
    expect(w.onUpdate(pressed: true, engaged: true, availability: 1, nowMs: 1500), isNull);
    expect(w.onUpdate(pressed: true, engaged: true, availability: 1, nowMs: 3000), isNull);
  });

  test('a press while cruise is active (disengage) never toasts', () {
    final w = CruiseWatch();
    w.onUpdate(pressed: false, engaged: true, availability: 1, nowMs: 0);
    expect(w.onUpdate(pressed: true, engaged: true, availability: 1, nowMs: 10), isNull);
    expect(w.onUpdate(pressed: true, engaged: false, availability: 4, nowMs: 2000), isNull);
  });

  test('a burst of presses within the cooldown yields one toast', () {
    final w = CruiseWatch();
    // first press -> toast
    w.onUpdate(pressed: true, engaged: false, availability: 4, nowMs: 0);
    expect(w.onUpdate(pressed: true, engaged: false, availability: 4, nowMs: 1500), 'Cruise unavailable');
    // release, press again well within the 5s cooldown
    w.onUpdate(pressed: false, engaged: false, availability: 4, nowMs: 2000);
    w.onUpdate(pressed: true, engaged: false, availability: 4, nowMs: 2100);
    expect(w.onUpdate(pressed: true, engaged: false, availability: 4, nowMs: 3600), isNull);
  });

  test('no press, no toast', () {
    final w = CruiseWatch();
    expect(w.onUpdate(pressed: false, engaged: false, availability: 4, nowMs: 5000), isNull);
    expect(w.onUpdate(pressed: false, engaged: false, availability: 4, nowMs: 9000), isNull);
  });

  group('CruiseSignal', () {
    test('taking hold and letting go each show once', () {
      final s = CruiseSignal();
      expect(s.onUpdate(engaged: false, speed: 40, reverse: false), isNull);
      expect(s.onUpdate(engaged: true, speed: 40, reverse: false), isTrue);
      expect(s.onUpdate(engaged: true, speed: 41, reverse: false), isNull);
      expect(s.onUpdate(engaged: false, speed: 41, reverse: false), isFalse);
      expect(s.onUpdate(engaged: false, speed: 41, reverse: false), isNull);
    });

    test('a bit that is always set never shows cruise, moving off included', () {
      final s = CruiseSignal();
      for (final speed in [0, 0, 5, 40, 0, 30]) {
        expect(s.onUpdate(engaged: true, speed: speed, reverse: false), isNull);
      }
    });

    test('stopping or reversing ends it', () {
      for (final reverse in [false, true]) {
        final s = CruiseSignal();
        s.onUpdate(engaged: false, speed: 40, reverse: false);
        s.onUpdate(engaged: true, speed: 40, reverse: false);
        expect(s.onUpdate(engaged: true, speed: reverse ? 3 : 0, reverse: reverse), isFalse);
      }
    });
  });
}
