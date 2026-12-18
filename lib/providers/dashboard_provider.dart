import 'package:flutter/foundation.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/dashboard_summary_model.dart';
import 'package:hydrostep/repositories/dashboard_repository.dart';

class DashboardProvider extends ChangeNotifier {
  DashboardProvider({DashboardRepository? dashboardRepository})
    : _dashboardRepository = dashboardRepository ?? DashboardRepository();

  final DashboardRepository _dashboardRepository;

  DashboardSummaryModel _summary = const DashboardSummaryModel();
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _hasLoaded = false;
  String? _errorMessage;
  String? _loadedUserId;
  DateTime? _lastUpdatedAt;
  int _requestToken = 0;
  bool _isDisposed = false;

  DashboardSummaryModel get summary => _summary;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  String? get loadedUserId => _loadedUserId;
  DateTime? get lastUpdatedAt => _lastUpdatedAt;

  Future<void> loadTodaySummary({
    required String userId,
    int fallbackWaterTargetMl = AppConstants.defaultDailyWaterTargetMl,
    int fallbackStepTarget = AppConstants.defaultDailyStepTarget,
    bool isRefresh = false,
  }) async {
    final currentToken = ++_requestToken;
    final isSwitchingUser = _loadedUserId != null && _loadedUserId != userId;

    if (isSwitchingUser) {
      _summary = DashboardSummaryModel(
        dailyWaterTargetMl: fallbackWaterTargetMl,
        dailyStepTarget: fallbackStepTarget,
      );
      _hasLoaded = false;
    }

    _errorMessage = null;
    if (isRefresh && _hasLoaded) {
      _isRefreshing = true;
    } else {
      _isLoading = true;
    }
    _safeNotifyListeners();

    try {
      final fetchedSummary = await _dashboardRepository.getTodaySummary(
        userId: userId,
        fallbackWaterTargetMl: fallbackWaterTargetMl,
        fallbackStepTarget: fallbackStepTarget,
      );

      if (currentToken != _requestToken || _isDisposed) {
        return;
      }

      _summary = fetchedSummary;
      _loadedUserId = userId;
      _hasLoaded = true;
      _lastUpdatedAt = DateTime.now();
    } on DashboardFailure catch (e) {
      if (currentToken != _requestToken || _isDisposed) {
        return;
      }
      _errorMessage = e.message;
    } catch (_) {
      if (currentToken != _requestToken || _isDisposed) {
        return;
      }
      _errorMessage = 'Gagal memuat ringkasan harian. Silakan coba lagi.';
    } finally {
      if (currentToken == _requestToken && !_isDisposed) {
        _isLoading = false;
        _isRefreshing = false;
        _safeNotifyListeners();
      }
    }
  }

  void syncTargets({int? dailyWaterTargetMl, int? dailyStepTarget}) {
    final nextWaterTarget = dailyWaterTargetMl != null && dailyWaterTargetMl > 0
        ? dailyWaterTargetMl
        : _summary.dailyWaterTargetMl;
    final nextStepTarget = dailyStepTarget != null && dailyStepTarget > 0
        ? dailyStepTarget
        : _summary.dailyStepTarget;

    if (nextWaterTarget == _summary.dailyWaterTargetMl &&
        nextStepTarget == _summary.dailyStepTarget) {
      return;
    }

    _summary = _summary.copyWith(
      dailyWaterTargetMl: nextWaterTarget,
      dailyStepTarget: nextStepTarget,
    );
    _safeNotifyListeners();
  }

  void applyWaterUpdate({
    required int todayWaterMl,
    int? waterLogsCount,
    int? dailyWaterTargetMl,
  }) {
    _summary = _summary.copyWith(
      todayWaterMl: todayWaterMl < 0 ? 0 : todayWaterMl,
      waterLogsCount: waterLogsCount,
      dailyWaterTargetMl: dailyWaterTargetMl != null && dailyWaterTargetMl > 0
          ? dailyWaterTargetMl
          : _summary.dailyWaterTargetMl,
    );
    _hasLoaded = true;
    _lastUpdatedAt = DateTime.now();
    _safeNotifyListeners();
  }

  void applyWorkoutUpdate({
    required int todayWorkoutDurationSeconds,
    required int todayStepsCount,
    int? workoutSessionsCount,
  }) {
    _summary = _summary.copyWith(
      todayWorkoutDurationSeconds: todayWorkoutDurationSeconds < 0
          ? 0
          : todayWorkoutDurationSeconds,
      todayStepsCount: todayStepsCount < 0 ? 0 : todayStepsCount,
      workoutSessionsCount: workoutSessionsCount,
    );
    _hasLoaded = true;
    _lastUpdatedAt = DateTime.now();
    _safeNotifyListeners();
  }

  void reset() {
    _requestToken++;
    _summary = const DashboardSummaryModel();
    _isLoading = false;
    _isRefreshing = false;
    _hasLoaded = false;
    _errorMessage = null;
    _loadedUserId = null;
    _lastUpdatedAt = null;
    _safeNotifyListeners();
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
