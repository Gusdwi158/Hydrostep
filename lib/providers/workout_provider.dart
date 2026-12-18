import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/workout_log_model.dart';
import 'package:hydrostep/repositories/workout_repository.dart';

class WorkoutProvider extends ChangeNotifier {
  WorkoutProvider({WorkoutRepository? workoutRepository})
    : _workoutRepository = workoutRepository ?? WorkoutRepository(),
      _selectedDate = _normalizeDate(DateTime.now());

  final WorkoutRepository _workoutRepository;

  List<WorkoutLogModel> _logs = <WorkoutLogModel>[];
  List<WorkoutLogModel> _historyLogs = <WorkoutLogModel>[];
  int _dailyStepTarget = AppConstants.defaultDailyStepTarget;
  DateTime _selectedDate;
  String? _historyFilterActivityType;
  bool _isLoading = false;
  bool _isHistoryLoading = false;
  bool _isSubmitting = false;
  bool _isUploadingPhoto = false;
  bool _hasLoaded = false;
  bool _hasHistoryLoaded = false;
  String? _errorMessage;
  String? _historyErrorMessage;
  String? _loadedUserId;
  int _requestToken = 0;
  int _historyRequestToken = 0;
  bool _isDisposed = false;

  List<WorkoutLogModel> get logs => List<WorkoutLogModel>.unmodifiable(_logs);
  List<WorkoutLogModel> get historyLogs =>
      List<WorkoutLogModel>.unmodifiable(_historyLogs);
  int get dailyStepTarget => _dailyStepTarget;
  DateTime get selectedDate => _selectedDate;
  String? get historyFilterActivityType => _historyFilterActivityType;
  bool get isLoading => _isLoading;
  bool get isHistoryLoading => _isHistoryLoading;
  bool get isSubmitting => _isSubmitting;
  bool get isUploadingPhoto => _isUploadingPhoto;
  bool get hasLoaded => _hasLoaded;
  bool get hasHistoryLoaded => _hasHistoryLoaded;
  String? get errorMessage => _errorMessage;
  String? get historyErrorMessage => _historyErrorMessage;
  String? get loadedUserId => _loadedUserId;

  int get totalDurationSeconds {
    var total = 0;
    for (final log in _logs) {
      if (log.durationSeconds > 0) {
        total += log.durationSeconds;
      }
    }
    return total;
  }

  int get totalStepsCount {
    var total = 0;
    for (final log in _logs) {
      if (log.stepsCount > 0) {
        total += log.stepsCount;
      }
    }
    return total;
  }

  int get sessionsCount => _logs.length;

  double get stepProgress {
    if (_dailyStepTarget <= 0) {
      return 0;
    }
    return (totalStepsCount / _dailyStepTarget).clamp(0.0, 1.0);
  }

  int get stepPercentage {
    if (_dailyStepTarget <= 0) {
      return 0;
    }
    return ((totalStepsCount / _dailyStepTarget) * 100).round();
  }

  int get remainingSteps => math.max(0, _dailyStepTarget - totalStepsCount);

  bool get isStepTargetReached =>
      _dailyStepTarget > 0 && totalStepsCount >= _dailyStepTarget;

  Future<void> loadWorkoutData({
    required String userId,
    DateTime? date,
    int fallbackStepTarget = AppConstants.defaultDailyStepTarget,
  }) async {
    final targetDate = _normalizeDate(date ?? _selectedDate);
    final currentToken = ++_requestToken;
    final isSwitchingUser = _loadedUserId != null && _loadedUserId != userId;

    if (isSwitchingUser) {
      _logs = <WorkoutLogModel>[];
      _historyLogs = <WorkoutLogModel>[];
      _dailyStepTarget = fallbackStepTarget > 0
          ? fallbackStepTarget
          : AppConstants.defaultDailyStepTarget;
      _hasLoaded = false;
      _hasHistoryLoaded = false;
      _historyErrorMessage = null;
      _historyFilterActivityType = null;
    }

    _selectedDate = targetDate;
    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _workoutRepository.getWorkoutLogs(userId: userId, date: targetDate),
        _workoutRepository.getDailyStepTarget(
          userId: userId,
          fallbackTarget: fallbackStepTarget,
        ),
      ]);

      if (currentToken != _requestToken || _isDisposed) {
        return;
      }

      final fetchedLogs = List<WorkoutLogModel>.from(
        results[0] as List<WorkoutLogModel>,
      )..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));

      _logs = fetchedLogs;
      _dailyStepTarget = results[1] as int;
      _loadedUserId = userId;
      _hasLoaded = true;
    } on WorkoutFailure catch (e) {
      if (currentToken != _requestToken || _isDisposed) {
        return;
      }
      _errorMessage = e.message;
    } catch (_) {
      if (currentToken != _requestToken || _isDisposed) {
        return;
      }
      _errorMessage = 'Gagal memuat data olahraga. Silakan coba lagi.';
    } finally {
      if (currentToken == _requestToken && !_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<void> loadWorkoutHistory({
    required String userId,
    String? activityType,
  }) async {
    final normalizedFilter = _normalizeActivityFilter(activityType);
    final currentToken = ++_historyRequestToken;
    final isSwitchingUser = _loadedUserId != null && _loadedUserId != userId;

    if (isSwitchingUser) {
      _historyLogs = <WorkoutLogModel>[];
      _hasHistoryLoaded = false;
    }

    _historyFilterActivityType = normalizedFilter;
    _isHistoryLoading = true;
    _historyErrorMessage = null;
    _safeNotifyListeners();

    try {
      final fetchedLogs = await _workoutRepository.getWorkoutLogs(
        userId: userId,
        activityType: normalizedFilter,
      );

      if (currentToken != _historyRequestToken || _isDisposed) {
        return;
      }

      final sortedLogs = List<WorkoutLogModel>.from(fetchedLogs)
        ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
      _historyLogs = sortedLogs;
      _loadedUserId = userId;
      _hasHistoryLoaded = true;
    } on WorkoutFailure catch (e) {
      if (currentToken != _historyRequestToken || _isDisposed) {
        return;
      }
      _historyErrorMessage = e.message;
    } catch (_) {
      if (currentToken != _historyRequestToken || _isDisposed) {
        return;
      }
      _historyErrorMessage =
          'Gagal memuat riwayat olahraga. Silakan coba lagi.';
    } finally {
      if (currentToken == _historyRequestToken && !_isDisposed) {
        _isHistoryLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<void> setHistoryActivityFilter({
    required String userId,
    String? activityType,
  }) async {
    await loadWorkoutHistory(userId: userId, activityType: activityType);
  }

  Future<String?> uploadWorkoutPhoto({
    required String userId,
    required File imageFile,
    String? fileName,
  }) async {
    _isUploadingPhoto = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      return await _workoutRepository.uploadWorkoutPhoto(
        userId: userId,
        imageFile: imageFile,
        fileName: fileName,
      );
    } on WorkoutFailure catch (e) {
      if (!_isDisposed) {
        _errorMessage = e.message;
      }
      return null;
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = 'Gagal mengunggah foto olahraga. Silakan coba lagi.';
      }
      return null;
    } finally {
      if (!_isDisposed) {
        _isUploadingPhoto = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<String?> uploadWorkoutPhotoBytes({
    required String userId,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) async {
    _isUploadingPhoto = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      return await _workoutRepository.uploadWorkoutPhotoBytes(
        userId: userId,
        bytes: bytes,
        fileName: fileName,
        contentType: contentType,
      );
    } on WorkoutFailure catch (e) {
      if (!_isDisposed) {
        _errorMessage = e.message;
      }
      return null;
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = 'Gagal mengunggah foto olahraga. Silakan coba lagi.';
      }
      return null;
    } finally {
      if (!_isDisposed) {
        _isUploadingPhoto = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<bool> addWorkoutLog({
    required String userId,
    required String activityType,
    required int durationSeconds,
    int stepsCount = 0,
    File? photoFile,
    Uint8List? photoBytes,
    String? photoFileName,
    String? photoUrl,
    String? note,
    DateTime? loggedAt,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      var resolvedPhotoUrl = photoUrl;
      if ((resolvedPhotoUrl == null || resolvedPhotoUrl.trim().isEmpty) &&
          (photoFile != null || photoBytes != null)) {
        _isUploadingPhoto = true;
        _safeNotifyListeners();

        try {
          if (photoBytes != null) {
            resolvedPhotoUrl = await _workoutRepository.uploadWorkoutPhotoBytes(
              userId: userId,
              bytes: photoBytes,
              fileName: photoFileName ?? 'workout.jpg',
            );
          } else if (photoFile != null) {
            resolvedPhotoUrl = await _workoutRepository.uploadWorkoutPhoto(
              userId: userId,
              imageFile: photoFile,
              fileName: photoFileName,
            );
          }
        } finally {
          _isUploadingPhoto = false;
          _safeNotifyListeners();
        }
      }

      final created = await _workoutRepository.addWorkoutLog(
        userId: userId,
        activityType: activityType,
        durationSeconds: durationSeconds,
        stepsCount: stepsCount,
        photoUrl: resolvedPhotoUrl,
        note: note,
        loggedAt: loggedAt,
      );

      if (_isDisposed) {
        return true;
      }

      if (_isSameDate(created.loggedAt, _selectedDate)) {
        _logs = <WorkoutLogModel>[created, ..._logs]
          ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
      }

      if (_hasHistoryLoaded && _matchesHistoryFilter(created)) {
        _historyLogs = <WorkoutLogModel>[created, ..._historyLogs]
          ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
      }

      _loadedUserId = userId;
      _hasLoaded = true;
      return true;
    } on WorkoutFailure catch (e) {
      if (!_isDisposed) {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = 'Gagal menyimpan sesi olahraga. Silakan coba lagi.';
      }
      return false;
    } finally {
      if (!_isDisposed) {
        _isUploadingPhoto = false;
        _isSubmitting = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<bool> updateWorkoutLog({
    required String logId,
    required String userId,
    required String activityType,
    required int durationSeconds,
    int stepsCount = 0,
    String? photoUrl,
    String? note,
    DateTime? loggedAt,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final updated = await _workoutRepository.updateWorkoutLog(
        logId: logId,
        userId: userId,
        activityType: activityType,
        durationSeconds: durationSeconds,
        stepsCount: stepsCount,
        photoUrl: photoUrl,
        note: note,
        loggedAt: loggedAt,
      );

      if (_isDisposed) {
        return true;
      }

      final nextLogs = _logs.where((item) => item.id != logId).toList();
      if (_isSameDate(updated.loggedAt, _selectedDate)) {
        nextLogs.add(updated);
        nextLogs.sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
      }
      _logs = nextLogs;

      if (_hasHistoryLoaded) {
        final nextHistory = _historyLogs
            .where((item) => item.id != logId)
            .toList();
        if (_matchesHistoryFilter(updated)) {
          nextHistory.add(updated);
          nextHistory.sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
        }
        _historyLogs = nextHistory;
      }

      return true;
    } on WorkoutFailure catch (e) {
      if (!_isDisposed) {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = 'Gagal memperbarui sesi olahraga. Silakan coba lagi.';
      }
      return false;
    } finally {
      if (!_isDisposed) {
        _isSubmitting = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<bool> deleteWorkoutLog({
    required String logId,
    required String userId,
    String? photoUrl,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      await _workoutRepository.deleteWorkoutLog(
        logId: logId,
        userId: userId,
        photoUrl: photoUrl,
      );

      if (_isDisposed) {
        return true;
      }

      _logs = _logs.where((item) => item.id != logId).toList();
      if (_hasHistoryLoaded) {
        _historyLogs = _historyLogs.where((item) => item.id != logId).toList();
      }
      return true;
    } on WorkoutFailure catch (e) {
      if (!_isDisposed) {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = 'Gagal menghapus sesi olahraga. Silakan coba lagi.';
      }
      return false;
    } finally {
      if (!_isDisposed) {
        _isSubmitting = false;
        _safeNotifyListeners();
      }
    }
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      _safeNotifyListeners();
    }
  }

  void clearHistoryError() {
    if (_historyErrorMessage != null) {
      _historyErrorMessage = null;
      _safeNotifyListeners();
    }
  }

  void reset() {
    _requestToken++;
    _historyRequestToken++;
    _logs = <WorkoutLogModel>[];
    _historyLogs = <WorkoutLogModel>[];
    _dailyStepTarget = AppConstants.defaultDailyStepTarget;
    _selectedDate = _normalizeDate(DateTime.now());
    _historyFilterActivityType = null;
    _isLoading = false;
    _isHistoryLoading = false;
    _isSubmitting = false;
    _isUploadingPhoto = false;
    _hasLoaded = false;
    _hasHistoryLoaded = false;
    _errorMessage = null;
    _historyErrorMessage = null;
    _loadedUserId = null;
    _safeNotifyListeners();
  }

  bool _matchesHistoryFilter(WorkoutLogModel log) {
    final activeFilter = _historyFilterActivityType;
    if (activeFilter == null || activeFilter.isEmpty) {
      return true;
    }
    return log.activityType == activeFilter;
  }

  static String? _normalizeActivityFilter(String? activityType) {
    if (activityType == null) {
      return null;
    }
    final trimmed = activityType.trim();
    if (trimmed.isEmpty || trimmed == 'Semua') {
      return null;
    }
    return trimmed;
  }

  static DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static bool _isSameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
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
