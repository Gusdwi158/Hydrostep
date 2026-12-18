import 'dart:math' as math;

import 'package:hydrostep/core/utils/app_constants.dart';

class DashboardSummaryModel {
  const DashboardSummaryModel({
    this.todayWaterMl = 0,
    this.dailyWaterTargetMl = AppConstants.defaultDailyWaterTargetMl,
    this.waterLogsCount = 0,
    this.todayWorkoutDurationSeconds = 0,
    this.todayStepsCount = 0,
    this.dailyStepTarget = AppConstants.defaultDailyStepTarget,
    this.workoutSessionsCount = 0,
  });

  final int todayWaterMl;
  final int dailyWaterTargetMl;
  final int waterLogsCount;
  final int todayWorkoutDurationSeconds;
  final int todayStepsCount;
  final int dailyStepTarget;
  final int workoutSessionsCount;

  double get waterProgress {
    if (dailyWaterTargetMl <= 0) {
      return 0;
    }
    return (todayWaterMl / dailyWaterTargetMl).clamp(0.0, 1.0);
  }

  int get waterPercentage {
    if (dailyWaterTargetMl <= 0) {
      return 0;
    }
    return ((todayWaterMl / dailyWaterTargetMl) * 100).round();
  }

  int get remainingWaterMl => math.max(0, dailyWaterTargetMl - todayWaterMl);

  bool get isWaterTargetReached =>
      dailyWaterTargetMl > 0 && todayWaterMl >= dailyWaterTargetMl;

  double get stepProgress {
    if (dailyStepTarget <= 0) {
      return 0;
    }
    return (todayStepsCount / dailyStepTarget).clamp(0.0, 1.0);
  }

  int get stepPercentage {
    if (dailyStepTarget <= 0) {
      return 0;
    }
    return ((todayStepsCount / dailyStepTarget) * 100).round();
  }

  int get remainingSteps => math.max(0, dailyStepTarget - todayStepsCount);

  bool get isStepTargetReached =>
      dailyStepTarget > 0 && todayStepsCount >= dailyStepTarget;

  bool get hasWaterActivity => todayWaterMl > 0 || waterLogsCount > 0;

  bool get hasWorkoutActivity =>
      workoutSessionsCount > 0 ||
      todayWorkoutDurationSeconds > 0 ||
      todayStepsCount > 0;

  bool get isEmpty => !hasWaterActivity && !hasWorkoutActivity;

  DashboardSummaryModel copyWith({
    int? todayWaterMl,
    int? dailyWaterTargetMl,
    int? waterLogsCount,
    int? todayWorkoutDurationSeconds,
    int? todayStepsCount,
    int? dailyStepTarget,
    int? workoutSessionsCount,
  }) {
    return DashboardSummaryModel(
      todayWaterMl: todayWaterMl ?? this.todayWaterMl,
      dailyWaterTargetMl: dailyWaterTargetMl ?? this.dailyWaterTargetMl,
      waterLogsCount: waterLogsCount ?? this.waterLogsCount,
      todayWorkoutDurationSeconds:
          todayWorkoutDurationSeconds ?? this.todayWorkoutDurationSeconds,
      todayStepsCount: todayStepsCount ?? this.todayStepsCount,
      dailyStepTarget: dailyStepTarget ?? this.dailyStepTarget,
      workoutSessionsCount: workoutSessionsCount ?? this.workoutSessionsCount,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DashboardSummaryModel &&
        other.todayWaterMl == todayWaterMl &&
        other.dailyWaterTargetMl == dailyWaterTargetMl &&
        other.waterLogsCount == waterLogsCount &&
        other.todayWorkoutDurationSeconds == todayWorkoutDurationSeconds &&
        other.todayStepsCount == todayStepsCount &&
        other.dailyStepTarget == dailyStepTarget &&
        other.workoutSessionsCount == workoutSessionsCount;
  }

  @override
  int get hashCode => Object.hash(
    todayWaterMl,
    dailyWaterTargetMl,
    waterLogsCount,
    todayWorkoutDurationSeconds,
    todayStepsCount,
    dailyStepTarget,
    workoutSessionsCount,
  );
}
