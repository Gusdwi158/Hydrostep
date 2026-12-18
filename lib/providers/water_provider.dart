import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/water_log_model.dart';
import 'package:hydrostep/repositories/water_repository.dart';

class WaterProvider extends ChangeNotifier {
  WaterProvider({WaterRepository? waterRepository})
    : _waterRepository = waterRepository ?? WaterRepository(),
      _selectedDate = _normalizeDate(DateTime.now());

  final WaterRepository _waterRepository;

  List<WaterLogModel> _logs = <WaterLogModel>[];
  int _dailyTargetMl = AppConstants.defaultDailyWaterTargetMl;
  DateTime _selectedDate;
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _hasLoaded = false;
  String? _errorMessage;
  String? _loadedUserId;
  int _requestToken = 0;
  bool _isDisposed = false;

  List<WaterLogModel> get logs => List<WaterLogModel>.unmodifiable(_logs);
  int get dailyTargetMl => _dailyTargetMl;
  DateTime get selectedDate => _selectedDate;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  String? get loadedUserId => _loadedUserId;

  int get totalWaterMl {
    var total = 0;
    for (final log in _logs) {
      if (log.amountMl > 0) {
        total += log.amountMl;
      }
    }
    return total;
  }

  int get logsCount => _logs.length;

  double get progress {
    if (_dailyTargetMl <= 0) {
      return 0;
    }
    return (totalWaterMl / _dailyTargetMl).clamp(0.0, 1.0);
  }

  int get percentage {
    if (_dailyTargetMl <= 0) {
      return 0;
    }
    return ((totalWaterMl / _dailyTargetMl) * 100).round();
  }

  int get remainingMl => math.max(0, _dailyTargetMl - totalWaterMl);

  bool get isTargetReached =>
      _dailyTargetMl > 0 && totalWaterMl >= _dailyTargetMl;

  Future<void> loadWaterData({
    required String userId,
    DateTime? date,
    int fallbackTargetMl = AppConstants.defaultDailyWaterTargetMl,
  }) async {
    final targetDate = _normalizeDate(date ?? _selectedDate);
    final currentToken = ++_requestToken;
    final isSwitchingUser = _loadedUserId != null && _loadedUserId != userId;

    if (isSwitchingUser) {
      _logs = <WaterLogModel>[];
      _dailyTargetMl = fallbackTargetMl > 0
          ? fallbackTargetMl
          : AppConstants.defaultDailyWaterTargetMl;
      _hasLoaded = false;
    }

    _selectedDate = targetDate;
    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _waterRepository.getWaterLogs(userId: userId, date: targetDate),
        _waterRepository.getDailyWaterTarget(
          userId: userId,
          fallbackTargetMl: fallbackTargetMl,
        ),
      ]);

      if (currentToken != _requestToken || _isDisposed) {
        return;
      }

      _logs = results[0] as List<WaterLogModel>;
      _dailyTargetMl = results[1] as int;
      _loadedUserId = userId;
      _hasLoaded = true;
    } on WaterFailure catch (e) {
      if (currentToken != _requestToken || _isDisposed) {
        return;
      }
      _errorMessage = e.message;
    } catch (_) {
      if (currentToken != _requestToken || _isDisposed) {
        return;
      }
      _errorMessage = 'Gagal memuat data hidrasi. Silakan coba lagi.';
    } finally {
      if (currentToken == _requestToken && !_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<void> setSelectedDate({
    required String userId,
    required DateTime date,
  }) async {
    await loadWaterData(
      userId: userId,
      date: date,
      fallbackTargetMl: _dailyTargetMl,
    );
  }

  Future<bool> addWaterLog({
    required String userId,
    required int amountMl,
    String? note,
    DateTime? loggedAt,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final created = await _waterRepository.addWaterLog(
        userId: userId,
        amountMl: amountMl,
        note: note,
        loggedAt: loggedAt,
      );

      if (_isDisposed) {
        return true;
      }

      if (_isSameDate(created.loggedAt, _selectedDate)) {
        _logs = <WaterLogModel>[created, ..._logs]
          ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
      }
      _loadedUserId = userId;
      _hasLoaded = true;
      return true;
    } on WaterFailure catch (e) {
      if (!_isDisposed) {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = 'Gagal menyimpan catatan minum. Silakan coba lagi.';
      }
      return false;
    } finally {
      if (!_isDisposed) {
        _isSubmitting = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<bool> updateWaterLog({
    required String logId,
    required String userId,
    required int amountMl,
    String? note,
    DateTime? loggedAt,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final updated = await _waterRepository.updateWaterLog(
        logId: logId,
        userId: userId,
        amountMl: amountMl,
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
      return true;
    } on WaterFailure catch (e) {
      if (!_isDisposed) {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = 'Gagal memperbarui catatan minum. Silakan coba lagi.';
      }
      return false;
    } finally {
      if (!_isDisposed) {
        _isSubmitting = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<bool> deleteWaterLog({
    required String logId,
    required String userId,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      await _waterRepository.deleteWaterLog(logId: logId, userId: userId);

      if (_isDisposed) {
        return true;
      }

      _logs = _logs.where((item) => item.id != logId).toList();
      return true;
    } on WaterFailure catch (e) {
      if (!_isDisposed) {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = 'Gagal menghapus catatan minum. Silakan coba lagi.';
      }
      return false;
    } finally {
      if (!_isDisposed) {
        _isSubmitting = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<bool> updateDailyTarget({
    required String userId,
    required int targetMl,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final updatedTarget = await _waterRepository.updateDailyWaterTarget(
        userId: userId,
        targetMl: targetMl,
      );

      if (!_isDisposed) {
        _dailyTargetMl = updatedTarget;
      }
      return true;
    } on WaterFailure catch (e) {
      if (!_isDisposed) {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = 'Gagal memperbarui target hidrasi. Silakan coba lagi.';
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

  void reset() {
    _requestToken++;
    _logs = <WaterLogModel>[];
    _dailyTargetMl = AppConstants.defaultDailyWaterTargetMl;
    _selectedDate = _normalizeDate(DateTime.now());
    _isLoading = false;
    _isSubmitting = false;
    _hasLoaded = false;
    _errorMessage = null;
    _loadedUserId = null;
    _safeNotifyListeners();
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
