import 'dart:async';
import 'dart:io';

import 'package:hydrostep/core/config/supabase_config.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/dashboard_summary_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DashboardFailure implements Exception {
  const DashboardFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class DashboardRepository {
  DashboardRepository({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;

  SupabaseClient get _client {
    final injected = _injectedClient;
    if (injected != null) {
      return injected;
    }
    if (!SupabaseConfig.isInitialized) {
      throw const DashboardFailure(
        'Konfigurasi Supabase belum siap. Periksa file .env terlebih dahulu.',
      );
    }
    return SupabaseConfig.client;
  }

  bool get isAvailable =>
      _injectedClient != null || SupabaseConfig.isInitialized;

  Future<DashboardSummaryModel> getTodaySummary({
    required String userId,
    int fallbackWaterTargetMl = AppConstants.defaultDailyWaterTargetMl,
    int fallbackStepTarget = AppConstants.defaultDailyStepTarget,
    DateTime? referenceDate,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = startOfToday.add(const Duration(days: 1));
    final startIso = startOfToday.toUtc().toIso8601String();
    final endIso = endOfToday.toUtc().toIso8601String();

    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _client
            .from(AppConstants.profilesTable)
            .select('daily_water_target_ml, daily_step_target')
            .eq('id', userId)
            .maybeSingle(),
        _client
            .from(AppConstants.waterLogsTable)
            .select('amount_ml')
            .eq('user_id', userId)
            .gte('logged_at', startIso)
            .lt('logged_at', endIso),
        _client
            .from(AppConstants.workoutLogsTable)
            .select('duration_seconds, steps_count')
            .eq('user_id', userId)
            .gte('logged_at', startIso)
            .lt('logged_at', endIso),
      ]);

      final profileData = results[0] as Map<String, dynamic>?;
      final waterRows = (results[1] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList();
      final workoutRows = (results[2] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList();

      return buildSummaryFromRows(
        profileData: profileData,
        waterRows: waterRows,
        workoutRows: workoutRows,
        fallbackWaterTargetMl: fallbackWaterTargetMl,
        fallbackStepTarget: fallbackStepTarget,
      );
    } on DashboardFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw DashboardFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const DashboardFailure(
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      );
    } on TimeoutException {
      throw const DashboardFailure(
        'Koneksi ke server habis waktu saat memuat ringkasan harian. Silakan coba lagi.',
      );
    } catch (e) {
      throw DashboardFailure(mapUnknownErrorMessage(e.toString()));
    }
  }

  static DashboardSummaryModel buildSummaryFromRows({
    Map<String, dynamic>? profileData,
    required List<Map<String, dynamic>> waterRows,
    required List<Map<String, dynamic>> workoutRows,
    int fallbackWaterTargetMl = AppConstants.defaultDailyWaterTargetMl,
    int fallbackStepTarget = AppConstants.defaultDailyStepTarget,
  }) {
    final waterTarget =
        (profileData?['daily_water_target_ml'] as num?)?.toInt() ??
        fallbackWaterTargetMl;
    final stepTarget =
        (profileData?['daily_step_target'] as num?)?.toInt() ??
        fallbackStepTarget;

    var totalWaterMl = 0;
    for (final row in waterRows) {
      final amount = (row['amount_ml'] as num?)?.toInt() ?? 0;
      if (amount > 0) {
        totalWaterMl += amount;
      }
    }

    var totalDurationSeconds = 0;
    var totalStepsCount = 0;
    for (final row in workoutRows) {
      final duration = (row['duration_seconds'] as num?)?.toInt() ?? 0;
      final steps = (row['steps_count'] as num?)?.toInt() ?? 0;
      if (duration > 0) {
        totalDurationSeconds += duration;
      }
      if (steps > 0) {
        totalStepsCount += steps;
      }
    }

    return DashboardSummaryModel(
      todayWaterMl: totalWaterMl,
      dailyWaterTargetMl: waterTarget > 0
          ? waterTarget
          : AppConstants.defaultDailyWaterTargetMl,
      waterLogsCount: waterRows.length,
      todayWorkoutDurationSeconds: totalDurationSeconds,
      todayStepsCount: totalStepsCount,
      dailyStepTarget: stepTarget > 0
          ? stepTarget
          : AppConstants.defaultDailyStepTarget,
      workoutSessionsCount: workoutRows.length,
    );
  }

  static String mapUnknownErrorMessage(String rawMessage) {
    final message = rawMessage.toLowerCase();
    if (message.contains('socketexception') ||
        message.contains('failed host lookup') ||
        message.contains('clientexception') ||
        message.contains('connection refused') ||
        message.contains('failed to fetch') ||
        message.contains('xmlhttprequest') ||
        message.contains('connection closed') ||
        message.contains('connection terminated') ||
        message.contains('handshakeexception') ||
        message.contains('no address associated with hostname') ||
        message.contains('software caused connection abort') ||
        message.contains('network')) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda lalu coba lagi.';
    }
    return 'Gagal memuat ringkasan harian. Silakan coba lagi.';
  }

  String _mapPostgrestException(PostgrestException exception) {
    final message = exception.message.toLowerCase();
    if (exception.code == '42501' || message.contains('row-level security')) {
      return 'Akses data ringkasan ditolak. Pastikan sesi login Anda masih aktif.';
    }
    return 'Gagal mengambil data ringkasan dari server. Silakan coba lagi.';
  }
}
