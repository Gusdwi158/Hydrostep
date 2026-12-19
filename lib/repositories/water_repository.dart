import 'dart:async';
import 'dart:io';

import 'package:hydrostep/core/config/supabase_config.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/water_log_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WaterFailure implements Exception {
  const WaterFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class WaterRepository {
  WaterRepository({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;

  SupabaseClient get _client {
    final injected = _injectedClient;
    if (injected != null) {
      return injected;
    }
    if (!SupabaseConfig.isInitialized) {
      throw const WaterFailure(
        'Konfigurasi Supabase belum siap. Periksa file .env terlebih dahulu.',
      );
    }
    return SupabaseConfig.client;
  }

  bool get isAvailable =>
      _injectedClient != null || SupabaseConfig.isInitialized;

  Future<List<WaterLogModel>> getWaterLogs({
    required String userId,
    DateTime? date,
  }) async {
    try {
      var query = _client
          .from(AppConstants.waterLogsTable)
          .select()
          .eq('user_id', userId);

      if (date != null) {
        final startOfDay = DateTime(date.year, date.month, date.day);
        final endOfDay = startOfDay.add(const Duration(days: 1));
        query = query
            .gte('logged_at', startOfDay.toUtc().toIso8601String())
            .lt('logged_at', endOfDay.toUtc().toIso8601String());
      }

      final response = await query.order('logged_at', ascending: false);
      final rows = (response as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList();

      return rows.map(WaterLogModel.fromJson).toList();
    } on WaterFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw WaterFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const WaterFailure(
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      );
    } on TimeoutException {
      throw const WaterFailure(
        'Koneksi ke server habis waktu saat memuat data hidrasi. Silakan coba lagi.',
      );
    } catch (e) {
      throw WaterFailure(mapUnknownErrorMessage(e.toString()));
    }
  }

  Future<WaterLogModel> addWaterLog({
    required String userId,
    required int amountMl,
    String? note,
    DateTime? loggedAt,
  }) async {
    if (amountMl <= 0) {
      throw const WaterFailure('Jumlah minum harus lebih dari 0 ml.');
    }

    final normalizedNote = note != null && note.trim().isNotEmpty
        ? note.trim()
        : null;
    final payload = WaterLogModel(
      id: '',
      userId: userId,
      amountMl: amountMl,
      note: normalizedNote,
      loggedAt: loggedAt ?? DateTime.now(),
    ).toInsertJson();

    try {
      final data = await _client
          .from(AppConstants.waterLogsTable)
          .insert(payload)
          .select()
          .single();

      return WaterLogModel.fromJson(data);
    } on WaterFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw WaterFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const WaterFailure(
        'Tidak ada koneksi internet. Gagal menyimpan catatan minum.',
      );
    } on TimeoutException {
      throw const WaterFailure(
        'Koneksi ke server habis waktu saat menyimpan catatan minum.',
      );
    } catch (e) {
      throw WaterFailure(mapUnknownErrorMessage(e.toString()));
    }
  }

  Future<WaterLogModel> updateWaterLog({
    required String logId,
    required String userId,
    required int amountMl,
    String? note,
    DateTime? loggedAt,
  }) async {
    if (amountMl <= 0) {
      throw const WaterFailure('Jumlah minum harus lebih dari 0 ml.');
    }

    final normalizedNote = note != null && note.trim().isNotEmpty
        ? note.trim()
        : null;
    final payload = <String, dynamic>{
      'amount_ml': amountMl,
      'note': normalizedNote,
      if (loggedAt != null) 'logged_at': loggedAt.toUtc().toIso8601String(),
    };

    try {
      final data = await _client
          .from(AppConstants.waterLogsTable)
          .update(payload)
          .eq('id', logId)
          .eq('user_id', userId)
          .select()
          .single();

      return WaterLogModel.fromJson(data);
    } on WaterFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw WaterFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const WaterFailure(
        'Tidak ada koneksi internet. Gagal memperbarui catatan minum.',
      );
    } on TimeoutException {
      throw const WaterFailure(
        'Koneksi ke server habis waktu saat memperbarui catatan minum.',
      );
    } catch (e) {
      throw WaterFailure(mapUnknownErrorMessage(e.toString()));
    }
  }

  Future<void> deleteWaterLog({
    required String logId,
    required String userId,
  }) async {
    try {
      await _client
          .from(AppConstants.waterLogsTable)
          .delete()
          .eq('id', logId)
          .eq('user_id', userId);
    } on WaterFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw WaterFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const WaterFailure(
        'Tidak ada koneksi internet. Gagal menghapus catatan minum.',
      );
    } on TimeoutException {
      throw const WaterFailure(
        'Koneksi ke server habis waktu saat menghapus catatan minum.',
      );
    } catch (e) {
      throw WaterFailure(mapUnknownErrorMessage(e.toString()));
    }
  }

  Future<int> getDailyWaterTarget({
    required String userId,
    int fallbackTargetMl = AppConstants.defaultDailyWaterTargetMl,
  }) async {
    try {
      final data = await _client
          .from(AppConstants.profilesTable)
          .select('daily_water_target_ml')
          .eq('id', userId)
          .maybeSingle();

      final target = (data?['daily_water_target_ml'] as num?)?.toInt();
      if (target != null && target > 0) {
        return target;
      }
      return fallbackTargetMl > 0
          ? fallbackTargetMl
          : AppConstants.defaultDailyWaterTargetMl;
    } on WaterFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw WaterFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const WaterFailure(
        'Tidak ada koneksi internet. Gagal memuat target hidrasi harian.',
      );
    } on TimeoutException {
      throw const WaterFailure(
        'Koneksi ke server habis waktu saat memuat target hidrasi harian.',
      );
    } catch (e) {
      throw WaterFailure(mapUnknownErrorMessage(e.toString()));
    }
  }

  Future<int> updateDailyWaterTarget({
    required String userId,
    required int targetMl,
  }) async {
    if (targetMl <= 0) {
      throw const WaterFailure('Target air harian harus lebih dari 0 ml.');
    }

    try {
      final data = await _client
          .from(AppConstants.profilesTable)
          .update(<String, dynamic>{'daily_water_target_ml': targetMl})
          .eq('id', userId)
          .select('daily_water_target_ml')
          .single();

      final updatedTarget =
          (data['daily_water_target_ml'] as num?)?.toInt() ?? targetMl;
      return updatedTarget > 0 ? updatedTarget : targetMl;
    } on WaterFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw WaterFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const WaterFailure(
        'Tidak ada koneksi internet. Gagal memperbarui target hidrasi harian.',
      );
    } on TimeoutException {
      throw const WaterFailure(
        'Koneksi ke server habis waktu saat memperbarui target hidrasi harian.',
      );
    } catch (e) {
      throw WaterFailure(mapUnknownErrorMessage(e.toString()));
    }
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
    return 'Terjadi kesalahan saat memproses data hidrasi. Silakan coba lagi.';
  }

  String _mapPostgrestException(PostgrestException exception) {
    final message = exception.message.toLowerCase();
    if (exception.code == '42501' || message.contains('row-level security')) {
      return 'Akses data hidrasi ditolak. Pastikan sesi login Anda masih aktif.';
    }
    if (exception.code == '23514' || message.contains('check constraint')) {
      return 'Nilai jumlah minum atau target hidrasi tidak valid.';
    }
    return 'Gagal memproses data hidrasi ke server. Silakan coba lagi.';
  }
}
