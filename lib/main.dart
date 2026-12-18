import 'package:flutter/material.dart';
import 'package:hydrostep/core/config/supabase_config.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/dashboard_provider.dart';
import 'package:hydrostep/providers/water_provider.dart';
import 'package:hydrostep/providers/workout_provider.dart';
import 'package:hydrostep/screens/auth/login_register_screen.dart';
import 'package:hydrostep/screens/dashboard/main_navigation_screen.dart';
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
    this.dashboardProvider,
    this.waterProvider,
    this.workoutProvider,
  });

  final bool? isSupabaseReady;
  final String? supabaseErrorMessage;
  final AuthProvider? authProvider;
  final DashboardProvider? dashboardProvider;
  final WaterProvider? waterProvider;
  final WorkoutProvider? workoutProvider;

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
        if (dashboardProvider != null)
          ChangeNotifierProvider<DashboardProvider>.value(
            value: dashboardProvider!,
          )
        else
          ChangeNotifierProvider<DashboardProvider>(
            create: (_) => DashboardProvider(),
          ),
        if (waterProvider != null)
          ChangeNotifierProvider<WaterProvider>.value(
            value: waterProvider!,
          )
        else
          ChangeNotifierProvider<WaterProvider>(
            create: (_) => WaterProvider(),
          ),
        if (workoutProvider != null)
          ChangeNotifierProvider<WorkoutProvider>.value(
            value: workoutProvider!,
          )
        else
          ChangeNotifierProvider<WorkoutProvider>(
            create: (_) => WorkoutProvider(),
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
      return const MainNavigationScreen();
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
