import 'package:flutter/material.dart';
import 'package:hydrostep/core/config/supabase_config.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/screens/auth/login_register_screen.dart';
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
        home: AuthGate(
          isSupabaseReady: ready,
          supabaseErrorMessage: errorMessage,
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.isSupabaseReady,
    required this.supabaseErrorMessage,
  });

  final bool isSupabaseReady;
  final String? supabaseErrorMessage;

  @override
  Widget build(BuildContext context) {
    if (!isSupabaseReady) {
      return _SupabaseConfigRequiredScreen(errorMessage: supabaseErrorMessage);
    }

    final authProvider = context.watch<AuthProvider>();

    if (authProvider.isCheckingSession) {
      return const _SessionLoadingScreen();
    }

    if (authProvider.isAuthenticated) {
      return const _DashboardPlaceholderScreen();
    }

    return const LoginRegisterScreen();
  }
}

class _SessionLoadingScreen extends StatelessWidget {
  const _SessionLoadingScreen();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.water_drop_rounded,
                size: 56,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                AppConstants.appName,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 24),
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                'Memeriksa sesi akun...',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupabaseConfigRequiredScreen extends StatelessWidget {
  const _SupabaseConfigRequiredScreen({required this.errorMessage});

  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text(AppConstants.appName)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: colorScheme.error,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Konfigurasi Supabase Belum Lengkap',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      errorMessage ??
                          'Lengkapi nilai SUPABASE_URL dan SUPABASE_ANON_KEY pada file .env.',
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardPlaceholderScreen extends StatelessWidget {
  const _DashboardPlaceholderScreen();

  Future<void> _handleLogout(BuildContext context) async {
    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.logout();

    if (!context.mounted) {
      return;
    }

    if (!success && authProvider.errorMessage != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(authProvider.errorMessage!),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final authProvider = context.watch<AuthProvider>();
    final profile = authProvider.userProfile;
    final isLoading = authProvider.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard ${AppConstants.appName}'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            onPressed: isLoading ? null : () => _handleLogout(context),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: colorScheme.primaryContainer,
                              foregroundColor: colorScheme.onPrimaryContainer,
                              child: const Icon(Icons.person_rounded),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Halo, ${profile?.fullName ?? 'Pengguna'}!',
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (authProvider.userEmail != null)
                                    Text(
                                      authProvider.userEmail!,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 12),
                        Text(
                          'Target Harian Akun',
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Target Air: ${profile?.dailyWaterTargetMl ?? AppConstants.defaultDailyWaterTargetMl} ml / hari',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Target Langkah: ${profile?.dailyStepTarget ?? AppConstants.defaultDailyStepTarget} langkah / hari',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Autentikasi berhasil. Tampilan Dashboard Harian lengkap dan Navigasi Utama akan dibangun pada task T04.',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  key: const Key('dashboard_placeholder_logout_button'),
                  onPressed: isLoading ? null : () => _handleLogout(context),
                  icon: isLoading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: colorScheme.primary,
                          ),
                        )
                      : const Icon(Icons.logout_rounded),
                  label: Text(isLoading ? 'Sedang keluar...' : 'Keluar Akun'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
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
