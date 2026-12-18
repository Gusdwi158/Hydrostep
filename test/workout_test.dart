import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/workout_log_model.dart';
import 'package:hydrostep/providers/workout_provider.dart';
import 'package:hydrostep/repositories/workout_repository.dart';

class _FakeWorkoutRepository extends WorkoutRepository {
  List<WorkoutLogModel> storedLogs = <WorkoutLogModel>[];
  int storedStepTarget = AppConstants.defaultDailyStepTarget;
  WorkoutFailure? nextFailure;
  WorkoutFailure? nextUploadFailure;
  String? lastUploadedFileName;
  String? lastDeletedPhotoUrl;
  int uploadCallCount = 0;

  @override
  bool get isAvailable => true;

  @override
  Future<List<WorkoutLogModel>> getWorkoutLogs({
    required String userId,
    DateTime? date,
    String? activityType,
  }) async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    return storedLogs.where((log) {
      if (log.userId != userId) {
        return false;
      }
      if (date != null) {
        final sameDay =
            log.loggedAt.year == date.year &&
            log.loggedAt.month == date.month &&
            log.loggedAt.day == date.day;
        if (!sameDay) {
          return false;
        }
      }
      if (activityType != null &&
          activityType.isNotEmpty &&
          activityType != 'Semua' &&
          log.activityType != activityType) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<int> getDailyStepTarget({
    required String userId,
    int fallbackTarget = AppConstants.defaultDailyStepTarget,
  }) async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    return storedStepTarget;
  }

  @override
  Future<String> uploadWorkoutPhotoBytes({
    required String userId,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) async {
    if (nextUploadFailure != null) {
      throw nextUploadFailure!;
    }
    if (bytes.isEmpty) {
      throw const WorkoutFailure('File foto olahraga kosong atau tidak valid.');
    }
    uploadCallCount++;
    lastUploadedFileName = fileName;
    return 'https://example.supabase.co/storage/v1/object/public/workout-photos/$userId/$fileName';
  }

  @override
  Future<String> uploadWorkoutPhoto({
    required String userId,
    required File imageFile,
    String? fileName,
  }) async {
    if (nextUploadFailure != null) {
      throw nextUploadFailure!;
    }
    uploadCallCount++;
    final name = fileName ?? 'photo.jpg';
    lastUploadedFileName = name;
    return 'https://example.supabase.co/storage/v1/object/public/workout-photos/$userId/$name';
  }

  @override
  Future<WorkoutLogModel> addWorkoutLog({
    required String userId,
    required String activityType,
    required int durationSeconds,
    int stepsCount = 0,
    String? photoUrl,
    String? note,
    DateTime? loggedAt,
  }) async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    final created = WorkoutLogModel(
      id: 'workout-${storedLogs.length + 1}',
      userId: userId,
      activityType: activityType,
      durationSeconds: durationSeconds,
      stepsCount: stepsCount,
      photoUrl: photoUrl,
      note: note,
      loggedAt: loggedAt ?? DateTime.now(),
    );
    storedLogs.insert(0, created);
    return created;
  }

  @override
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
    if (nextFailure != null) {
      throw nextFailure!;
    }
    final index = storedLogs.indexWhere((item) => item.id == logId);
    final existing = index >= 0 ? storedLogs[index] : null;
    final updated = WorkoutLogModel(
      id: logId,
      userId: userId,
      activityType: activityType,
      durationSeconds: durationSeconds,
      stepsCount: stepsCount,
      photoUrl: photoUrl ?? existing?.photoUrl,
      note: note,
      loggedAt: loggedAt ?? existing?.loggedAt ?? DateTime.now(),
    );
    if (index >= 0) {
      storedLogs[index] = updated;
    }
    return updated;
  }

  @override
  Future<void> deleteWorkoutLog({
    required String logId,
    required String userId,
    String? photoUrl,
  }) async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    lastDeletedPhotoUrl = photoUrl;
    storedLogs.removeWhere((item) => item.id == logId);
  }
}

void main() {
  group('WorkoutLogModel', () {
    test('fromJson dan toJson memetakan seluruh field dengan benar', () {
      final loggedAtUtc = DateTime.utc(2026, 12, 19, 1, 30);
      final model = WorkoutLogModel.fromJson(<String, dynamic>{
        'id': 'w-01',
        'user_id': 'u-01',
        'activity_type': '  Lari Santai  ',
        'duration_seconds': 1800,
        'steps_count': 2400,
        'photo_url': '  https://cdn.example.com/workout-photos/u-01/foto.jpg  ',
        'note': '   ',
        'logged_at': loggedAtUtc.toIso8601String(),
      });

      expect(model.id, 'w-01');
      expect(model.userId, 'u-01');
      expect(model.activityType, 'Lari Santai');
      expect(model.durationSeconds, 1800);
      expect(model.stepsCount, 2400);
      expect(
        model.photoUrl,
        'https://cdn.example.com/workout-photos/u-01/foto.jpg',
      );
      expect(model.note, isNull);
      expect(model.loggedAt, loggedAtUtc.toLocal());

      final insertJson = model.toInsertJson();
      expect(insertJson.containsKey('id'), isFalse);
      expect(insertJson['activity_type'], 'Lari Santai');
      expect(insertJson['duration_seconds'], 1800);
      expect(insertJson['steps_count'], 2400);
      expect(insertJson['logged_at'], loggedAtUtc.toIso8601String());
    });

    test('copyWith mendukung clearPhotoUrl dan clearNote', () {
      final base = WorkoutLogModel(
        id: 'w-02',
        userId: 'u-01',
        activityType: WorkoutActivityTypes.walking,
        durationSeconds: 600,
        stepsCount: 900,
        photoUrl: 'https://example.com/a.jpg',
        note: 'Pagi',
        loggedAt: DateTime(2026, 12, 19, 7, 0),
      );

      final updated = base.copyWith(
        durationSeconds: 900,
        clearPhotoUrl: true,
        clearNote: true,
      );

      expect(updated.durationSeconds, 900);
      expect(updated.stepsCount, 900);
      expect(updated.photoUrl, isNull);
      expect(updated.note, isNull);
    });
  });

  group('WorkoutRepository validasi dan storage helper', () {
    test('buildStoragePath dan extractStoragePathFromUrl bekerja konsisten', () {
      final path = WorkoutRepository.buildStoragePath(
        userId: 'user-123',
        fileName: 'bukti lari pagi!.jpg',
        timestamp: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
      expect(path, 'user-123/1700000000000_bukti_lari_pagi_.jpg');

      final extracted = WorkoutRepository.extractStoragePathFromUrl(
        'https://proj.supabase.co/storage/v1/object/public/workout-photos/$path?download=',
      );
      expect(extracted, path);
      expect(
        WorkoutRepository.extractStoragePathFromUrl(
          'https://example.com/other/file.jpg',
        ),
        isNull,
      );
    });

    test('addWorkoutLog dan uploadWorkoutPhotoBytes memvalidasi input tidak valid', () async {
      final repository = WorkoutRepository();

      await expectLater(
        () => repository.addWorkoutLog(
          userId: 'user-01',
          activityType: '  ',
          durationSeconds: 300,
        ),
        throwsA(isA<WorkoutFailure>()),
      );

      await expectLater(
        () => repository.addWorkoutLog(
          userId: 'user-01',
          activityType: WorkoutActivityTypes.walking,
          durationSeconds: 0,
        ),
        throwsA(isA<WorkoutFailure>()),
      );

      await expectLater(
        () => repository.addWorkoutLog(
          userId: 'user-01',
          activityType: WorkoutActivityTypes.walking,
          durationSeconds: 120,
          stepsCount: -5,
        ),
        throwsA(isA<WorkoutFailure>()),
      );

      await expectLater(
        () => repository.uploadWorkoutPhotoBytes(
          userId: 'user-01',
          bytes: Uint8List(0),
          fileName: 'empty.jpg',
        ),
        throwsA(isA<WorkoutFailure>()),
      );
    });
  });

  group('WorkoutProvider CRUD, filter & upload foto', () {
    late _FakeWorkoutRepository repository;
    late WorkoutProvider provider;

    setUp(() {
      repository = _FakeWorkoutRepository();
      provider = WorkoutProvider(workoutRepository: repository);
    });

    tearDown(() {
      provider.dispose();
    });

    test('loadWorkoutData, addWorkoutLog dengan upload foto, update, dan delete', () async {
      await provider.loadWorkoutData(userId: 'user-001');
      expect(provider.hasLoaded, isTrue);
      expect(provider.logs, isEmpty);
      expect(provider.dailyStepTarget, AppConstants.defaultDailyStepTarget);

      final added = await provider.addWorkoutLog(
        userId: 'user-001',
        activityType: WorkoutActivityTypes.running,
        durationSeconds: 1500,
        stepsCount: 3000,
        photoBytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
        photoFileName: 'lari_pagi.jpg',
        note: 'Lari keliling taman',
      );

      expect(added, isTrue);
      expect(repository.uploadCallCount, 1);
      expect(repository.lastUploadedFileName, 'lari_pagi.jpg');
      expect(provider.sessionsCount, 1);
      expect(provider.totalDurationSeconds, 1500);
      expect(provider.totalStepsCount, 3000);
      expect(provider.stepPercentage, 60);
      expect(provider.logs.first.photoUrl, contains('workout-photos/user-001/lari_pagi.jpg'));

      final logId = provider.logs.first.id;
      final photoUrl = provider.logs.first.photoUrl;

      final updated = await provider.updateWorkoutLog(
        logId: logId,
        userId: 'user-001',
        activityType: WorkoutActivityTypes.walking,
        durationSeconds: 1800,
        stepsCount: 5200,
        note: 'Diubah jadi jalan cepat',
      );

      expect(updated, isTrue);
      expect(provider.totalDurationSeconds, 1800);
      expect(provider.totalStepsCount, 5200);
      expect(provider.isStepTargetReached, isTrue);

      final deleted = await provider.deleteWorkoutLog(
        logId: logId,
        userId: 'user-001',
        photoUrl: photoUrl,
      );

      expect(deleted, isTrue);
      expect(repository.lastDeletedPhotoUrl, photoUrl);
      expect(provider.logs, isEmpty);
      expect(provider.totalDurationSeconds, 0);
      expect(provider.totalStepsCount, 0);
    });

    test('loadWorkoutHistory dan setHistoryActivityFilter memfilter kategori olahraga', () async {
      repository.storedLogs = <WorkoutLogModel>[
        WorkoutLogModel(
          id: 'w-1',
          userId: 'user-001',
          activityType: WorkoutActivityTypes.walking,
          durationSeconds: 600,
          stepsCount: 800,
          loggedAt: DateTime.now(),
        ),
        WorkoutLogModel(
          id: 'w-2',
          userId: 'user-001',
          activityType: WorkoutActivityTypes.cycling,
          durationSeconds: 1200,
          stepsCount: 0,
          loggedAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
      ];

      await provider.loadWorkoutHistory(userId: 'user-001');
      expect(provider.hasHistoryLoaded, isTrue);
      expect(provider.historyLogs.length, 2);

      await provider.setHistoryActivityFilter(
        userId: 'user-001',
        activityType: WorkoutActivityTypes.cycling,
      );
      expect(provider.historyFilterActivityType, WorkoutActivityTypes.cycling);
      expect(provider.historyLogs.length, 1);
      expect(provider.historyLogs.first.id, 'w-2');

      await provider.setHistoryActivityFilter(
        userId: 'user-001',
        activityType: 'Semua',
      );
      expect(provider.historyFilterActivityType, isNull);
      expect(provider.historyLogs.length, 2);
    });

    test('menangani error upload foto dan error load tanpa crash', () async {
      repository.nextUploadFailure = const WorkoutFailure(
        'Ukuran foto terlalu besar untuk diunggah.',
      );

      final added = await provider.addWorkoutLog(
        userId: 'user-001',
        activityType: WorkoutActivityTypes.stretching,
        durationSeconds: 300,
        photoBytes: Uint8List.fromList(<int>[1, 2, 3]),
        photoFileName: 'besar.jpg',
      );

      expect(added, isFalse);
      expect(provider.isUploadingPhoto, isFalse);
      expect(provider.isSubmitting, isFalse);
      expect(provider.errorMessage, 'Ukuran foto terlalu besar untuk diunggah.');
      expect(repository.storedLogs, isEmpty);

      repository.nextFailure = const WorkoutFailure(
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      );
      await provider.loadWorkoutData(userId: 'user-001');
      expect(provider.isLoading, isFalse);
      expect(
        provider.errorMessage,
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      );
    });
  });
}
