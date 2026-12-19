import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/profile_model.dart';
import 'package:hydrostep/models/workout_log_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/workout_provider.dart';
import 'package:hydrostep/repositories/auth_repository.dart';
import 'package:hydrostep/repositories/workout_repository.dart';
import 'package:hydrostep/screens/workout/start_workout_screen.dart';
import 'package:hydrostep/screens/workout/workout_history_detail_screen.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';

class _FakeAuthRepository extends AuthRepository {
  UserProfileModel? storedProfile = const UserProfileModel(
    id: 'user-001',
    fullName: 'Dimas Pradana',
    dailyWaterTargetMl: 2000,
    dailyStepTarget: 5000,
  );
  String? storedEmail = 'dimas@example.com';

  @override
  bool get isAvailable => true;

  @override
  String? get currentUserEmail => storedEmail;

  @override
  Future<UserProfileModel?> checkActiveSession() async => storedProfile;
}

class _FakeWorkoutRepository extends WorkoutRepository {
  List<WorkoutLogModel> storedLogs = <WorkoutLogModel>[];
  int storedStepTarget = AppConstants.defaultDailyStepTarget;
  WorkoutFailure? nextFailure;
  WorkoutFailure? nextDeleteFailure;
  Completer<void>? pendingRequest;
  String? lastDeletedLogId;
  String? lastDeletedPhotoUrl;

  @override
  bool get isAvailable => true;

  @override
  Future<List<WorkoutLogModel>> getWorkoutLogs({
    required String userId,
    DateTime? date,
    String? activityType,
  }) async {
    if (pendingRequest != null) {
      await pendingRequest!.future;
    }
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
  Future<void> deleteWorkoutLog({
    required String logId,
    required String userId,
    String? photoUrl,
  }) async {
    if (nextDeleteFailure != null) {
      throw nextDeleteFailure!;
    }
    lastDeletedLogId = logId;
    lastDeletedPhotoUrl = photoUrl;
    storedLogs.removeWhere((item) => item.id == logId);
  }
}

void main() {
  group('WorkoutHistoryDetailScreen & WorkoutDetailScreen', () {
    late _FakeAuthRepository authRepository;
    late _FakeWorkoutRepository workoutRepository;
    late AuthProvider authProvider;
    late WorkoutProvider workoutProvider;

    setUp(() async {
      authRepository = _FakeAuthRepository();
      workoutRepository = _FakeWorkoutRepository();
      authProvider = AuthProvider(authRepository: authRepository);
      workoutProvider = WorkoutProvider(workoutRepository: workoutRepository);
      await authProvider.checkSession();
    });

    Widget testPhotoBuilder(
      BuildContext context,
      String photoUrl, {
      double? width,
      double? height,
      BoxFit fit = BoxFit.cover,
    }) {
      return Container(
        key: Key('mock_photo_$photoUrl'),
        width: width,
        height: height,
        color: AppTheme.activityGreen.withValues(alpha: 0.2),
        alignment: Alignment.center,
        child: const Icon(Icons.image_rounded),
      );
    }

    Future<void> pumpHistoryScreen(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<WorkoutProvider>.value(
              value: workoutProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: WorkoutHistoryDetailScreen(photoBuilder: testPhotoBuilder),
          ),
        ),
      );
    }

    testWidgets(
      'menampilkan loading state, error state + tombol Coba Lagi, lalu empty state saat data kosong',
      (WidgetTester tester) async {
        workoutRepository.pendingRequest = Completer<void>();

        await pumpHistoryScreen(tester);
        await tester.pump();

        expect(
          find.byKey(const Key('workout_history_loading_view')),
          findsOneWidget,
        );

        workoutRepository.nextFailure = const WorkoutFailure(
          'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
        );
        workoutRepository.pendingRequest!.complete();
        workoutRepository.pendingRequest = null;
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('workout_history_error_state')),
          findsOneWidget,
        );
        expect(
          find.text(
            'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
          ),
          findsOneWidget,
        );

        workoutRepository.nextFailure = null;
        await tester.tap(find.byKey(const Key('workout_history_retry_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('workout_history_error_state')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('workout_history_empty_state')),
          findsOneWidget,
        );
        expect(find.text('Belum Ada Riwayat Olahraga'), findsOneWidget);
      },
    );

    testWidgets(
      'memfilter daftar sesi berdasarkan jenis olahraga, membuka halaman Detail (foto, durasi, langkah, tanggal, catatan), dan menghapus sesi',
      (WidgetTester tester) async {
        final now = DateTime(2026, 12, 19, 7, 30);
        workoutRepository.storedLogs = <WorkoutLogModel>[
          WorkoutLogModel(
            id: 'w-run-1',
            userId: 'user-001',
            activityType: WorkoutActivityTypes.running,
            durationSeconds: 1500,
            stepsCount: 3200,
            photoUrl:
                'https://example.supabase.co/storage/v1/object/public/workout-photos/user-001/lari.jpg',
            note: 'Lari santai pagi di lapangan kampus',
            loggedAt: now,
          ),
          WorkoutLogModel(
            id: 'w-walk-2',
            userId: 'user-001',
            activityType: WorkoutActivityTypes.walking,
            durationSeconds: 900,
            stepsCount: 1400,
            loggedAt: now.subtract(const Duration(hours: 3)),
          ),
        ];

        await pumpHistoryScreen(tester);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('workout_history_item_w-run-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('workout_history_item_w-walk-2')),
          findsOneWidget,
        );

        // Filter ke Bersepeda (kosong) lalu kembali ke Semua via tombol aksi empty state
        final cyclingChip = find.byKey(
          const Key('workout_filter_chip_${WorkoutActivityTypes.cycling}'),
        );
        await tester.ensureVisible(cyclingChip);
        await tester.pumpAndSettle();
        await tester.tap(cyclingChip);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('workout_history_empty_state')),
          findsOneWidget,
        );
        expect(find.text('Belum Ada Sesi Bersepeda'), findsOneWidget);

        await tester.tap(find.text('Tampilkan Semua'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('workout_history_item_w-run-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('workout_history_item_w-walk-2')),
          findsOneWidget,
        );

        // Filter ke Lari Santai
        final runningChip = find.byKey(
          const Key('workout_filter_chip_${WorkoutActivityTypes.running}'),
        );
        await tester.ensureVisible(runningChip);
        await tester.pumpAndSettle();
        await tester.tap(runningChip);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('workout_history_item_w-run-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('workout_history_item_w-walk-2')),
          findsNothing,
        );

        // Buka Detail Olahraga
        await tester.tap(find.byKey(const Key('workout_history_item_w-run-1')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('workout_detail_screen')), findsOneWidget);
        expect(
          find.byKey(const Key('workout_detail_photo_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const Key(
              'mock_photo_https://example.supabase.co/storage/v1/object/public/workout-photos/user-001/lari.jpg',
            ),
          ),
          findsOneWidget,
        );
        expect(find.text(WorkoutActivityTypes.running), findsWidgets);
        expect(find.text('25 menit'), findsOneWidget);
        expect(find.text('3.200 langkah'), findsOneWidget);
        expect(
          find.text('Sabtu, 19 Desember 2026 pukul 07:30'),
          findsOneWidget,
        );
        expect(
          find.text('Lari santai pagi di lapangan kampus'),
          findsOneWidget,
        );

        // Uji batal hapus
        final deleteButton = find.byKey(
          const Key('workout_detail_delete_button'),
        );
        await tester.ensureVisible(deleteButton);
        await tester.pumpAndSettle();
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();
        expect(find.text('Hapus Sesi Olahraga?'), findsOneWidget);

        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(workoutRepository.lastDeletedLogId, isNull);

        // Konfirmasi hapus sesi
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('workout_delete_confirm_button')),
        );
        await tester.pumpAndSettle();

        expect(workoutRepository.lastDeletedLogId, 'w-run-1');
        expect(
          workoutRepository.lastDeletedPhotoUrl,
          'https://example.supabase.co/storage/v1/object/public/workout-photos/user-001/lari.jpg',
        );
        expect(find.byKey(const Key('workout_history_screen')), findsOneWidget);
        expect(find.text('Sesi olahraga berhasil dihapus.'), findsOneWidget);
        expect(
          find.byKey(const Key('workout_history_item_w-run-1')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'halaman Detail menampilkan fallback tanpa foto/catatan dan menangani gagal hapus tanpa crash',
      (WidgetTester tester) async {
        workoutRepository.storedLogs = <WorkoutLogModel>[
          WorkoutLogModel(
            id: 'w-stretch-1',
            userId: 'user-001',
            activityType: WorkoutActivityTypes.stretching,
            durationSeconds: 600,
            stepsCount: 0,
            loggedAt: DateTime(2026, 12, 19, 18, 15),
          ),
        ];

        await pumpHistoryScreen(tester);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('workout_history_item_w-stretch-1')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('workout_detail_no_photo_card')),
          findsOneWidget,
        );
        expect(
          find.text('Tidak ada catatan untuk sesi ini.'),
          findsOneWidget,
        );

        workoutRepository.nextDeleteFailure = const WorkoutFailure(
          'Tidak ada koneksi internet. Gagal menghapus sesi olahraga.',
        );

        await tester.tap(
          find.byKey(const Key('workout_detail_appbar_delete_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('workout_delete_confirm_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('workout_detail_screen')), findsOneWidget);
        expect(
          find.text(
            'Tidak ada koneksi internet. Gagal menghapus sesi olahraga.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'navigasi dari StartWorkoutScreen membuka WorkoutHistoryDetailScreen',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<WorkoutProvider>.value(
                value: workoutProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: StartWorkoutScreen(
                accelerometerStreamFactory: () =>
                    const Stream<AccelerometerEvent>.empty(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('workout_history_appbar_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('workout_history_screen')), findsOneWidget);
        expect(find.text('Riwayat Olahraga'), findsOneWidget);
      },
    );
  });
}
