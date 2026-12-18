import 'dart:math' as math;

class WorkoutStepDetector {
  WorkoutStepDetector({
    this.stepThreshold = 1.8,
    this.minStepInterval = const Duration(milliseconds: 300),
  });

  final double stepThreshold;
  final Duration minStepInterval;

  double? _gravityBaseline;
  DateTime? _lastStepTimestamp;

  bool processSample({
    required double x,
    required double y,
    required double z,
    DateTime? timestamp,
  }) {
    final now = timestamp ?? DateTime.now();
    final magnitude = math.sqrt((x * x) + (y * y) + (z * z));

    final currentBaseline = _gravityBaseline;
    if (currentBaseline == null) {
      _gravityBaseline = magnitude;
      return false;
    }

    final updatedBaseline = (0.8 * currentBaseline) + (0.2 * magnitude);
    _gravityBaseline = updatedBaseline;
    final dynamicDelta = (magnitude - updatedBaseline).abs();

    if (dynamicDelta < stepThreshold) {
      return false;
    }

    final lastStep = _lastStepTimestamp;
    if (lastStep != null && now.difference(lastStep) < minStepInterval) {
      return false;
    }

    _lastStepTimestamp = now;
    return true;
  }

  void reset() {
    _gravityBaseline = null;
    _lastStepTimestamp = null;
  }
}
