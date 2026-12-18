import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/profile_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/repositories/auth_repository.dart';

class _FakeAuthRepository extends AuthRepository {
  UserProfileModel? storedProfile;
  String? storedEmail;
  AuthFailure? nextFailure;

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
    if (nextFailure != null) {
      throw nextFailure!;
    }
    storedEmail = email.trim();
    storedProfile ??= const UserProfileModel(
      id: 'user-001',
      fullName: 'Pengguna Uji',
    );
    return storedProfile!;
  }

  @override
  Future<void> logout() async {
    if (nextFailure != null) {
      throw nextFailure!;
    }
    storedProfile = null;
    storedEmail = null;
  }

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
}

void main() {
  group('UserProfileModel', () {
    test('fromJson dan toJson menjaga konsistensi kolom tabel profiles', () {
      final json = <String, dynamic>{
        'id': 'uuid-123',
        'full_name': 'Bagus Brihaspati',
        'daily_water_target_ml': 2500,
        'daily_step_target': 6000,
        'created_at': '2026-12-18T10:00:00Z',
      };

      final model = UserProfileModel.fromJson(json);

      expect(model.id, 'uuid-123');
      expect(model.fullName, 'Bagus Brihaspati');
      expect(model.dailyWaterTargetMl, 2500);
      expect(model.dailyStepTarget, 6000);
      expect(model.createdAt, DateTime.parse('2026-12-18T10:00:00Z'));

      expect(model.toJson(), <String, dynamic>{
        'id': 'uuid-123',
        'full_name': 'Bagus Brihaspati',
        'daily_water_target_ml': 2500,
        'daily_step_target': 6000,
      });
    });

    test('fromJson memakai nilai default bila target tidak dikirim', () {
      final model = UserProfileModel.fromJson(const <String, dynamic>{
        'id': 'uuid-456',
        'full_name': 'Pengguna Baru',
      });

      expect(model.dailyWaterTargetMl, AppConstants.defaultDailyWaterTargetMl);
      expect(model.dailyStepTarget, AppConstants.defaultDailyStepTarget);
    });
  });

  group('AuthRepository.mapAuthErrorMessage', () {
    test('menerjemahkan pesan error Supabase ke Bahasa Indonesia', () {
      expect(
        AuthRepository.mapAuthErrorMessage('Invalid login credentials'),
        contains('Email atau kata sandi salah'),
      );
      expect(
        AuthRepository.mapAuthErrorMessage('User already registered'),
        contains('sudah terdaftar'),
      );
      expect(
        AuthRepository.mapAuthErrorMessage(
          'Password should be at least 6 characters',
        ),
        contains('minimal 6 karakter'),
      );
      expect(
        AuthRepository.mapAuthErrorMessage('Email not confirmed'),
        contains('belum diverifikasi'),
      );
    });
  });

  group('AuthProvider', () {
    late _FakeAuthRepository fakeRepository;
    late AuthProvider authProvider;

    setUp(() {
      fakeRepository = _FakeAuthRepository();
      authProvider = AuthProvider(authRepository: fakeRepository);
    });

    test('register berhasil menyimpan profil dan menandai terautentikasi', () async {
      final success = await authProvider.register(
        fullName: 'Bagus Brihaspati',
        email: 'bagus@example.com',
        password: 'password123',
      );

      expect(success, isTrue);
      expect(authProvider.isAuthenticated, isTrue);
      expect(authProvider.isLoading, isFalse);
      expect(authProvider.errorMessage, isNull);
      expect(authProvider.userProfile?.fullName, 'Bagus Brihaspati');
      expect(authProvider.userEmail, 'bagus@example.com');
    });

    test('login gagal menyimpan pesan error ramah pengguna', () async {
      fakeRepository.nextFailure = const AuthFailure(
        'Email atau kata sandi salah. Silakan periksa kembali.',
      );

      final success = await authProvider.login(
        email: 'salah@example.com',
        password: 'wrong',
      );

      expect(success, isFalse);
      expect(authProvider.isAuthenticated, isFalse);
      expect(authProvider.isLoading, isFalse);
      expect(
        authProvider.errorMessage,
        'Email atau kata sandi salah. Silakan periksa kembali.',
      );
    });

    test('checkSession dan logout memperbarui status autentikasi', () async {
      fakeRepository.storedProfile = const UserProfileModel(
        id: 'user-001',
        fullName: 'Pengguna Aktif',
      );
      fakeRepository.storedEmail = 'aktif@example.com';

      await authProvider.checkSession();
      expect(authProvider.isAuthenticated, isTrue);
      expect(authProvider.userProfile?.fullName, 'Pengguna Aktif');

      final loggedOut = await authProvider.logout();
      expect(loggedOut, isTrue);
      expect(authProvider.isAuthenticated, isFalse);
      expect(authProvider.userProfile, isNull);
    });
  });
}
