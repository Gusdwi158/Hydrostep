import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/main.dart';
import 'package:hydrostep/models/dashboard_summary_model.dart';
import 'package:hydrostep/models/profile_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/dashboard_provider.dart';
import 'package:hydrostep/repositories/auth_repository.dart';
import 'package:hydrostep/repositories/dashboard_repository.dart';

class _ProfileTestAuthRepository extends AuthRepository {
  UserProfileModel? storedProfile = const UserProfileModel(
    id: 'user-001',
    fullName: 'I Ketut Bagus Brihaspati',
    dailyWaterTargetMl: 2500,
    dailyStepTarget: 6000,
  );
  String? storedEmail = 'bagus@example.com';
  AuthFailure? nextRefreshFailure;
  int getProfileCallCount = 0;

  @override
  bool get isAvailable => true;

  @override
  String? get currentUserEmail => storedEmail;

  @override
  Future<UserProfileModel?> checkActiveSession() async => storedProfile;

  @override
  Future<UserProfileModel?> getProfile(String userId) async {
    getProfileCallCount++;
    if (nextRefreshFailure != null) {
      throw nextRefreshFailure!;
    }
    return storedProfile;
  }

  @override
  Future<void> logout() async {
    storedProfile = null;
    storedEmail = null;
  }
}

class _StubDashboardRepository extends DashboardRepository {
  @override
  bool get isAvailable => true;

  @override
  Future<DashboardSummaryModel> getTodaySummary({
    required String userId,
    int fallbackWaterTargetMl = AppConstants.defaultDailyWaterTargetMl,
    int fallbackStepTarget = AppConstants.defaultDailyStepTarget,
    DateTime? referenceDate,
  }) async {
    return DashboardSummaryModel(
      todayWaterMl: 500,
      dailyWaterTargetMl: fallbackWaterTargetMl,
      waterLogsCount: 2,
      dailyStepTarget: fallbackStepTarget,
    );
  }
}

void main() {
  group('ProfileAboutScreen', () {
    late _ProfileTestAuthRepository authRepository;
    late AuthProvider authProvider;
    late DashboardProvider dashboardProvider;

    setUp(() async {
      authRepository = _ProfileTestAuthRepository();
      authProvider = AuthProvider(authRepository: authRepository);
      dashboardProvider = DashboardProvider(
        dashboardRepository: _StubDashboardRepository(),
      );
      await authProvider.checkSession();
    });

    Future<void> pumpAndOpenProfileTab(WidgetTester tester) async {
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
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_tab_profile')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'menampilkan info pengguna aktif, versi HydroStep, dan 3 anggota kelompok lengkap dengan NIM',
      (WidgetTester tester) async {
        await pumpAndOpenProfileTab(tester);

        expect(find.text('Profil & About'), findsOneWidget);
        expect(find.byKey(const Key('profile_account_card')), findsOneWidget);
        expect(find.text('bagus@example.com'), findsOneWidget);
        expect(find.text('2.500 ml'), findsOneWidget);
        expect(find.text('6.000 langkah'), findsOneWidget);

        expect(find.byKey(const Key('profile_about_card')), findsOneWidget);
        expect(find.text('Tentang ${AppConstants.appName}'), findsOneWidget);
        expect(find.text('Versi ${AppConstants.appVersion}'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const Key('profile_team_card')),
          200,
          scrollable: find.descendant(
            of: find.byKey(const Key('profile_refresh_indicator')),
            matching: find.byType(Scrollable),
          ),
        );

        expect(find.byKey(const Key('profile_team_card')), findsOneWidget);
        expect(find.text('I Ketut Bagus Brihaspati'), findsAtLeastNWidgets(1));
        expect(find.text('NIM: 2415051090'), findsOneWidget);
        expect(find.text('I Kadek Agus Dwi Adnyana'), findsOneWidget);
        expect(find.text('NIM: 2415051076'), findsOneWidget);
        expect(find.text('I Kadek Dimas Pradana'), findsOneWidget);
        expect(find.text('NIM: 2415051046'), findsOneWidget);
      },
    );

    testWidgets(
      'mendukung refresh profil, error state dengan tombol Coba Lagi, dan sinkronisasi target',
      (WidgetTester tester) async {
        await pumpAndOpenProfileTab(tester);

        authRepository.nextRefreshFailure = const AuthFailure(
          'Tidak ada koneksi internet. Gagal mengambil data profil.',
        );

        await tester.tap(find.byTooltip('Perbarui profil'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('profile_error_state')), findsOneWidget);
        expect(
          find.text('Tidak ada koneksi internet. Gagal mengambil data profil.'),
          findsOneWidget,
        );

        authRepository.nextRefreshFailure = null;
        authRepository.storedProfile = const UserProfileModel(
          id: 'user-001',
          fullName: 'I Ketut Bagus Brihaspati',
          dailyWaterTargetMl: 3000,
          dailyStepTarget: 7500,
        );

        await tester.tap(find.byKey(const Key('profile_retry_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('profile_error_state')), findsNothing);
        expect(find.text('3.000 ml'), findsOneWidget);
        expect(find.text('7.500 langkah'), findsOneWidget);
        expect(dashboardProvider.summary.dailyWaterTargetMl, 3000);
        expect(dashboardProvider.summary.dailyStepTarget, 7500);
      },
    );

    testWidgets(
      'tombol Keluar Akun menampilkan konfirmasi, mereset dashboard, dan kembali ke halaman Login',
      (WidgetTester tester) async {
        await pumpAndOpenProfileTab(tester);

        final logoutButton = find.byKey(const Key('profile_logout_button'));
        await tester.scrollUntilVisible(
          logoutButton,
          200,
          scrollable: find.descendant(
            of: find.byKey(const Key('profile_refresh_indicator')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(logoutButton);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('logout_confirm_dialog')), findsOneWidget);

        await tester.tap(find.byKey(const Key('logout_cancel_button')));
        await tester.pumpAndSettle();

        expect(authProvider.isAuthenticated, isTrue);

        await tester.tap(logoutButton);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('logout_confirm_button')));
        await tester.pumpAndSettle();

        expect(authProvider.isAuthenticated, isFalse);
        expect(dashboardProvider.hasLoaded, isFalse);
        expect(find.text('Masuk ke Akun Anda'), findsOneWidget);
      },
    );
  });
}
