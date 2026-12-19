import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/core/utils/formatters.dart';
import 'package:hydrostep/main.dart';
import 'package:hydrostep/models/dashboard_summary_model.dart';
import 'package:hydrostep/models/profile_model.dart';
import 'package:hydrostep/models/water_log_model.dart';
import 'package:hydrostep/models/workout_log_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/dashboard_provider.dart';
import 'package:hydrostep/providers/water_provider.dart';
import 'package:hydrostep/providers/workout_provider.dart';
import 'package:hydrostep/repositories/auth_repository.dart';
import 'package:hydrostep/repositories/dashboard_repository.dart';
import 'package:hydrostep/repositories/water_repository.dart';
import 'package:hydrostep/repositories/workout_repository.dart';

class _FakeAuthRepository extends AuthRepository {
  UserProfileModel? storedProfile = const UserProfileModel(
    id: 'user-001',
    fullName: 'Bagus Brihaspati',
    dailyWaterTargetMl: 2000,
    dailyStepTarget: 5000,
  );
  String? storedEmail = 'bagus@example.com';

  @override
  bool get isAvailable => true;

  @override
  String? get currentUserEmail => storedEmail;

  @override
  Future<UserProfileModel?> checkActiveSession() async => storedProfile;

  @override
  Future<UserProfileModel?> getProfile(String userId) async => storedProfile;

  @override
  Future<void> logout() async {
    storedProfile = null;
    storedEmail = null;
  }
}

class _FakeDashboardRepository extends DashboardRepository {
  DashboardSummaryModel nextSummary = const DashboardSummaryModel();
  DashboardFailure? nextFailure;
  Completer<void>? pendingRequest;
  int fetchCount = 0;

  @override
  bool get isAvailable => true;

  @override
  Future<DashboardSummaryModel> getTodaySummary({
    required String userId,
    int fallbackWaterTargetMl = AppConstants.defaultDailyWaterTargetMl,
    int fallbackStepTarget = AppConstants.defaultDailyStepTarget,
    DateTime? referenceDate,
  }) async {
    fetchCount++;
    if (pendingRequest != null) {
      await pendingRequest!.future;
    }
    if (nextFailure != null) {
      throw nextFailure!;
    }
    return nextSummary;
  }
}

class _FakeWaterRepository extends WaterRepository {
  List<WaterLogModel> storedLogs = <WaterLogModel>[];
  int storedTargetMl = AppConstants.defaultDailyWaterTargetMl;
  WaterFailure? nextFailure;
  int fetchCount = 0;

  @override
  bool get isAvailable => true;

  @override
  Future<List<WaterLogModel>> getWaterLogs({
    required String userId,
    DateTime? date,
  }) async {
    fetchCount++;
    if (nextFailure != null) {
      throw nextFailure!;
    }
    return List<WaterLogModel>.from(storedLogs);
  }

  @override
  Future<int> getDailyWaterTarget({
    required String userId,
    int fallbackTargetMl = AppConstants.defaultDailyWaterTargetMl,
  }) async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    return storedTargetMl;
  }

  @override
  Future<WaterLogModel> addWaterLog({
    required String userId,
    required int amountMl,
    String? note,
    DateTime? loggedAt,
  }) async {
    final created = WaterLogModel(
      id: 'water-${storedLogs.length + 1}',
      userId: userId,
      amountMl: amountMl,
      note: note,
      loggedAt: loggedAt ?? DateTime.now(),
    );
    storedLogs.insert(0, created);
    return created;
  }

  @override
  Future<WaterLogModel> updateWaterLog({
    required String logId,
    required String userId,
    required int amountMl,
    String? note,
    DateTime? loggedAt,
  }) async {
    final index = storedLogs.indexWhere((item) => item.id == logId);
    final existing = index >= 0 ? storedLogs[index] : null;
    final updated = WaterLogModel(
      id: logId,
      userId: userId,
      amountMl: amountMl,
      note: note,
      loggedAt: loggedAt ?? existing?.loggedAt ?? DateTime.now(),
    );
    if (index >= 0) {
      storedLogs[index] = updated;
    }
    return updated;
  }

  @override
  Future<void> deleteWaterLog({
    required String logId,
    required String userId,
  }) async {
    storedLogs.removeWhere((item) => item.id == logId);
  }

  @override
  Future<int> updateDailyWaterTarget({
    required String userId,
    required int targetMl,
  }) async {
    storedTargetMl = targetMl;
    return storedTargetMl;
  }
}

class _FakeWorkoutRepository extends WorkoutRepository {
  List<WorkoutLogModel> storedLogs = <WorkoutLogModel>[];
  int storedStepTarget = AppConstants.defaultDailyStepTarget;
  WorkoutFailure? nextFailure;
  int fetchCount = 0;

  @override
  bool get isAvailable => true;

  @override
  Future<List<WorkoutLogModel>> getWorkoutLogs({
    required String userId,
    DateTime? date,
    String? activityType,
  }) async {
    fetchCount++;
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
    storedLogs.removeWhere((item) => item.id == logId);
  }
}

void main() {
  group('AppFormatters', () {
    test('formatNumber menambahkan pemisah ribuan titik', () {
      expect(AppFormatters.formatNumber(0), '0');
      expect(AppFormatters.formatNumber(750), '750');
      expect(AppFormatters.formatNumber(2000), '2.000');
      expect(AppFormatters.formatNumber(12500), '12.500');
    });

    test('formatDuration memformat detik, menit, dan jam dengan jelas', () {
      expect(AppFormatters.formatDuration(0), '0 menit');
      expect(AppFormatters.formatDuration(45), '45 detik');
      expect(AppFormatters.formatDuration(1800), '30 menit');
      expect(AppFormatters.formatDuration(3600), '1 jam');
      expect(AppFormatters.formatDuration(3900), '1 jam 5 mnt');
    });

    test('formatIndonesianDate menghasilkan tanggal Bahasa Indonesia', () {
      final date = DateTime(2026, 12, 18);
      expect(AppFormatters.formatIndonesianDate(date), 'Jumat, 18 Desember 2026');
    });
  });

  group('DashboardSummaryModel & DashboardRepository', () {
    test('menghitung progres air, sisa target, dan status kosong dengan tepat', () {
      const empty = DashboardSummaryModel();
      expect(empty.isEmpty, isTrue);
      expect(empty.waterProgress, 0);
      expect(empty.waterPercentage, 0);
      expect(empty.remainingWaterMl, 2000);

      const active = DashboardSummaryModel(
        todayWaterMl: 1250,
        dailyWaterTargetMl: 2000,
        waterLogsCount: 4,
        todayWorkoutDurationSeconds: 2100,
        todayStepsCount: 3200,
        dailyStepTarget: 5000,
        workoutSessionsCount: 1,
      );
      expect(active.isEmpty, isFalse);
      expect(active.waterProgress, closeTo(0.625, 0.001));
      expect(active.waterPercentage, 63);
      expect(active.remainingWaterMl, 750);
      expect(active.isWaterTargetReached, isFalse);
      expect(active.stepPercentage, 64);

      const exceeded = DashboardSummaryModel(
        todayWaterMl: 2500,
        dailyWaterTargetMl: 2000,
        waterLogsCount: 6,
      );
      expect(exceeded.waterProgress, 1.0);
      expect(exceeded.remainingWaterMl, 0);
      expect(exceeded.isWaterTargetReached, isTrue);
    });

    test('buildSummaryFromRows menjumlahkan log air dan olahraga hari ini', () {
      final summary = DashboardRepository.buildSummaryFromRows(
        profileData: const <String, dynamic>{
          'daily_water_target_ml': 2500,
          'daily_step_target': 6000,
        },
        waterRows: const <Map<String, dynamic>>[
          <String, dynamic>{'amount_ml': 250},
          <String, dynamic>{'amount_ml': 500},
        ],
        workoutRows: const <Map<String, dynamic>>[
          <String, dynamic>{'duration_seconds': 900, 'steps_count': 1200},
          <String, dynamic>{'duration_seconds': 1200, 'steps_count': 2000},
        ],
      );

      expect(summary.todayWaterMl, 750);
      expect(summary.dailyWaterTargetMl, 2500);
      expect(summary.waterLogsCount, 2);
      expect(summary.todayWorkoutDurationSeconds, 2100);
      expect(summary.todayStepsCount, 3200);
      expect(summary.dailyStepTarget, 6000);
      expect(summary.workoutSessionsCount, 2);
    });

    test('mapUnknownErrorMessage menerjemahkan error jaringan ke Bahasa Indonesia', () {
      expect(
        DashboardRepository.mapUnknownErrorMessage('SocketException: Failed host lookup'),
        contains('Periksa koneksi internet'),
      );
    });
  });

  group('DashboardProvider', () {
    late _FakeDashboardRepository repository;
    late DashboardProvider provider;

    setUp(() {
      repository = _FakeDashboardRepository();
      provider = DashboardProvider(dashboardRepository: repository);
    });

    test('loadTodaySummary memperbarui ringkasan dan reset membersihkan state', () async {
      repository.nextSummary = const DashboardSummaryModel(
        todayWaterMl: 1000,
        dailyWaterTargetMl: 2000,
        waterLogsCount: 3,
        todayWorkoutDurationSeconds: 1500,
        todayStepsCount: 2500,
        dailyStepTarget: 5000,
        workoutSessionsCount: 1,
      );

      await provider.loadTodaySummary(userId: 'user-001');

      expect(provider.hasLoaded, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.summary.todayWaterMl, 1000);
      expect(provider.summary.todayStepsCount, 2500);

      provider.applyWaterUpdate(todayWaterMl: 1500, waterLogsCount: 4);
      expect(provider.summary.todayWaterMl, 1500);

      provider.reset();
      expect(provider.hasLoaded, isFalse);
      expect(provider.summary.todayWaterMl, 0);
      expect(provider.loadedUserId, isNull);
    });

    test('loadTodaySummary menyimpan pesan error ramah pengguna saat gagal', () async {
      repository.nextFailure = const DashboardFailure(
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      );

      await provider.loadTodaySummary(userId: 'user-001');

      expect(provider.hasLoaded, isFalse);
      expect(provider.isLoading, isFalse);
      expect(
        provider.errorMessage,
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      );
    });
  });

  group('MainNavigationScreen & DashboardScreen', () {
    late _FakeAuthRepository authRepository;
    late _FakeDashboardRepository dashboardRepository;
    late _FakeWaterRepository waterRepository;
    late _FakeWorkoutRepository workoutRepository;
    late AuthProvider authProvider;
    late DashboardProvider dashboardProvider;
    late WaterProvider waterProvider;
    late WorkoutProvider workoutProvider;

    setUp(() async {
      authRepository = _FakeAuthRepository();
      dashboardRepository = _FakeDashboardRepository();
      waterRepository = _FakeWaterRepository();
      workoutRepository = _FakeWorkoutRepository();
      authProvider = AuthProvider(authRepository: authRepository);
      dashboardProvider = DashboardProvider(
        dashboardRepository: dashboardRepository,
      );
      waterProvider = WaterProvider(waterRepository: waterRepository);
      workoutProvider = WorkoutProvider(workoutRepository: workoutRepository);
      await authProvider.checkSession();
    });

    Future<void> pumpAuthenticatedApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        HydroStepApp(
          isSupabaseReady: true,
          authProvider: authProvider,
          dashboardProvider: dashboardProvider,
          waterProvider: waterProvider,
          workoutProvider: workoutProvider,
        ),
      );
    }

    testWidgets('menampilkan loading state lalu empty state ketika data hari ini kosong', (
      WidgetTester tester,
    ) async {
      dashboardRepository.pendingRequest = Completer<void>();
      dashboardRepository.nextSummary = const DashboardSummaryModel();

      await pumpAuthenticatedApp(tester);
      await tester.pump();

      expect(find.byKey(const Key('dashboard_loading_view')), findsOneWidget);

      dashboardRepository.pendingRequest!.complete();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_empty_state')), findsOneWidget);
      expect(find.text('Belum Ada Aktivitas Hari Ini'), findsOneWidget);
      expect(find.text('0 ml'), findsOneWidget);
      expect(find.text('/ 2.000 ml'), findsOneWidget);
      expect(find.text('0 menit'), findsOneWidget);
      expect(find.text('0 langkah'), findsOneWidget);
    });

    testWidgets('menampilkan ringkasan hidrasi, olahraga, dan pull-to-refresh', (
      WidgetTester tester,
    ) async {
      waterRepository.storedLogs = <WaterLogModel>[
        WaterLogModel(
          id: 'w-1',
          userId: 'user-001',
          amountMl: 750,
          loggedAt: DateTime.now(),
        ),
        WaterLogModel(
          id: 'w-2',
          userId: 'user-001',
          amountMl: 500,
          loggedAt: DateTime.now(),
        ),
      ];
      workoutRepository.storedLogs = <WorkoutLogModel>[
        WorkoutLogModel(
          id: 'wk-1',
          userId: 'user-001',
          activityType: WorkoutActivityTypes.walking,
          durationSeconds: 900,
          stepsCount: 1200,
          loggedAt: DateTime.now(),
        ),
        WorkoutLogModel(
          id: 'wk-2',
          userId: 'user-001',
          activityType: WorkoutActivityTypes.running,
          durationSeconds: 1200,
          stepsCount: 2000,
          loggedAt: DateTime.now(),
        ),
      ];
      dashboardRepository.nextSummary = const DashboardSummaryModel(
        todayWaterMl: 1250,
        dailyWaterTargetMl: 2000,
        waterLogsCount: 2,
        todayWorkoutDurationSeconds: 2100,
        todayStepsCount: 3200,
        dailyStepTarget: 5000,
        workoutSessionsCount: 2,
      );

      await pumpAuthenticatedApp(tester);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_empty_state')), findsNothing);
      expect(find.text('Halo, Bagus Brihaspati!'), findsOneWidget);
      expect(find.text('1.250 ml'), findsOneWidget);
      expect(find.text('/ 2.000 ml'), findsOneWidget);
      expect(find.text('63%'), findsOneWidget);
      expect(find.text('35 menit'), findsOneWidget);
      expect(find.text('3.200 langkah'), findsOneWidget);
      expect(find.text('64%'), findsOneWidget);

      waterRepository.storedLogs = <WaterLogModel>[
        WaterLogModel(
          id: 'w-1',
          userId: 'user-001',
          amountMl: 1250,
          loggedAt: DateTime.now(),
        ),
        WaterLogModel(
          id: 'w-2',
          userId: 'user-001',
          amountMl: 750,
          loggedAt: DateTime.now(),
        ),
      ];
      workoutRepository.storedLogs = <WorkoutLogModel>[
        WorkoutLogModel(
          id: 'wk-1',
          userId: 'user-001',
          activityType: WorkoutActivityTypes.walking,
          durationSeconds: 1200,
          stepsCount: 2500,
          loggedAt: DateTime.now(),
        ),
        WorkoutLogModel(
          id: 'wk-2',
          userId: 'user-001',
          activityType: WorkoutActivityTypes.running,
          durationSeconds: 1200,
          stepsCount: 2500,
          loggedAt: DateTime.now(),
        ),
      ];
      dashboardRepository.nextSummary = const DashboardSummaryModel(
        todayWaterMl: 2000,
        dailyWaterTargetMl: 2000,
        waterLogsCount: 2,
        todayWorkoutDurationSeconds: 2400,
        todayStepsCount: 5000,
        dailyStepTarget: 5000,
        workoutSessionsCount: 2,
      );

      final previousWaterFetchCount = waterRepository.fetchCount;
      final previousWorkoutFetchCount = workoutRepository.fetchCount;
      await tester.fling(
        find.byType(ListView),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(dashboardRepository.fetchCount, 2);
      expect(waterRepository.fetchCount, greaterThan(previousWaterFetchCount));
      expect(
        workoutRepository.fetchCount,
        greaterThan(previousWorkoutFetchCount),
      );
      expect(find.text('2.000 ml'), findsOneWidget);
      expect(find.text('Target minum air harian sudah tercapai!'), findsOneWidget);
      expect(find.text('40 menit'), findsOneWidget);
      expect(find.text('5.000 langkah'), findsOneWidget);
    });

    testWidgets('menampilkan error state dan tombol Coba Lagi yang memulihkan data', (
      WidgetTester tester,
    ) async {
      dashboardRepository.nextFailure = const DashboardFailure(
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      );

      await pumpAuthenticatedApp(tester);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_error_state')), findsOneWidget);
      expect(
        find.text(
          'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
        ),
        findsOneWidget,
      );

      dashboardRepository.nextFailure = null;
      waterRepository.storedLogs = <WaterLogModel>[
        WaterLogModel(
          id: 'w-1',
          userId: 'user-001',
          amountMl: 500,
          loggedAt: DateTime.now(),
        ),
      ];
      dashboardRepository.nextSummary = const DashboardSummaryModel(
        todayWaterMl: 500,
        dailyWaterTargetMl: 2000,
        waterLogsCount: 1,
      );

      await tester.tap(find.byKey(const Key('dashboard_retry_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_error_state')), findsNothing);
      expect(find.text('500 ml'), findsOneWidget);
    });

    testWidgets('perubahan log air dan target di WaterProvider langsung sinkron ke Dashboard', (
      WidgetTester tester,
    ) async {
      await pumpAuthenticatedApp(tester);
      await tester.pumpAndSettle();

      expect(find.text('0 ml'), findsOneWidget);

      await waterProvider.addWaterLog(userId: 'user-001', amountMl: 500);
      await tester.pumpAndSettle();
      expect(find.text('500 ml'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);

      await waterProvider.updateDailyTarget(userId: 'user-001', targetMl: 1000);
      await tester.pumpAndSettle();
      expect(find.text('/ 1.000 ml'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);

      final logId = waterProvider.logs.first.id;
      await waterProvider.updateWaterLog(
        logId: logId,
        userId: 'user-001',
        amountMl: 750,
      );
      await tester.pumpAndSettle();
      expect(find.text('750 ml'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);

      await waterProvider.deleteWaterLog(logId: logId, userId: 'user-001');
      await tester.pumpAndSettle();
      expect(find.text('0 ml'), findsOneWidget);
      expect(find.byKey(const Key('dashboard_empty_state')), findsOneWidget);
    });

    testWidgets('perubahan sesi olahraga di WorkoutProvider langsung sinkron ke Dashboard', (
      WidgetTester tester,
    ) async {
      await pumpAuthenticatedApp(tester);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_empty_state')), findsOneWidget);
      expect(find.text('0 menit'), findsOneWidget);
      expect(find.text('0 langkah'), findsOneWidget);

      await workoutProvider.addWorkoutLog(
        userId: 'user-001',
        activityType: WorkoutActivityTypes.running,
        durationSeconds: 1500,
        stepsCount: 2500,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_empty_state')), findsNothing);
      expect(find.text('25 menit'), findsOneWidget);
      expect(find.text('2.500 langkah'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('1 sesi olahraga tercatat hari ini'), findsOneWidget);

      final workoutLogId = workoutProvider.logs.first.id;
      await workoutProvider.updateWorkoutLog(
        logId: workoutLogId,
        userId: 'user-001',
        activityType: WorkoutActivityTypes.running,
        durationSeconds: 1800,
        stepsCount: 4000,
      );
      await tester.pumpAndSettle();

      expect(find.text('30 menit'), findsOneWidget);
      expect(find.text('4.000 langkah'), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);

      await workoutProvider.deleteWorkoutLog(
        logId: workoutLogId,
        userId: 'user-001',
      );
      await tester.pumpAndSettle();

      expect(find.text('0 menit'), findsOneWidget);
      expect(find.text('0 langkah'), findsOneWidget);
      expect(find.byKey(const Key('dashboard_empty_state')), findsOneWidget);
    });

    testWidgets('Bottom Navigation Bar dan aksi cepat berpindah antar 4 tab', (
      WidgetTester tester,
    ) async {
      waterRepository.storedLogs = <WaterLogModel>[
        WaterLogModel(
          id: 'w-1',
          userId: 'user-001',
          amountMl: 500,
          loggedAt: DateTime.now(),
        ),
      ];
      dashboardRepository.nextSummary = const DashboardSummaryModel(
        todayWaterMl: 500,
        dailyWaterTargetMl: 2000,
        waterLogsCount: 1,
      );

      await pumpAuthenticatedApp(tester);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('main_navigation_bar')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('dashboard_quick_water_button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('dashboard_quick_water_button')));
      await tester.pumpAndSettle();
      expect(find.text('Hidrasi & Target'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_workout')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('start_workout_screen')), findsOneWidget);
      expect(find.text('Pilih Jenis Olahraga'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_profile')));
      await tester.pumpAndSettle();
      expect(find.text('Profil & About'), findsOneWidget);
      expect(find.byKey(const Key('profile_logout_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_dashboard')));
      await tester.pumpAndSettle();
      expect(find.text('Dashboard ${AppConstants.appName}'), findsOneWidget);
    });
  });
}
