import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/core/utils/workout_step_detector.dart';
import 'package:hydrostep/models/profile_model.dart';
import 'package:hydrostep/models/workout_log_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/workout_provider.dart';
import 'package:hydrostep/repositories/auth_repository.dart';
import 'package:hydrostep/repositories/workout_repository.dart';
import 'package:hydrostep/screens/workout/start_workout_screen.dart';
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
  Completer<void>? pendingRequest;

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
    return List<WorkoutLogModel>.from(storedLogs);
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
}

void main() {
  group('WorkoutStepDetector', () {
    test('mengabaikan gravitasi diam dan menghitung ayunan langkah dengan cooldown', () {
      final detector = WorkoutStepDetector();
      final t0 = DateTime(2026, 12, 19, 7, 0, 0);

      expect(detector.processSample(x: 0, y: 9.8, z: 0, timestamp: t0), isFalse);
      expect(
        detector.processSample(
          x: 0,
          y: 9.85,
          z: 0,
          timestamp: t0.add(const Duration(milliseconds: 100)),
        ),
        isFalse,
      );

      expect(
        detector.processSample(
          x: 0,
          y: 14.2,
          z: 0,
          timestamp: t0.add(const Duration(milliseconds: 200)),
        ),
        isTrue,
      );

      // Masih dalam cooldown < 300ms
      expect(
        detector.processSample(
          x: 0,
          y: 14.5,
          z: 0,
          timestamp: t0.add(const Duration(milliseconds: 350)),
        ),
        isFalse,
      );

      // Setelah melewati cooldown >= 300ms
      expect(
        detector.processSample(
          x: 0,
          y: 15.0,
          z: 0,
          timestamp: t0.add(const Duration(milliseconds: 550)),
        ),
        isTrue,
      );

      detector.reset();
      expect(
        detector.processSample(
          x: 0,
          y: 14.0,
          z: 0,
          timestamp: t0.add(const Duration(milliseconds: 700)),
        ),
        isFalse,
      );
    });
  });

  group('StartWorkoutScreen', () {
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

    Future<void> pumpStartWorkoutScreen(
      WidgetTester tester, {
      AccelerometerStreamFactory? accelerometerStreamFactory,
    }) async {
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
              accelerometerStreamFactory: accelerometerStreamFactory,
            ),
          ),
        ),
      );
    }

    testWidgets(
      'memilih jenis olahraga, menjalankan/pause/resume/stop/reset timer, dan menghitung langkah accelerometer',
      (WidgetTester tester) async {
        final sensorController = StreamController<AccelerometerEvent>.broadcast();
        addTearDown(sensorController.close);

        await pumpStartWorkoutScreen(
          tester,
          accelerometerStreamFactory: () => sensorController.stream,
        );
        await tester.pumpAndSettle();

        expect(find.text('Mulai Olahraga'), findsOneWidget);
        expect(find.text('00:00'), findsOneWidget);

        await tester.tap(
          find.byKey(
            const Key('workout_activity_chip_${WorkoutActivityTypes.running}'),
          ),
        );
        await tester.pump();
        expect(find.text(WorkoutActivityTypes.running), findsWidgets);

        await tester.tap(find.byKey(const Key('workout_start_button')));
        await tester.pump();
        expect(find.text('Sedang Berjalan'), findsOneWidget);

        await tester.pump(const Duration(seconds: 2));
        expect(find.text('00:02'), findsOneWidget);

        sensorController.add(AccelerometerEvent(0, 9.8, 0, DateTime(2026)));
        await tester.pump();
        sensorController.add(AccelerometerEvent(0, 14.5, 0, DateTime(2026)));
        await tester.pump();
        expect(find.text('1 langkah'), findsOneWidget);

        await tester.tap(find.byKey(const Key('workout_pause_button')));
        await tester.pump();
        expect(find.text('Dijeda'), findsOneWidget);

        // Selama jeda, timer dan sensor tidak menambah angka
        await tester.pump(const Duration(seconds: 3));
        sensorController.add(AccelerometerEvent(0, 16.0, 0, DateTime(2026)));
        await tester.pump();
        expect(find.text('00:02'), findsOneWidget);
        expect(find.text('1 langkah'), findsOneWidget);

        await tester.tap(find.byKey(const Key('workout_resume_button')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('00:03'), findsOneWidget);

        await tester.tap(find.byKey(const Key('workout_stop_button')));
        await tester.pumpAndSettle();
        expect(find.text('Sesi Selesai'), findsOneWidget);
        expect(
          find.byKey(const Key('workout_completed_summary_card')),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.byKey(const Key('workout_reset_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('workout_reset_button')));
        await tester.pumpAndSettle();
        expect(find.text('Siap Dimulai'), findsOneWidget);
        expect(find.text('00:00'), findsOneWidget);
        expect(find.text('0 langkah'), findsOneWidget);
      },
    );

    testWidgets(
      'menangani sensor error dengan fallback aman emulator (+10, +50, dan input manual)',
      (WidgetTester tester) async {
        final sensorController = StreamController<AccelerometerEvent>.broadcast();
        addTearDown(sensorController.close);

        await pumpStartWorkoutScreen(
          tester,
          accelerometerStreamFactory: () => sensorController.stream,
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('workout_start_button')));
        await tester.pump();

        sensorController.addError(Exception('Accelerometer unavailable'));
        await tester.pump();

        expect(
          find.textContaining('Sensor Accelerometer tidak tersedia'),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.byKey(const Key('workout_simulate_10_steps_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.byKey(const Key('workout_simulate_10_steps_button')),
        );
        await tester.pump();
        expect(find.text('10 langkah'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('workout_simulate_50_steps_button')),
        );
        await tester.pump();
        expect(find.text('60 langkah'), findsOneWidget);

        await tester.tap(find.byKey(const Key('workout_manual_steps_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('workout_manual_steps_input')),
          '320',
        );
        await tester.tap(
          find.byKey(const Key('workout_manual_steps_save_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('320 langkah'), findsOneWidget);
      },
    );

    testWidgets(
      'menampilkan loading state dan error state dengan tombol Coba Lagi pada ringkasan harian',
      (WidgetTester tester) async {
        workoutRepository.pendingRequest = Completer<void>();

        await pumpStartWorkoutScreen(
          tester,
          accelerometerStreamFactory: () =>
              const Stream<AccelerometerEvent>.empty(),
        );
        await tester.pump();

        expect(find.byKey(const Key('workout_loading_view')), findsOneWidget);

        workoutRepository.nextFailure = const WorkoutFailure(
          'Tidak ada koneksi internet.',
        );
        workoutRepository.pendingRequest!.complete();
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('workout_error_state')), findsOneWidget);
        expect(find.text('Tidak ada koneksi internet.'), findsOneWidget);

        workoutRepository.nextFailure = null;
        await tester.tap(find.byKey(const Key('workout_retry_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('workout_error_state')), findsNothing);
        expect(
          find.byKey(const Key('workout_today_summary_card')),
          findsOneWidget,
        );
      },
    );
  });
}
