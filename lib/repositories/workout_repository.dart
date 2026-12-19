import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:hydrostep/core/config/supabase_config.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/workout_log_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WorkoutFailure implements Exception {
  const WorkoutFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class WorkoutRepository {
  WorkoutRepository({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;

  SupabaseClient get _client {
    final injected = _injectedClient;
    if (injected != null) {
      return injected;
    }
    if (!SupabaseConfig.isInitialized) {
      throw const WorkoutFailure(
        'Konfigurasi Supabase belum siap. Periksa file .env terlebih dahulu.',
      );
    }
    return SupabaseConfig.client;
  }

  bool get isAvailable =>
      _injectedClient != null || SupabaseConfig.isInitialized;

  Future<List<WorkoutLogModel>> getWorkoutLogs({
    required String userId,
    DateTime? date,
    String? activityType,
  }) async {
    return _runGuarded<List<WorkoutLogModel>>(
      timeoutMessage:
          'Koneksi ke server habis waktu saat memuat data olahraga. Silakan coba lagi.',
      socketMessage:
          'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      action: () async {
        var query = _client
            .from(AppConstants.workoutLogsTable)
            .select()
            .eq('user_id', userId);

        if (date != null) {
          final startOfDay = DateTime(date.year, date.month, date.day);
          final endOfDay = startOfDay.add(const Duration(days: 1));
          query = query
              .gte('logged_at', startOfDay.toUtc().toIso8601String())
              .lt('logged_at', endOfDay.toUtc().toIso8601String());
        }

        final normalizedActivity = _normalizeOptionalText(activityType);
        if (normalizedActivity != null && normalizedActivity != 'Semua') {
          query = query.eq('activity_type', normalizedActivity);
        }

        final response = await query.order('logged_at', ascending: false);
        final rows = (response as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .toList();

        return rows.map(WorkoutLogModel.fromJson).toList();
      },
    );
  }

  Future<WorkoutLogModel> addWorkoutLog({
    required String userId,
    required String activityType,
    required int durationSeconds,
    int stepsCount = 0,
    String? photoUrl,
    String? note,
    DateTime? loggedAt,
  }) async {
    final normalizedActivity = _validateWorkoutFields(
      activityType: activityType,
      durationSeconds: durationSeconds,
      stepsCount: stepsCount,
    );

    final payload = WorkoutLogModel(
      id: '',
      userId: userId,
      activityType: normalizedActivity,
      durationSeconds: durationSeconds,
      stepsCount: stepsCount,
      photoUrl: _normalizeOptionalText(photoUrl),
      note: _normalizeOptionalText(note),
      loggedAt: loggedAt ?? DateTime.now(),
    ).toInsertJson();

    return _runGuarded<WorkoutLogModel>(
      timeoutMessage:
          'Koneksi ke server habis waktu saat menyimpan sesi olahraga.',
      socketMessage:
          'Tidak ada koneksi internet. Gagal menyimpan sesi olahraga.',
      action: () async {
        final data = await _client
            .from(AppConstants.workoutLogsTable)
            .insert(payload)
            .select()
            .single();

        return WorkoutLogModel.fromJson(data);
      },
    );
  }

  Future<WorkoutLogModel> updateWorkoutLog({
    required String logId,
    required String userId,
    required String activityType,
    required int durationSeconds,
    int stepsCount = 0,
    String? photoUrl,
    String? note,
    DateTime? loggedAt,
  }) async {
    final normalizedActivity = _validateWorkoutFields(
      activityType: activityType,
      durationSeconds: durationSeconds,
      stepsCount: stepsCount,
    );

    final payload = <String, dynamic>{
      'activity_type': normalizedActivity,
      'duration_seconds': durationSeconds,
      'steps_count': stepsCount,
      if (photoUrl != null) 'photo_url': _normalizeOptionalText(photoUrl),
      'note': _normalizeOptionalText(note),
      if (loggedAt != null) 'logged_at': loggedAt.toUtc().toIso8601String(),
    };

    return _runGuarded<WorkoutLogModel>(
      timeoutMessage:
          'Koneksi ke server habis waktu saat memperbarui sesi olahraga.',
      socketMessage:
          'Tidak ada koneksi internet. Gagal memperbarui sesi olahraga.',
      action: () async {
        final data = await _client
            .from(AppConstants.workoutLogsTable)
            .update(payload)
            .eq('id', logId)
            .eq('user_id', userId)
            .select()
            .single();

        return WorkoutLogModel.fromJson(data);
      },
    );
  }

  Future<void> deleteWorkoutLog({
    required String logId,
    required String userId,
    String? photoUrl,
  }) async {
    await _runGuarded<void>(
      timeoutMessage:
          'Koneksi ke server habis waktu saat menghapus sesi olahraga.',
      socketMessage:
          'Tidak ada koneksi internet. Gagal menghapus sesi olahraga.',
      action: () async {
        await _client
            .from(AppConstants.workoutLogsTable)
            .delete()
            .eq('id', logId)
            .eq('user_id', userId);
      },
    );

    final storagePath = extractStoragePathFromUrl(photoUrl);
    if (storagePath != null) {
      try {
        await _client.storage
            .from(AppConstants.workoutPhotosBucket)
            .remove(<String>[storagePath]);
      } catch (_) {
        // Penghapusan foto di storage bersifat best-effort agar log tetap terhapus.
      }
    }
  }

  Future<String> uploadWorkoutPhoto({
    required String userId,
    required File imageFile,
    String? fileName,
  }) async {
    if (!await imageFile.exists()) {
      throw const WorkoutFailure(
        'File foto olahraga tidak ditemukan di perangkat.',
      );
    }

    final bytes = await imageFile.readAsBytes();
    final resolvedName = _normalizeOptionalText(fileName) ??
        imageFile.uri.pathSegments.lastOrNull ??
        'workout.jpg';

    return uploadWorkoutPhotoBytes(
      userId: userId,
      bytes: bytes,
      fileName: resolvedName,
    );
  }

  Future<String> uploadWorkoutPhotoBytes({
    required String userId,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) async {
    if (bytes.isEmpty) {
      throw const WorkoutFailure('File foto olahraga kosong atau tidak valid.');
    }

    final storagePath = buildStoragePath(userId: userId, fileName: fileName);
    final resolvedContentType =
        _normalizeOptionalText(contentType) ?? _inferContentType(fileName);

    return _runGuarded<String>(
      timeoutMessage:
          'Koneksi ke server habis waktu saat mengunggah foto olahraga.',
      socketMessage:
          'Tidak ada koneksi internet. Gagal mengunggah foto olahraga.',
      action: () async {
        final storageBucket = _client.storage.from(
          AppConstants.workoutPhotosBucket,
        );
        await storageBucket.uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(
            contentType: resolvedContentType,
            upsert: false,
          ),
        );
        return storageBucket.getPublicUrl(storagePath);
      },
    );
  }

  Future<int> getDailyStepTarget({
    required String userId,
    int fallbackTarget = AppConstants.defaultDailyStepTarget,
  }) async {
    return _runGuarded<int>(
      timeoutMessage:
          'Koneksi ke server habis waktu saat memuat target langkah harian.',
      socketMessage:
          'Tidak ada koneksi internet. Gagal memuat target langkah harian.',
      action: () async {
        final data = await _client
            .from(AppConstants.profilesTable)
            .select('daily_step_target')
            .eq('id', userId)
            .maybeSingle();

        final target = (data?['daily_step_target'] as num?)?.toInt();
        if (target != null && target > 0) {
          return target;
        }
        return fallbackTarget > 0
            ? fallbackTarget
            : AppConstants.defaultDailyStepTarget;
      },
    );
  }

  static String buildStoragePath({
    required String userId,
    required String fileName,
    DateTime? timestamp,
  }) {
    final cleanUserId = userId.trim();
    final safeName = fileName
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final normalizedName = safeName.isEmpty ? 'workout.jpg' : safeName;
    final epochMillis = (timestamp ?? DateTime.now()).millisecondsSinceEpoch;
    return '$cleanUserId/${epochMillis}_$normalizedName';
  }

  static String? extractStoragePathFromUrl(String? photoUrl) {
    final normalized = _normalizeOptionalText(photoUrl);
    if (normalized == null) {
      return null;
    }

    final marker = '/${AppConstants.workoutPhotosBucket}/';
    final markerIndex = normalized.indexOf(marker);
    if (markerIndex < 0) {
      return null;
    }

    final rawPath = normalized.substring(markerIndex + marker.length);
    final cleanPath = rawPath.split('?').first.trim();
    if (cleanPath.isEmpty) {
      return null;
    }
    return Uri.decodeFull(cleanPath);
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
    return 'Terjadi kesalahan saat memproses data olahraga. Silakan coba lagi.';
  }

  Future<T> _runGuarded<T>({
    required Future<T> Function() action,
    required String socketMessage,
    required String timeoutMessage,
  }) async {
    try {
      return await action();
    } on WorkoutFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw WorkoutFailure(_mapPostgrestException(e));
    } on StorageException catch (e) {
      throw WorkoutFailure(_mapStorageException(e));
    } on SocketException {
      throw WorkoutFailure(socketMessage);
    } on TimeoutException {
      throw WorkoutFailure(timeoutMessage);
    } catch (e) {
      throw WorkoutFailure(mapUnknownErrorMessage(e.toString()));
    }
  }

  String _validateWorkoutFields({
    required String activityType,
    required int durationSeconds,
    required int stepsCount,
  }) {
    final normalizedActivity = _normalizeOptionalText(activityType);
    if (normalizedActivity == null) {
      throw const WorkoutFailure('Jenis olahraga wajib dipilih.');
    }
    if (durationSeconds <= 0) {
      throw const WorkoutFailure('Durasi olahraga harus lebih dari 0 detik.');
    }
    if (stepsCount < 0) {
      throw const WorkoutFailure('Jumlah langkah tidak boleh negatif.');
    }
    return normalizedActivity;
  }

  static String? _normalizeOptionalText(String? value) {
    if (value == null) {
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _inferContentType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) {
      return 'image/png';
    }
    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  String _mapPostgrestException(PostgrestException exception) {
    final message = exception.message.toLowerCase();
    if (exception.code == '42501' || message.contains('row-level security')) {
      return 'Akses data olahraga ditolak. Pastikan sesi login Anda masih aktif.';
    }
    if (exception.code == '23514' || message.contains('check constraint')) {
      return 'Nilai durasi atau jumlah langkah olahraga tidak valid.';
    }
    return 'Gagal memproses data olahraga ke server. Silakan coba lagi.';
  }

  String _mapStorageException(StorageException exception) {
    final message = exception.message.toLowerCase();
    if (exception.statusCode == '401' ||
        exception.statusCode == '403' ||
        message.contains('row-level security') ||
        message.contains('unauthorized')) {
      return 'Akses unggah foto ditolak. Pastikan sesi login Anda masih aktif.';
    }
    if (message.contains('bucket') && message.contains('not found')) {
      return 'Bucket penyimpanan foto olahraga belum tersedia di server.';
    }
    if (exception.statusCode == '413' || message.contains('too large')) {
      return 'Ukuran foto terlalu besar untuk diunggah. Pilih foto yang lebih kecil.';
    }
    return 'Gagal mengunggah foto olahraga ke server. Silakan coba lagi.';
  }
}
