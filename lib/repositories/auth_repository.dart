import 'dart:async';
import 'dart:io';

import 'package:hydrostep/core/config/supabase_config.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/models/profile_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthRepository {
  AuthRepository({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;

  SupabaseClient get _client {
    final injected = _injectedClient;
    if (injected != null) {
      return injected;
    }
    if (!SupabaseConfig.isInitialized) {
      throw const AuthFailure(
        'Konfigurasi Supabase belum siap. Periksa file .env terlebih dahulu.',
      );
    }
    return SupabaseConfig.client;
  }

  bool get isAvailable =>
      _injectedClient != null || SupabaseConfig.isInitialized;

  Session? get currentSession =>
      isAvailable ? _client.auth.currentSession : null;

  User? get currentUser => isAvailable ? _client.auth.currentUser : null;

  String? get currentUserEmail => currentUser?.email;

  Stream<AuthState> get onAuthStateChange => isAvailable
      ? _client.auth.onAuthStateChange
      : const Stream<AuthState>.empty();

  Future<UserProfileModel> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final trimmedName = fullName.trim();
    final trimmedEmail = email.trim();

    try {
      final response = await _client.auth.signUp(
        email: trimmedEmail,
        password: password,
        data: <String, dynamic>{'full_name': trimmedName},
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailure(
          'Pendaftaran akun gagal. Silakan coba beberapa saat lagi.',
        );
      }

      if (response.session == null) {
        throw const AuthFailure(
          'Pendaftaran berhasil. Silakan cek email Anda untuk verifikasi akun sebelum masuk.',
        );
      }

      return await _upsertProfile(
        UserProfileModel(
          id: user.id,
          fullName: trimmedName,
          dailyWaterTargetMl: AppConstants.defaultDailyWaterTargetMl,
          dailyStepTarget: AppConstants.defaultDailyStepTarget,
        ),
      );
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthException(e));
    } on PostgrestException catch (e) {
      throw AuthFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const AuthFailure(
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        'Koneksi ke server habis waktu. Silakan coba lagi.',
      );
    } catch (e) {
      throw AuthFailure(_mapUnknownException(e));
    }
  }

  Future<UserProfileModel> login({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();

    try {
      final response = await _client.auth.signInWithPassword(
        email: trimmedEmail,
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailure(
          'Gagal masuk ke akun. Silakan periksa email dan kata sandi Anda.',
        );
      }

      return await fetchOrCreateProfile(user);
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthException(e));
    } on PostgrestException catch (e) {
      throw AuthFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const AuthFailure(
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        'Koneksi ke server habis waktu. Silakan coba lagi.',
      );
    } catch (e) {
      throw AuthFailure(_mapUnknownException(e));
    }
  }

  Future<void> logout() async {
    try {
      await _client.auth.signOut();
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthException(e));
    } on SocketException {
      throw const AuthFailure(
        'Tidak ada koneksi internet saat keluar akun. Silakan coba lagi.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        'Koneksi ke server habis waktu. Silakan coba lagi.',
      );
    } catch (e) {
      throw AuthFailure(_mapUnknownException(e));
    }
  }

  Future<UserProfileModel?> checkActiveSession() async {
    if (!isAvailable) {
      return null;
    }

    final session = _client.auth.currentSession;
    final user = _client.auth.currentUser;
    if (session == null || user == null) {
      return null;
    }

    try {
      return await fetchOrCreateProfile(user);
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthException(e));
    } on PostgrestException catch (e) {
      throw AuthFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const AuthFailure(
        'Gagal memuat profil karena koneksi internet terputus.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        'Koneksi ke server habis waktu saat memuat sesi.',
      );
    } catch (e) {
      throw AuthFailure(_mapUnknownException(e));
    }
  }

  Future<UserProfileModel?> getProfile(String userId) async {
    try {
      final data = await _client
          .from(AppConstants.profilesTable)
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (data == null) {
        return null;
      }
      return UserProfileModel.fromJson(data);
    } on AuthFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw AuthFailure(_mapPostgrestException(e));
    } on SocketException {
      throw const AuthFailure(
        'Tidak ada koneksi internet. Gagal mengambil data profil.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        'Koneksi ke server habis waktu saat mengambil data profil.',
      );
    } catch (e) {
      throw AuthFailure(_mapUnknownException(e));
    }
  }

  Future<UserProfileModel> fetchOrCreateProfile(User user) async {
    final existing = await getProfile(user.id);
    if (existing != null) {
      return existing;
    }

    final metadataName = user.userMetadata?['full_name'];
    final fallbackName = metadataName is String && metadataName.trim().isNotEmpty
        ? metadataName.trim()
        : (user.email?.split('@').first ?? 'Pengguna HydroStep');

    return _upsertProfile(
      UserProfileModel(
        id: user.id,
        fullName: fallbackName,
        dailyWaterTargetMl: AppConstants.defaultDailyWaterTargetMl,
        dailyStepTarget: AppConstants.defaultDailyStepTarget,
      ),
    );
  }

  Future<UserProfileModel> _upsertProfile(UserProfileModel profile) async {
    final data = await _client
        .from(AppConstants.profilesTable)
        .upsert(profile.toJson())
        .select()
        .single();
    return UserProfileModel.fromJson(data);
  }

  static String mapAuthErrorMessage(String rawMessage, {String? statusCode}) {
    final message = rawMessage.toLowerCase();

    if (message.contains('invalid login credentials') ||
        message.contains('invalid_credentials')) {
      return 'Email atau kata sandi salah. Silakan periksa kembali.';
    }
    if (message.contains('user already registered') ||
        message.contains('already been registered') ||
        message.contains('email_exists')) {
      return 'Email ini sudah terdaftar. Silakan masuk menggunakan akun Anda.';
    }
    if (message.contains('email not confirmed')) {
      return 'Email belum diverifikasi. Silakan periksa kotak masuk email Anda.';
    }
    if (message.contains('password should be at least') ||
        message.contains('weak_password')) {
      return 'Kata sandi terlalu pendek. Gunakan minimal 6 karakter.';
    }
    if (message.contains('unable to validate email') ||
        message.contains('invalid email') ||
        message.contains('email_address_invalid')) {
      return 'Format email tidak valid. Pastikan alamat email sudah benar.';
    }
    if (statusCode == '429' ||
        message.contains('rate limit') ||
        message.contains('too many requests')) {
      return 'Terlalu banyak percobaan. Tunggu beberapa saat lalu coba lagi.';
    }
    if (message.contains('network') ||
        message.contains('socketexception') ||
        message.contains('failed host lookup') ||
        message.contains('clientexception') ||
        message.contains('failed to fetch') ||
        message.contains('xmlhttprequest') ||
        message.contains('connection refused') ||
        message.contains('connection closed') ||
        message.contains('connection terminated') ||
        message.contains('handshakeexception') ||
        message.contains('no address associated with hostname') ||
        message.contains('software caused connection abort')) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    }

    return 'Terjadi kesalahan autentikasi. Silakan coba lagi.';
  }

  String _mapAuthException(AuthException exception) {
    return mapAuthErrorMessage(
      exception.message,
      statusCode: exception.statusCode,
    );
  }

  String _mapPostgrestException(PostgrestException exception) {
    final message = exception.message.toLowerCase();
    if (exception.code == '42501' || message.contains('row-level security')) {
      return 'Akses ke data profil ditolak. Pastikan Anda sudah masuk dengan akun yang valid.';
    }
    if (exception.code == '23505' || message.contains('duplicate key')) {
      return 'Data profil akun sudah terdaftar.';
    }
    return 'Gagal memproses data profil ke server. Silakan coba lagi.';
  }

  String _mapUnknownException(Object error) {
    final message = error.toString().toLowerCase();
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
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    }
    return 'Terjadi kesalahan yang tidak terduga. Silakan coba lagi.';
  }
}
