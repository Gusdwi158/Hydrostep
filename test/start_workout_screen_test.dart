import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';

final Uint8List _samplePngBytes = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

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
  WorkoutFailure? nextUploadFailure;
  Completer<void>? pendingRequest;
  Completer<void>? pendingUpload;
  int uploadCallCount = 0;
  int addCallCount = 0;
  String? lastUploadedFileName;
  WorkoutLogModel? lastAddedLog;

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

  @override
  Future<String> uploadWorkoutPhotoBytes({
    required String userId,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) async {
    if (pendingUpload != null) {
      await pendingUpload!.future;
    }
    if (nextUploadFailure != null) {
      throw nextUploadFailure!;
    }
    uploadCallCount++;
    lastUploadedFileName = fileName;
    return 'https://example.supabase.co/storage/v1/object/public/workout-photos/$userId/$fileName';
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
    addCallCount++;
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
    lastAddedLog = created;
    return created;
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
      WorkoutPhotoPicker? photoPicker,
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
              photoPicker: photoPicker,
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

    Future<void> scrollToWidget(
      WidgetTester tester,
      Finder finder, {
      double delta = 250,
    }) async {
      await tester.scrollUntilVisible(
        finder,
        delta,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'memvalidasi durasi > 0 saat menyimpan sesi sebelum timer berjalan',
      (WidgetTester tester) async {
        await pumpStartWorkoutScreen(
          tester,
          accelerometerStreamFactory: () =>
              const Stream<AccelerometerEvent>.empty(),
        );
        await tester.pumpAndSettle();

        final saveButton = find.byKey(
          const Key('workout_save_session_button'),
        );
        await scrollToWidget(tester, saveButton);
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('workout_duration_validation_error')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Durasi olahraga harus lebih dari 0 detik'),
          findsWidgets,
        );
        expect(workoutRepository.addCallCount, 0);
        expect(workoutRepository.uploadCallCount, 0);
      },
    );

    testWidgets(
      'mengambil foto dari Kamera/Galeri, melihat preview, mengisi catatan, menampilkan loading upload, dan menyimpan sesi beserta photo_url',
      (WidgetTester tester) async {
        final pickedSources = <ImageSource>[];
        workoutRepository.pendingUpload = Completer<void>();

        await pumpStartWorkoutScreen(
          tester,
          accelerometerStreamFactory: () =>
              const Stream<AccelerometerEvent>.empty(),
          photoPicker: (source) async {
            pickedSources.add(source);
            final fileName = source == ImageSource.camera
                ? 'kamera_lari.png'
                : 'galeri_lari.png';
            return XFile.fromData(
              _samplePngBytes,
              name: fileName,
              path: fileName,
            );
          },
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(
            const Key('workout_activity_chip_${WorkoutActivityTypes.running}'),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const Key('workout_start_button')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 4));

        final simulate50Button = find.byKey(
          const Key('workout_simulate_50_steps_button'),
        );
        await tester.scrollUntilVisible(
          simulate50Button,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(simulate50Button);
        await tester.pump();
        await tester.tap(simulate50Button);
        await tester.pump();

        final stopButton = find.byKey(const Key('workout_stop_button'));
        await tester.scrollUntilVisible(
          stopButton,
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(stopButton);
        await tester.pump();
        await tester.tap(stopButton);
        await tester.pumpAndSettle();

        final cameraButton = find.byKey(
          const Key('workout_pick_camera_button'),
        );
        await scrollToWidget(tester, cameraButton);
        expect(
          find.byKey(const Key('workout_photo_empty_preview')),
          findsOneWidget,
        );

        await tester.tap(cameraButton);
        await tester.pumpAndSettle();
        expect(pickedSources, <ImageSource>[ImageSource.camera]);
        expect(find.byKey(const Key('workout_photo_preview')), findsOneWidget);
        expect(find.text('kamera_lari.png'), findsOneWidget);

        final removePhotoButton = find.byKey(
          const Key('workout_remove_photo_button'),
        );
        await scrollToWidget(tester, removePhotoButton);
        await tester.tap(removePhotoButton);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('workout_photo_empty_preview')),
          findsOneWidget,
        );

        final galleryButton = find.byKey(
          const Key('workout_pick_gallery_button'),
        );
        await scrollToWidget(tester, galleryButton, delta: -200);
        await tester.tap(galleryButton);
        await tester.pumpAndSettle();
        expect(
          pickedSources,
          <ImageSource>[ImageSource.camera, ImageSource.gallery],
        );
        expect(find.byKey(const Key('workout_photo_preview')), findsOneWidget);
        expect(find.text('galeri_lari.png'), findsOneWidget);

        final noteInput = find.byKey(const Key('workout_note_input'));
        await scrollToWidget(tester, noteInput);
        await tester.enterText(noteInput, 'Lari pagi santai di lapangan');
        await tester.pump();

        final saveButton = find.byKey(
          const Key('workout_save_session_button'),
        );
        await scrollToWidget(tester, saveButton);
        await tester.tap(saveButton);
        await tester.pump();

        expect(
          find.byKey(const Key('workout_upload_loading_indicator')),
          findsOneWidget,
        );
        expect(
          find.text('Mengunggah foto bukti olahraga ke server...'),
          findsOneWidget,
        );
        expect(find.text('Mengunggah Foto...'), findsOneWidget);

        workoutRepository.pendingUpload!.complete();
        await tester.pumpAndSettle();

        expect(workoutRepository.uploadCallCount, 1);
        expect(workoutRepository.lastUploadedFileName, 'galeri_lari.png');
        expect(workoutRepository.addCallCount, 1);
        expect(workoutRepository.lastAddedLog, isNotNull);
        expect(
          workoutRepository.lastAddedLog!.activityType,
          WorkoutActivityTypes.running,
        );
        expect(workoutRepository.lastAddedLog!.durationSeconds, 4);
        expect(workoutRepository.lastAddedLog!.stepsCount, 50);
        expect(
          workoutRepository.lastAddedLog!.note,
          'Lari pagi santai di lapangan',
        );
        expect(
          workoutRepository.lastAddedLog!.photoUrl,
          contains('workout-photos/user-001/galeri_lari.png'),
        );

        expect(
          find.text('Sesi olahraga dan foto bukti berhasil disimpan!'),
          findsOneWidget,
        );
        expect(workoutProvider.sessionsCount, 1);
        expect(workoutProvider.totalStepsCount, 50);
        expect(
          find.byKey(const Key('workout_photo_empty_preview')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'menangani error izin kamera dan kegagalan upload tanpa menghilangkan data sesi',
      (WidgetTester tester) async {
        var shouldFailPick = true;

        await pumpStartWorkoutScreen(
          tester,
          accelerometerStreamFactory: () =>
              const Stream<AccelerometerEvent>.empty(),
          photoPicker: (source) async {
            if (shouldFailPick) {
              throw PlatformException(
                code: 'camera_access_denied',
                message: 'Permission denied',
              );
            }
            return XFile.fromData(
              _samplePngBytes,
              name: 'bukti_gagal.png',
              path: 'bukti_gagal.png',
            );
          },
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('workout_start_button')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        await tester.tap(find.byKey(const Key('workout_stop_button')));
        await tester.pumpAndSettle();

        final cameraButton = find.byKey(
          const Key('workout_pick_camera_button'),
        );
        await scrollToWidget(tester, cameraButton);
        await tester.tap(cameraButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('workout_photo_error_message')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Izin akses kamera/galeri ditolak'),
          findsOneWidget,
        );

        shouldFailPick = false;
        final galleryButton = find.byKey(
          const Key('workout_pick_gallery_button'),
        );
        await scrollToWidget(tester, galleryButton);
        await tester.tap(galleryButton);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('workout_photo_preview')), findsOneWidget);

        workoutRepository.nextUploadFailure = const WorkoutFailure(
          'Tidak ada koneksi internet. Gagal mengunggah foto olahraga.',
        );

        final saveButton = find.byKey(
          const Key('workout_save_session_button'),
        );
        await scrollToWidget(tester, saveButton);
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Tidak ada koneksi internet. Gagal mengunggah foto olahraga.',
          ),
          findsWidgets,
        );
        expect(workoutRepository.addCallCount, 0);
        expect(find.byKey(const Key('workout_photo_preview')), findsOneWidget);
      },
    );
  });
}
