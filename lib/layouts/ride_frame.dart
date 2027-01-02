import '../models/vehicle_data.dart';
import '../widgets/gauges/power_bar.dart';

/// The five looks a layout switches between: the four drive modes, and
/// reverse, which the scooter reports apart from the drive mode.
enum RideMode { eco, normal, sport, hyper, reverse }

/// Everything a full layout draws, read from [VehicleData] once per change.
/// Layouts never read the vehicle themselves, so a layout cannot do anything
/// but draw.
class RideFrame {
  const RideFrame({
    this.speed = 0,
    this.mode = RideMode.normal,
    this.modeLabel = 'NORMAL',
    this.battery = 0,
    this.batteryKnown = false,
    this.range = 0,
    this.rangeKnown = false,
    this.odometerKm = 0,
    this.tripKm = 0,
    this.powerKw = 0,
    this.powerFraction = 0,
    this.regen = false,
    this.turnLeft = false,
    this.turnRight = false,
    this.lowBeam = false,
    this.highBeam = false,
    this.hillHold = false,
    this.parked = true,
    this.sideStand = false,
    this.motorTemp = 0,
    this.stale = false,
    this.cruise = false,
    this.cruiseSet = 0,
  });

  final double speed;
  final RideMode mode;
  final String modeLabel;
  final int battery;
  final bool batteryKnown;
  final int range;
  final bool rangeKnown;
  final double odometerKm;
  final double tripKm;

  /// Shown kW: positive out, negative regen.
  final double powerKw;

  /// 0..1 of the power or regen limit, as the standard power bar fills.
  final double powerFraction;
  final bool regen;
  final bool turnLeft;
  final bool turnRight;
  final bool lowBeam;
  final bool highBeam;
  final bool hillHold;
  final bool parked;
  final bool sideStand;
  final int motorTemp;

  /// The scooter has stopped sending: values may be old.
  final bool stale;

  /// Cruise is holding the speed, and the km/h it was set at (0 unknown).
  final bool cruise;
  final int cruiseSet;

  bool get reverse => mode == RideMode.reverse;
}

RideFrame rideFrameOf(VehicleData v) {
  final mode = v.reverse
      ? RideMode.reverse
      : switch (v.driveMode) {
          DriveMode.eco => RideMode.eco,
          DriveMode.normal => RideMode.normal,
          DriveMode.sport => RideMode.sport,
          DriveMode.hyper => RideMode.hyper,
        };
  return RideFrame(
    speed: v.speed.toDouble(),
    mode: mode,
    modeLabel: v.reverse ? 'REVERSE' : v.driveMode.label,
    battery: v.batterySoc,
    batteryKnown: v.socSeen,
    range: v.range,
    rangeKnown: v.rangeSeen,
    odometerKm: v.odometerM > 0 ? v.odometerM / 1000 : v.odometer.toDouble(),
    tripKm: v.tripMeter,
    powerKw: v.power,
    powerFraction: powerBarFraction(
      v.power,
      maxPower: powerBarMaxFor(v),
      maxRegen: regenBarMaxFor(v),
    ),
    regen: v.power < 0,
    turnLeft: v.turnLeft,
    turnRight: v.turnRight,
    lowBeam: v.lowBeam,
    highBeam: v.highBeam,
    hillHold: v.hillHoldActive && v.speed == 0,
    parked: v.vehicleState == VehicleState.parked,
    sideStand: v.sideStand,
    motorTemp: v.motorTemp,
    stale: v.hhmisStale,
    cruise: v.cruiseMode == CruiseMode.active && !v.reverse,
    cruiseSet: v.cruiseSetSpeed,
  );
}
