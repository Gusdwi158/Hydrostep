import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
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
import 'package:hydrostep/screens/water/water_history_screen.dart';
import 'package:hydrostep/screens/water/water_target_screen.dart';
import 'package:hydrostep/screens/workout/start_workout_screen.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';

class _NegAuthRepository extends AuthRepository {
  UserProfileModel? storedProfile = const UserProfileModel(
    id: 'user-001',
    fullName: 'Bagus Brihaspati',
    dailyWaterTargetMl: 2000,
    dailyStepTarget: 5000,
  );
  String? storedEmail = 'bagus@example.com';
  AuthFailure? nextFailure;

  @override
  bool get isAvailable => true;

  @override
  String? get currentUserEmail => storedEmail;

  @override
  Future<UserProfileModel?> checkActiveSession() async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    return storedProfile;
  }

  @override
  Future<UserProfileModel?> getProfile(String userId) async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    return storedProfile;
  }

  @override
  Future<void> logout() async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    storedProfile = null;
    storedEmail = null;
  }
}

class _NegDashboardRepository extends DashboardRepository {
  DashboardFailure? nextFailure;

  @override
  bool get isAvailable => true;

  @override
  Future<DashboardSummaryModel> getTodaySummary({
    required String userId,
    int fallbackWaterTargetMl = AppConstants.defaultDailyWaterTargetMl,
    int fallbackStepTarget = AppConstants.defaultDailyStepTarget,
    DateTime? referenceDate,
  }) async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    return DashboardSummaryModel(
      dailyWaterTargetMl: fallbackWaterTargetMl,
      dailyStepTarget: fallbackStepTarget,
    );
  }
}

class _NegWaterRepository extends WaterRepository {
  List<WaterLogModel> storedLogs = <WaterLogModel>[];
  int storedTargetMl = AppConstants.defaultDailyWaterTargetMl;
  WaterFailure? nextFailure;
  WaterFailure? nextMutationFailure;
  int addCalls = 0;
  int updateCalls = 0;
  int targetCalls = 0;

  @override
  bool get isAvailable => true;

  @override
  Future<List<WaterLogModel>> getWaterLogs({
    required String userId,
    DateTime? date,
  }) async {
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
    if (nextMutationFailure != null) {
      throw nextMutationFailure!;
    }
    addCalls++;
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
    if (nextMutationFailure != null) {
      throw nextMutationFailure!;
    }
    updateCalls++;
    final updated = WaterLogModel(
      id: logId,
      userId: userId,
      amountMl: amountMl,
      note: note,
      loggedAt: loggedAt ?? DateTime.now(),
    );
    return updated;
  }

  @override
  Future<int> updateDailyWaterTarget({
    required String userId,
    required int targetMl,
  }) async {
    if (nextMutationFailure != null) {
      throw nextMutationFailure!;
    }
    targetCalls++;
    storedTargetMl = targetMl;
    return targetMl;
  }
}

class _NegWorkoutRepository extends WorkoutRepository {
  List<WorkoutLogModel> storedLogs = <WorkoutLogModel>[];
  WorkoutFailure? nextFailure;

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
    return AppConstants.defaultDailyStepTarget;
  }
}

void main() {
  group('Translasi error offline di seluruh Repository', () {
    test('menerjemahkan error jaringan/offline lintas platform ke Bahasa Indonesia', () {
      const offlineSamples = <String>[
        'SocketException: Failed host lookup: proj.supabase.co',
        'ClientException: Failed to fetch',
        'XMLHttpRequest error.',
        'HandshakeException: Connection terminated during handshake',
        'Connection refused',
      ];

      for (final raw in offlineSamples) {
        expect(
          AuthRepository.mapAuthErrorMessage(raw),
          contains('Periksa koneksi internet'),
        );
        expect(
          DashboardRepository.mapUnknownErrorMessage(raw),
          contains('Periksa koneksi internet'),
        );
        expect(
          WaterRepository.mapUnknownErrorMessage(raw),
          contains('Periksa koneksi internet'),
        );
        expect(
          WorkoutRepository.mapUnknownErrorMessage(raw),
          contains('Periksa koneksi internet'),
        );
      }
    });
  });

  group('Kasus negatif Modul Hidrasi (kosong, 0, negatif, offline)', () {
    late _NegAuthRepository authRepo;
    late _NegWaterRepository waterRepo;
    late _NegDashboardRepository dashboardRepo;
    late AuthProvider authProvider;
    late WaterProvider waterProvider;
    late DashboardProvider dashboardProvider;

    setUp(() async {
      authRepo = _NegAuthRepository();
      waterRepo = _NegWaterRepository();
      dashboardRepo = _NegDashboardRepository();
      authProvider = AuthProvider(authRepository: authRepo);
      waterProvider = WaterProvider(waterRepository: waterRepo);
      dashboardProvider = DashboardProvider(dashboardRepository: dashboardRepo);
      await authProvider.checkSession();
    });

    Future<void> pumpWaterScreen(WidgetTester tester, Widget child) async {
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
            ChangeNotifierProvider<DashboardProvider>.value(
              value: dashboardProvider,
            ),
            ChangeNotifierProvider<WaterProvider>.value(value: waterProvider),
          ],
          child: MaterialApp(theme: AppTheme.lightTheme, home: child),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'WaterTargetScreen menolak input kosong, 0, dan negatif pada form manual & dialog target',
      (WidgetTester tester) async {
        await pumpWaterScreen(tester, const WaterTargetScreen());

        final submitButton = find.byKey(const Key('water_manual_submit_button'));
        await tester.scrollUntilVisible(
          submitButton,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(submitButton);
        await tester.pumpAndSettle();
        expect(find.text('Jumlah air wajib diisi.'), findsOneWidget);
        expect(waterRepo.addCalls, 0);

        final amountInput = find.byKey(const Key('water_manual_amount_input'));
        await tester.enterText(amountInput, '0');
        await tester.tap(submitButton);
        await tester.pumpAndSettle();
        expect(find.text('Jumlah air harus lebih dari 0 ml.'), findsOneWidget);
        expect(waterRepo.addCalls, 0);

        await tester.enterText(amountInput, '-250');
        await tester.tap(submitButton);
        await tester.pumpAndSettle();
        expect(find.text('Jumlah air harus lebih dari 0 ml.'), findsOneWidget);
        expect(waterRepo.addCalls, 0);

        await tester.drag(find.byType(ListView), const Offset(0, 400));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('water_edit_target_button')));
        await tester.pumpAndSettle();

        final targetInput = find.byKey(const Key('water_target_dialog_input'));
        final saveTargetButton = find.byKey(
          const Key('water_target_dialog_save_button'),
        );

        await tester.enterText(targetInput, '');
        await tester.tap(saveTargetButton);
        await tester.pumpAndSettle();
        expect(find.text('Target harian wajib diisi.'), findsOneWidget);

        await tester.enterText(targetInput, '0');
        await tester.tap(saveTargetButton);
        await tester.pumpAndSettle();
        expect(
          find.text('Target harian harus lebih dari 0 ml.'),
          findsOneWidget,
        );

        await tester.enterText(targetInput, '-1500');
        await tester.tap(saveTargetButton);
        await tester.pumpAndSettle();
        expect(
          find.text('Target harian harus lebih dari 0 ml.'),
          findsOneWidget,
        );
        expect(waterRepo.targetCalls, 0);
      },
    );

    testWidgets(
      'WaterTargetScreen menangani error offline saat muat data dan saat tambah air',
      (WidgetTester tester) async {
        waterRepo.nextFailure = const WaterFailure(
          'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
        );
        await pumpWaterScreen(tester, const WaterTargetScreen());

        expect(find.byKey(const Key('water_error_state')), findsOneWidget);
        expect(
          find.text(
            'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
          ),
          findsOneWidget,
        );

        waterRepo.nextFailure = null;
        await tester.tap(find.byKey(const Key('water_retry_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('water_error_state')), findsNothing);

        waterRepo.nextMutationFailure = const WaterFailure(
          'Tidak ada koneksi internet. Gagal menyimpan catatan minum.',
        );
        await tester.tap(find.byKey(const Key('water_quick_add_250_button')));
        await tester.pumpAndSettle();
        expect(
          find.text('Tidak ada koneksi internet. Gagal menyimpan catatan minum.'),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'WaterHistoryScreen menolak edit jumlah kosong, 0, dan negatif serta menampilkan error offline',
      (WidgetTester tester) async {
        waterRepo.storedLogs = <WaterLogModel>[
          WaterLogModel(
            id: 'log-1',
            userId: 'user-001',
            amountMl: 300,
            note: 'Pagi',
            loggedAt: DateTime.now(),
          ),
        ];

        await pumpWaterScreen(tester, const WaterHistoryScreen());
        await tester.tap(find.byTooltip('Edit catatan'));
        await tester.pumpAndSettle();

        final editAmountInput = find.byKey(
          const Key('water_edit_amount_input'),
        );
        final saveEditButton = find.byKey(const Key('water_edit_save_button'));

        await tester.enterText(editAmountInput, '');
        await tester.tap(saveEditButton);
        await tester.pumpAndSettle();
        expect(find.text('Jumlah air wajib diisi.'), findsOneWidget);

        await tester.enterText(editAmountInput, '0');
        await tester.tap(saveEditButton);
        await tester.pumpAndSettle();
        expect(find.text('Jumlah air harus lebih dari 0 ml.'), findsOneWidget);

        await tester.enterText(editAmountInput, '-100');
        await tester.tap(saveEditButton);
        await tester.pumpAndSettle();
        expect(find.text('Jumlah air harus lebih dari 0 ml.'), findsOneWidget);
        expect(waterRepo.updateCalls, 0);
      },
    );
  });

  group('Kasus negatif Modul Olahraga & Logout Reset', () {
    testWidgets(
      'StartWorkoutScreen menolak langkah negatif & kosong pada dialog fallback manual',
      (WidgetTester tester) async {
        final authRepo = _NegAuthRepository();
        final workoutRepo = _NegWorkoutRepository();
        final authProvider = AuthProvider(authRepository: authRepo);
        final workoutProvider = WorkoutProvider(workoutRepository: workoutRepo);
        await authProvider.checkSession();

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

        await tester.tap(find.byKey(const Key('workout_start_button')));
        await tester.pump();

        await tester.scrollUntilVisible(
          find.byKey(const Key('workout_manual_steps_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('workout_manual_steps_button')));
        await tester.pumpAndSettle();

        final stepsInput = find.byKey(const Key('workout_manual_steps_input'));
        final saveStepsButton = find.byKey(
          const Key('workout_manual_steps_save_button'),
        );

        await tester.enterText(stepsInput, '');
        await tester.tap(saveStepsButton);
        await tester.pumpAndSettle();
        expect(find.text('Jumlah langkah wajib diisi.'), findsOneWidget);

        await tester.enterText(stepsInput, '-50');
        await tester.tap(saveStepsButton);
        await tester.pumpAndSettle();
        expect(
          find.text('Jumlah langkah tidak boleh negatif.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Logout mereset state DashboardProvider, WaterProvider, dan WorkoutProvider secara menyeluruh',
      (WidgetTester tester) async {
        final authRepo = _NegAuthRepository();
        final dashboardRepo = _NegDashboardRepository();
        final waterRepo = _NegWaterRepository()
          ..storedLogs = <WaterLogModel>[
            WaterLogModel(
              id: 'w-1',
              userId: 'user-001',
              amountMl: 500,
              loggedAt: DateTime.now(),
            ),
          ];
        final workoutRepo = _NegWorkoutRepository()
          ..storedLogs = <WorkoutLogModel>[
            WorkoutLogModel(
              id: 'wk-1',
              userId: 'user-001',
              activityType: WorkoutActivityTypes.walking,
              durationSeconds: 600,
              stepsCount: 1000,
              loggedAt: DateTime.now(),
            ),
          ];

        final authProvider = AuthProvider(authRepository: authRepo);
        final dashboardProvider = DashboardProvider(
          dashboardRepository: dashboardRepo,
        );
        final waterProvider = WaterProvider(waterRepository: waterRepo);
        final workoutProvider = WorkoutProvider(workoutRepository: workoutRepo);
        await authProvider.checkSession();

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
        await tester.pumpAndSettle();

        expect(waterProvider.totalWaterMl, 500);
        expect(workoutProvider.totalStepsCount, 1000);

        await tester.tap(find.byKey(const Key('nav_tab_profile')));
        await tester.pumpAndSettle();

        final logoutButton = find.byKey(const Key('profile_logout_button'));
        await tester.scrollUntilVisible(
          logoutButton,
          200,
          scrollable: find.descendant(
            of: find.byKey(const Key('profile_refresh_indicator')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(logoutButton);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('logout_confirm_button')));
        await tester.pumpAndSettle();

        expect(authProvider.isAuthenticated, isFalse);
        expect(dashboardProvider.hasLoaded, isFalse);
        expect(waterProvider.hasLoaded, isFalse);
        expect(waterProvider.totalWaterMl, 0);
        expect(workoutProvider.hasLoaded, isFalse);
        expect(workoutProvider.totalStepsCount, 0);
      },
    );
  });
}
