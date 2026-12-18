import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  SupabaseConfig._();

  static const String _placeholderUrl = 'https://your-project-id.supabase.co';
  static const String _placeholderAnonKey = 'your-supabase-anon-key';

  static bool _isInitialized = false;
  static String? _errorMessage;

  static bool get isInitialized => _isInitialized;
  static String? get errorMessage => _errorMessage;

  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize() async {
    _isInitialized = false;
    _errorMessage = null;

    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      _errorMessage =
          'File .env tidak ditemukan. Salin .env.example menjadi .env lalu isi kredensial Supabase.';
      return;
    }

    final url = dotenv.env['SUPABASE_URL']?.trim() ?? '';
    final anonKey = dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '';

    if (url.isEmpty ||
        anonKey.isEmpty ||
        url == _placeholderUrl ||
        anonKey == _placeholderAnonKey) {
      _errorMessage =
          'SUPABASE_URL atau SUPABASE_ANON_KEY di file .env belum diisi dengan kredensial proyek Supabase.';
      return;
    }

    try {
      await Supabase.initialize(
        url: url,
        publishableKey: anonKey,
      );
      _isInitialized = true;
    } catch (_) {
      _errorMessage =
          'Gagal menginisialisasi koneksi Supabase. Periksa konfigurasi .env dan koneksi internet Anda.';
    }
  }
}
