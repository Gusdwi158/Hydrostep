import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/core/utils/form_validators.dart';
import 'package:hydrostep/main.dart';
import 'package:hydrostep/models/dashboard_summary_model.dart';
import 'package:hydrostep/models/profile_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/dashboard_provider.dart';
import 'package:hydrostep/repositories/auth_repository.dart';
import 'package:hydrostep/repositories/dashboard_repository.dart';

class _TestAuthRepository extends AuthRepository {
  UserProfileModel? storedProfile;
  String? storedEmail;
  AuthFailure? nextFailure;
  Completer<void>? pendingRequest;
  int loginCallCount = 0;
  int registerCallCount = 0;

  @override
  bool get isAvailable => true;

  @override
  String? get currentUserEmail => storedEmail;

  @override
  Future<UserProfileModel> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    registerCallCount++;
    if (pendingRequest != null) {
      await pendingRequest!.future;
    }
    if (nextFailure != null) {
      throw nextFailure!;
    }
    storedEmail = email.trim();
    storedProfile = UserProfileModel(
      id: 'user-001',
      fullName: fullName.trim(),
      dailyWaterTargetMl: AppConstants.defaultDailyWaterTargetMl,
      dailyStepTarget: AppConstants.defaultDailyStepTarget,
    );
    return storedProfile!;
  }

  @override
  Future<UserProfileModel> login({
    required String email,
    required String password,
  }) async {
    loginCallCount++;
    if (pendingRequest != null) {
      await pendingRequest!.future;
    }
    if (nextFailure != null) {
      throw nextFailure!;
    }
    storedEmail = email.trim();
    storedProfile ??= const UserProfileModel(
      id: 'user-001',
      fullName: 'Bagus Brihaspati',
    );
    return storedProfile!;
  }

  @override
  Future<void> logout() async {
    storedProfile = null;
    storedEmail = null;
  }

  @override
  Future<UserProfileModel?> checkActiveSession() async {
    return storedProfile;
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
      dailyWaterTargetMl: fallbackWaterTargetMl,
      dailyStepTarget: fallbackStepTarget,
    );
  }
}

void main() {
  group('FormValidators', () {
    test('validasi nama lengkap menolak nilai kosong dan terlalu pendek', () {
      expect(FormValidators.validateFullName(''), isNotNull);
      expect(FormValidators.validateFullName('   '), isNotNull);
      expect(FormValidators.validateFullName('A'), isNotNull);
      expect(FormValidators.validateFullName('Bagus Brihaspati'), isNull);
    });

    test('validasi email menolak kosong dan format tidak valid', () {
      expect(FormValidators.validateEmail(''), isNotNull);
      expect(FormValidators.validateEmail('bukan-email'), isNotNull);
      expect(FormValidators.validateEmail('nama@domain'), isNotNull);
      expect(FormValidators.validateEmail('bagus@example.com'), isNull);
    });

    test('validasi kata sandi mewajibkan minimal 6 karakter', () {
      expect(FormValidators.validatePassword(''), isNotNull);
      expect(FormValidators.validatePassword('12345'), isNotNull);
      expect(FormValidators.validatePassword('123456'), isNull);
    });

    test('validasi konfirmasi kata sandi memeriksa kecocokan', () {
      expect(FormValidators.validateConfirmPassword('', '123456'), isNotNull);
      expect(
        FormValidators.validateConfirmPassword('abcdef', '123456'),
        isNotNull,
      );
      expect(
        FormValidators.validateConfirmPassword('123456', '123456'),
        isNull,
      );
    });
  });

  group('LoginRegisterScreen & AuthGate', () {
    late _TestAuthRepository repository;
    late AuthProvider authProvider;
    late DashboardProvider dashboardProvider;

    setUp(() {
      repository = _TestAuthRepository();
      authProvider = AuthProvider(authRepository: repository);
      dashboardProvider = DashboardProvider(
        dashboardRepository: _StubDashboardRepository(),
      );
    });

    Future<void> pumpApp(WidgetTester tester) async {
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
    }

    Future<void> tapVisible(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
    }

    testWidgets('memvalidasi form kosong, email salah, dan password < 6 karakter', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);

      await tapVisible(tester, find.byKey(const Key('auth_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Email wajib diisi.'), findsOneWidget);
      expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);
      expect(repository.loginCallCount, 0);

      await tester.enterText(
        find.byKey(const Key('auth_email_field')),
        'email-tidak-valid',
      );
      await tester.enterText(
        find.byKey(const Key('auth_password_field')),
        '123',
      );
      await tapVisible(tester, find.byKey(const Key('auth_submit_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Format email tidak valid. Contoh: nama@email.com'),
        findsOneWidget,
      );
      expect(find.text('Kata sandi minimal 6 karakter.'), findsOneWidget);
      expect(repository.loginCallCount, 0);
    });

    testWidgets('navigasi lancar antara mode Login dan Register', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);

      expect(find.text('Masuk ke Akun Anda'), findsOneWidget);
      expect(find.byKey(const Key('auth_full_name_field')), findsNothing);

      await tapVisible(tester, find.byKey(const Key('auth_toggle_mode_button')));
      await tester.pumpAndSettle();

      expect(find.text('Buat Akun Baru'), findsOneWidget);
      expect(find.byKey(const Key('auth_full_name_field')), findsOneWidget);
      expect(
        find.byKey(const Key('auth_confirm_password_field')),
        findsOneWidget,
      );

      await tapVisible(tester, find.byKey(const Key('auth_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Nama lengkap wajib diisi.'), findsOneWidget);
      expect(find.text('Konfirmasi kata sandi wajib diisi.'), findsOneWidget);

      await tapVisible(tester, find.byKey(const Key('auth_toggle_mode_button')));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun Anda'), findsOneWidget);
      expect(find.byKey(const Key('auth_full_name_field')), findsNothing);
    });

    testWidgets('menampilkan loading indicator saat proses login dan pindah ke Dashboard saat sukses', (
      WidgetTester tester,
    ) async {
      repository.pendingRequest = Completer<void>();
      await pumpApp(tester);

      await tester.enterText(
        find.byKey(const Key('auth_email_field')),
        'bagus@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('auth_password_field')),
        'rahasia123',
      );

      await tapVisible(tester, find.byKey(const Key('auth_submit_button')));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Sedang masuk...'), findsOneWidget);

      repository.pendingRequest!.complete();
      await tester.pumpAndSettle();

      expect(find.text('Dashboard ${AppConstants.appName}'), findsOneWidget);
      expect(find.text('Halo, Bagus Brihaspati!'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_tab_profile')));
      await tester.pumpAndSettle();

      await tapVisible(
        tester,
        find.byKey(const Key('profile_logout_button')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('logout_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun Anda'), findsOneWidget);
    });

    testWidgets('menampilkan pesan error Bahasa Indonesia saat autentikasi gagal', (
      WidgetTester tester,
    ) async {
      repository.nextFailure = const AuthFailure(
        'Email atau kata sandi salah. Silakan periksa kembali.',
      );
      await pumpApp(tester);

      await tester.enterText(
        find.byKey(const Key('auth_email_field')),
        'bagus@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('auth_password_field')),
        'passwordsalah',
      );

      await tapVisible(tester, find.byKey(const Key('auth_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auth_error_banner')), findsOneWidget);
      expect(
        find.text('Email atau kata sandi salah. Silakan periksa kembali.'),
        findsOneWidget,
      );
    });

    testWidgets('registrasi berhasil menampilkan loading dan masuk ke Dashboard', (
      WidgetTester tester,
    ) async {
      repository.pendingRequest = Completer<void>();
      await pumpApp(tester);

      await tapVisible(tester, find.byKey(const Key('auth_toggle_mode_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('auth_full_name_field')),
        'Andi Pratama',
      );
      await tester.enterText(
        find.byKey(const Key('auth_email_field')),
        'andi@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('auth_password_field')),
        'sandiku123',
      );
      await tester.enterText(
        find.byKey(const Key('auth_confirm_password_field')),
        'sandiku123',
      );

      await tapVisible(tester, find.byKey(const Key('auth_submit_button')));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Mendaftarkan akun...'), findsOneWidget);

      repository.pendingRequest!.complete();
      await tester.pumpAndSettle();

      expect(repository.registerCallCount, 1);
      expect(find.text('Dashboard ${AppConstants.appName}'), findsOneWidget);
      expect(find.text('Halo, Andi Pratama!'), findsOneWidget);
    });
  });
}
