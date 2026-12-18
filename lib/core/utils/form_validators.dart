class FormValidators {
  FormValidators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static String? validateFullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Nama lengkap wajib diisi.';
    }
    if (trimmed.length < 2) {
      return 'Nama lengkap minimal 2 karakter.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Email wajib diisi.';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Format email tidak valid. Contoh: nama@email.com';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final raw = value ?? '';
    if (raw.trim().isEmpty) {
      return 'Kata sandi wajib diisi.';
    }
    if (raw.length < 6) {
      return 'Kata sandi minimal 6 karakter.';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    final raw = value ?? '';
    if (raw.trim().isEmpty) {
      return 'Konfirmasi kata sandi wajib diisi.';
    }
    if (raw != password) {
      return 'Konfirmasi kata sandi tidak cocok.';
    }
    return null;
  }
}
