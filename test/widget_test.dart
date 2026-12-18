import 'package:flutter_test/flutter_test.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/main.dart';

void main() {
  testWidgets('Menampilkan tampilan fondasi HydroStep saat Supabase siap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const HydroStepApp(isSupabaseReady: true),
    );

    expect(find.text(AppConstants.appName), findsWidgets);
    expect(find.text(AppConstants.appTagline), findsOneWidget);
    expect(find.text('Fondasi Proyek & Supabase Siap'), findsOneWidget);
  });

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
