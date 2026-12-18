import 'package:flutter/foundation.dart';
import 'package:hydrostep/models/profile_model.dart';
import 'package:hydrostep/repositories/auth_repository.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? authRepository})
    : _authRepository = authRepository ?? AuthRepository();

  final AuthRepository _authRepository;

  UserProfileModel? _userProfile;
  String? _userEmail;
  bool _isLoading = false;
  bool _isCheckingSession = false;
  bool _isRefreshingProfile = false;
  String? _errorMessage;

  UserProfileModel? get userProfile => _userProfile;
  String? get userEmail => _userEmail ?? _authRepository.currentUserEmail;
  String? get userId => _userProfile?.id ?? _authRepository.currentUser?.id;
  bool get isLoading => _isLoading;
  bool get isCheckingSession => _isCheckingSession;
  bool get isRefreshingProfile => _isRefreshingProfile;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _userProfile != null;

  Future<void> checkSession() async {
    _isCheckingSession = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final profile = await _authRepository.checkActiveSession();
      _userProfile = profile;
      _userEmail = profile != null ? _authRepository.currentUserEmail : null;
    } on AuthFailure catch (e) {
      _userProfile = null;
      _userEmail = null;
      _errorMessage = e.message;
    } catch (_) {
      _userProfile = null;
      _userEmail = null;
      _errorMessage = 'Gagal memeriksa sesi pengguna. Silakan coba lagi.';
    } finally {
      _isCheckingSession = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final profile = await _authRepository.register(
        fullName: fullName,
        email: email,
        password: password,
      );
      _userProfile = profile;
      _userEmail = _authRepository.currentUserEmail ?? email.trim();
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Pendaftaran gagal. Silakan coba beberapa saat lagi.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final profile = await _authRepository.login(
        email: email,
        password: password,
      );
      _userProfile = profile;
      _userEmail = _authRepository.currentUserEmail ?? email.trim();
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Gagal masuk ke akun. Silakan coba lagi.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> logout() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authRepository.logout();
      _userProfile = null;
      _userEmail = null;
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Gagal keluar dari akun. Silakan coba lagi.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> refreshProfile() async {
    final activeUserId = userId;
    if (activeUserId == null) {
      return false;
    }

    _isRefreshingProfile = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final profile = await _authRepository.getProfile(activeUserId);
      if (profile != null) {
        _userProfile = profile;
      }
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Gagal memperbarui data profil. Silakan coba lagi.';
      return false;
    } finally {
      _isRefreshingProfile = false;
      notifyListeners();
    }
  }

  void updateLocalProfile(UserProfileModel profile) {
    _userProfile = profile;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }
}
