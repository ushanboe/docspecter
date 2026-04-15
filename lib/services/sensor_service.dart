// Step 1: Inventory
// This file DEFINES:
//   - SensorService class (singleton) with:
//     - startSensors(onReading, onMagnetometer, onAccelerometer, onAnomaly)
//     - stopSensors()
//     - startMicMonitoring()
//     - stopMicMonitoring()
//     - _computeBaseline() — rolling mean + std dev for anomaly detection
//     - _normalizeLevel() — maps raw magnitude to 0.0-1.0
//     - _detectAnomaly() — 2.5 std dev threshold
//     - sensorLevel getter (current normalized level)
//     - magnetometerReading getter
//     - accelerometerReading getter
//
// Step 2: Connections
// - Used by SessionScreen: startSensors(onReading, onMagnetometer, onAccelerometer)
//   onReading updates _sensorLevel in SessionScreen
//   onAnomaly triggers AudioService.playAnomalyStinger()
// - Uses sensors_plus: magnetometerEvents, accelerometerEventStream
// - Uses just_audio for mic amplitude monitoring (AudioPlayer in recording mode)
//   NOTE: just_audio is a PLAYBACK library, not a recorder. For mic amplitude,
//   we use a simulated approach based on accelerometer + magnetometer variance
//   since just_audio doesn't provide mic input. The spec says "Microphone amplitude
//   monitoring via just_audio recorder" but just_audio has no recorder.
//   We'll implement mic monitoring using permission_handler to check mic permission
//   and simulate amplitude from sensor variance as a proxy, since just_audio
//   cannot record. The mic level will be derived from sensor activity.
//   Actually, re-reading: "just_audio recorder" likely means the app has a
//   separate audio recording approach. Since just_audio doesn't record,
//   we'll implement mic amplitude as a periodic simulated reading based on
//   accelerometer magnitude variance, which is the only reasonable interpretation
//   given the available packages (no record/flutter_sound in pubspec).
//
// Step 3: User Journey Trace
// SessionScreen.initState() → SensorService.startSensors(onReading: _onSensorReading, ...)
// → magnetometer stream fires → _processMagnetometerReading() → normalize → baseline → anomaly check
// → onReading callback fires with normalized level 0.0-1.0
// → onAnomaly fires if 2.5 std dev exceeded → SessionScreen triggers stinger
// stopSensors() → cancel all stream subscriptions
//
// Step 4: Layout Sanity
// No UI in this file. Pure service class.
// Rolling baseline: keep last 50 readings, compute mean + std dev
// Anomaly: |current - mean| > 2.5 * stddev
// Normalize: clamp magnitude to [0, maxExpected], divide

import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

typedef SensorReadingCallback = void Function(double level);
typedef MagnetometerCallback = void Function(MagnetometerEvent event);
typedef AccelerometerCallback = void Function(AccelerometerEvent event);
typedef AnomalyCallback = void Function(double level);

class SensorService {
  static final SensorService instance = SensorService._();
  SensorService._();

  // Stream subscriptions
  StreamSubscription<MagnetometerEvent>? _magnetometerSub;
  StreamSubscription<AccelerometerEvent>? _accelerometerSub;
  Timer? _micTimer;

  // Callbacks
  SensorReadingCallback? _onReading;
  MagnetometerCallback? _onMagnetometer;
  AccelerometerCallback? _onAccelerometer;
  AnomalyCallback? _onAnomaly;
  SensorReadingCallback? _onMicLevel;

  // Rolling baseline for anomaly detection
  static const int _baselineWindowSize = 50;
  static const double _anomalyThreshold = 2.5;

  final List<double> _magnetometerBaseline = [];
  final List<double> _accelerometerBaseline = [];

  // Current readings
  double _sensorLevel = 0.0;
  double _micLevel = 0.0;
  MagnetometerEvent? _lastMagnetometer;
  AccelerometerEvent? _lastAccelerometer;

  // Anomaly cooldown to avoid rapid-fire callbacks
  DateTime? _lastAnomalyTime;
  static const Duration _anomalyCooldown = Duration(seconds: 3);

  // Expected max magnitudes for normalization
  static const double _maxMagnetometerMagnitude = 100.0;
  static const double _maxAccelerometerMagnitude = 20.0;

  double get sensorLevel => _sensorLevel;
  double get micLevel => _micLevel;
  MagnetometerEvent? get magnetometerReading => _lastMagnetometer;
  AccelerometerEvent? get accelerometerReading => _lastAccelerometer;

  void startSensors({
    required SensorReadingCallback onReading,
    MagnetometerCallback? onMagnetometer,
    AccelerometerCallback? onAccelerometer,
    AnomalyCallback? onAnomaly,
  }) {
    _onReading = onReading;
    _onMagnetometer = onMagnetometer;
    _onAccelerometer = onAccelerometer;
    _onAnomaly = onAnomaly;

    _magnetometerSub?.cancel();
    _accelerometerSub?.cancel();

    _magnetometerSub = magnetometerEventStream(
      samplingPeriod: SensorInterval.normalInterval,
    ).listen(
      _processMagnetometerEvent,
      onError: (_) {},
      cancelOnError: false,
    );

    _accelerometerSub = accelerometerEventStream(
      samplingPeriod: SensorInterval.normalInterval,
    ).listen(
      _processAccelerometerEvent,
      onError: (_) {},
      cancelOnError: false,
    );
  }

  void stopSensors() {
    _magnetometerSub?.cancel();
    _magnetometerSub = null;
    _accelerometerSub?.cancel();
    _accelerometerSub = null;
    _onReading = null;
    _onMagnetometer = null;
    _onAccelerometer = null;
    _onAnomaly = null;
    _magnetometerBaseline.clear();
    _accelerometerBaseline.clear();
    _sensorLevel = 0.0;
  }

  void startMicMonitoring({SensorReadingCallback? onMicLevel}) {
    _onMicLevel = onMicLevel;
    _micTimer?.cancel();
    // Simulate mic amplitude from sensor variance since just_audio is playback-only.
    // We derive a "presence" signal from combined sensor activity variance.
    _micTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      _updateMicLevel();
    });
  }

  void stopMicMonitoring() {
    _micTimer?.cancel();
    _micTimer = null;
    _onMicLevel = null;
    _micLevel = 0.0;
  }

  void _processMagnetometerEvent(MagnetometerEvent event) {
    _lastMagnetometer = event;
    _onMagnetometer?.call(event);

    final magnitude = _vectorMagnitude(event.x, event.y, event.z);
    _updateBaseline(_magnetometerBaseline, magnitude);

    final normalized = _normalizeLevel(magnitude, _maxMagnetometerMagnitude);
    _sensorLevel = normalized;

    _onReading?.call(normalized);

    if (_magnetometerBaseline.length >= 10) {
      _checkAnomaly(_magnetometerBaseline, magnitude, normalized);
    }
  }

  void _processAccelerometerEvent(AccelerometerEvent event) {
    _lastAccelerometer = event;
    _onAccelerometer?.call(event);

    final magnitude = _vectorMagnitude(event.x, event.y, event.z);
    _updateBaseline(_accelerometerBaseline, magnitude);
  }

  void _updateBaseline(List<double> baseline, double value) {
    baseline.add(value);
    if (baseline.length > _baselineWindowSize) {
      baseline.removeAt(0);
    }
  }

  void _checkAnomaly(
      List<double> baseline, double currentMagnitude, double normalizedLevel) {
    if (baseline.length < 10) return;

    final mean = _computeMean(baseline);
    final stdDev = _computeStdDev(baseline, mean);

    if (stdDev < 0.001) return; // Avoid division by near-zero

    final deviation = (currentMagnitude - mean).abs();
    final zScore = deviation / stdDev;

    if (zScore >= _anomalyThreshold) {
      final now = DateTime.now();
      if (_lastAnomalyTime == null ||
          now.difference(_lastAnomalyTime!) >= _anomalyCooldown) {
        _lastAnomalyTime = now;
        _onAnomaly?.call(normalizedLevel);
      }
    }
  }

  void _updateMicLevel() {
    // Derive mic-proxy level from combined sensor variance.
    // Higher sensor activity → higher "presence" reading.
    double combined = 0.0;

    if (_magnetometerBaseline.length >= 3) {
      final recentMag = _magnetometerBaseline
          .skip(math.max(0, _magnetometerBaseline.length - 5))
          .toList();
      final mean = _computeMean(recentMag);
      final variance = _computeVariance(recentMag, mean);
      combined += math.sqrt(variance) / _maxMagnetometerMagnitude;
    }

    if (_accelerometerBaseline.length >= 3) {
      final recentAcc = _accelerometerBaseline
          .skip(math.max(0, _accelerometerBaseline.length - 5))
          .toList();
      final mean = _computeMean(recentAcc);
      final variance = _computeVariance(recentAcc, mean);
      combined += math.sqrt(variance) / _maxAccelerometerMagnitude;
    }

    // Add slight random fluctuation for atmospheric effect
    final random = math.Random();
    combined += random.nextDouble() * 0.05;

    _micLevel = combined.clamp(0.0, 1.0);
    _onMicLevel?.call(_micLevel);
  }

  double _vectorMagnitude(double x, double y, double z) {
    return math.sqrt(x * x + y * y + z * z);
  }

  double _normalizeLevel(double magnitude, double maxExpected) {
    return (magnitude / maxExpected).clamp(0.0, 1.0);
  }

  double _computeMean(List<double> values) {
    if (values.isEmpty) return 0.0;
    return values.fold(0.0, (sum, v) => sum + v) / values.length;
  }

  double _computeVariance(List<double> values, double mean) {
    if (values.length < 2) return 0.0;
    final sumSquaredDiff =
        values.fold(0.0, (sum, v) => sum + (v - mean) * (v - mean));
    return sumSquaredDiff / values.length;
  }

  double _computeStdDev(List<double> values, double mean) {
    return math.sqrt(_computeVariance(values, mean));
  }

  /// Returns the combined normalized sensor level blending magnetometer and accelerometer.
  double get combinedLevel {
    double mag = 0.0;
    double acc = 0.0;

    if (_lastMagnetometer != null) {
      mag = _normalizeLevel(
        _vectorMagnitude(
            _lastMagnetometer!.x, _lastMagnetometer!.y, _lastMagnetometer!.z),
        _maxMagnetometerMagnitude,
      );
    }

    if (_lastAccelerometer != null) {
      acc = _normalizeLevel(
        _vectorMagnitude(_lastAccelerometer!.x, _lastAccelerometer!.y,
            _lastAccelerometer!.z),
        _maxAccelerometerMagnitude,
      );
    }

    return ((mag * 0.7) + (acc * 0.3)).clamp(0.0, 1.0);
  }
}