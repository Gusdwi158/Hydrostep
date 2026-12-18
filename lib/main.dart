import 'package:flutter/material.dart';
import 'package:hydrostep/core/config/supabase_config.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initialize();
  runApp(const HydroStepApp());
}

class HydroStepApp extends StatelessWidget {
  const HydroStepApp({
    super.key,
    this.isSupabaseReady,
    this.supabaseErrorMessage,
    this.authProvider,
  });

  final bool? isSupabaseReady;
  final String? supabaseErrorMessage;
  final AuthProvider? authProvider;

  @override
  Widget build(BuildContext context) {
    final ready = isSupabaseReady ?? SupabaseConfig.isInitialized;
    final errorMessage = supabaseErrorMessage ?? SupabaseConfig.errorMessage;

    return MultiProvider(
      providers: [
        if (authProvider != null)
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider!)
        else
          ChangeNotifierProvider<AuthProvider>(
            create: (_) {
              final provider = AuthProvider();
              if (ready) {
                provider.checkSession();
              }
              return provider;
            },
          ),
      ],
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: _FoundationHomeScreen(
          isSupabaseReady: ready,
          errorMessage: errorMessage,
        ),
      ),
    );
  }
}

class _FoundationHomeScreen extends StatelessWidget {
  const _FoundationHomeScreen({
    required this.isSupabaseReady,
    required this.errorMessage,
  });

  final bool isSupabaseReady;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.water_drop_rounded,
                  size: 64,
                  color: colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  AppConstants.appName,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppConstants.appTagline,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isSupabaseReady
                                  ? Icons.check_circle_rounded
                                  : Icons.info_outline_rounded,
                              color: isSupabaseReady
                                  ? colorScheme.secondary
                                  : colorScheme.error,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                isSupabaseReady
                                    ? 'Fondasi Proyek & Supabase Siap'
                                    : 'Konfigurasi Supabase Belum Lengkap',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isSupabaseReady
                              ? 'Konfigurasi .env dan koneksi awal Supabase berhasil dimuat. Proyek siap dilanjutkan ke task berikutnya.'
                              : (errorMessage ??
                                  'Lengkapi nilai SUPABASE_URL dan SUPABASE_ANON_KEY pada file .env.'),
                          style: textTheme.bodyMedium,
                        ),
                        if (isSupabaseReady) ...[
                          const SizedBox(height: 12),
                          Text(
                            authProvider.isCheckingSession
                                ? 'Status Sesi: Memeriksa sesi pengguna...'
                                : authProvider.isAuthenticated
                                    ? 'Status Sesi: Masuk sebagai ${authProvider.userProfile?.fullName}'
                                    : 'Status Sesi: Belum masuk (siap untuk T03 Login & Register Screen)',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
