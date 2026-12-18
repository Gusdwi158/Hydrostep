import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/main.dart';
import 'package:hydrostep/providers/auth_provider.dart';

void main() {
  testWidgets(
    'Menampilkan layar Login & Register saat Supabase siap dan belum masuk',
    (WidgetTester tester) async {
      final authProvider = AuthProvider();

      await tester.pumpWidget(
        HydroStepApp(
          isSupabaseReady: true,
          authProvider: authProvider,
        ),
      );

      expect(find.text(AppConstants.appName), findsOneWidget);
      expect(find.text(AppConstants.appTagline), findsOneWidget);
      expect(find.text('Masuk ke Akun Anda'), findsOneWidget);
    },
  );

  testWidgets('Menampilkan pesan konfigurasi saat .env belum lengkap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const HydroStepApp(
        isSupabaseReady: false,
        supabaseErrorMessage: 'Isi SUPABASE_URL di .env.',
      ),
    );

    expect(find.text('Konfigurasi Supabase Belum Lengkap'), findsOneWidget);
    expect(find.text('Isi SUPABASE_URL di .env.'), findsOneWidget);
  });
}
