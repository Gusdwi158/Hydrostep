import 'package:flutter/material.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/dashboard_provider.dart';
import 'package:hydrostep/screens/dashboard/dashboard_screen.dart';
import 'package:provider/provider.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDashboardIfNeeded();
    });
  }

  Future<void> _loadDashboardIfNeeded() async {
    if (!mounted) {
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final dashboardProvider = context.read<DashboardProvider>();
    final userId = authProvider.userId;
    if (userId == null) {
      return;
    }

    if (dashboardProvider.loadedUserId == userId &&
        dashboardProvider.hasLoaded) {
      return;
    }

    final profile = authProvider.userProfile;
    await dashboardProvider.loadTodaySummary(
      userId: userId,
      fallbackWaterTargetMl:
          profile?.dailyWaterTargetMl ?? AppConstants.defaultDailyWaterTargetMl,
      fallbackStepTarget:
          profile?.dailyStepTarget ?? AppConstants.defaultDailyStepTarget,
    );
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) {
      return;
    }
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardScreen(onNavigateToTab: _selectTab),
      const _UpcomingModuleScreen(
        title: 'Hidrasi & Target',
        moduleName: 'Modul Hidrasi (MinumYuk)',
        taskCode: 'T06–T09 (Anggota 2)',
        description:
            'Fitur tambah cepat minum air (+200/250/500ml), pengaturan target harian, dan riwayat hidrasi akan diintegrasikan pada tab ini.',
        icon: Icons.water_drop_rounded,
        accentColor: AppTheme.hydrationBlue,
      ),
      const _UpcomingModuleScreen(
        title: 'Mulai Olahraga',
        moduleName: 'Modul Olahraga (GerakYuk)',
        taskCode: 'T10–T13 (Anggota 3)',
        description:
            'Fitur timer olahraga, deteksi langkah menggunakan sensor perangkat, unggah foto bukti, dan riwayat olahraga akan diintegrasikan pada tab ini.',
        icon: Icons.directions_run_rounded,
        accentColor: AppTheme.activityGreen,
      ),
      const _ProfileTabPlaceholder(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        key: const Key('main_navigation_bar'),
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            key: Key('nav_tab_dashboard'),
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            key: Key('nav_tab_hydration'),
            icon: Icon(Icons.water_drop_outlined),
            selectedIcon: Icon(Icons.water_drop_rounded),
            label: 'Hidrasi',
          ),
          NavigationDestination(
            key: Key('nav_tab_workout'),
            icon: Icon(Icons.directions_run_outlined),
            selectedIcon: Icon(Icons.directions_run_rounded),
            label: 'Olahraga',
          ),
          NavigationDestination(
            key: Key('nav_tab_profile'),
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _UpcomingModuleScreen extends StatelessWidget {
  const _UpcomingModuleScreen({
    required this.title,
    required this.moduleName,
    required this.taskCode,
    required this.description,
    required this.icon,
    required this.accentColor,
  });

  final String title;
  final String moduleName;
  final String taskCode;
  final String description;
  final IconData icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 40, color: accentColor),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      moduleName,
                      textAlign: TextAlign.center,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Chip(
                      label: Text('Dijadwalkan pada $taskCode'),
                      backgroundColor: accentColor.withValues(alpha: 0.12),
                      side: BorderSide.none,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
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

class _ProfileTabPlaceholder extends StatelessWidget {
  const _ProfileTabPlaceholder();

  Future<void> _handleLogout(BuildContext context) async {
    final authProvider = context.read<AuthProvider>();
    final dashboardProvider = context.read<DashboardProvider>();
    final success = await authProvider.logout();

    if (!context.mounted) {
      return;
    }

    if (success) {
      dashboardProvider.reset();
      return;
    }

    if (authProvider.errorMessage != null) {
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
      appBar: AppBar(title: const Text('Profil')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: colorScheme.primaryContainer,
                          foregroundColor: colorScheme.onPrimaryContainer,
                          child: const Icon(Icons.person_rounded, size: 32),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          profile?.fullName ?? 'Pengguna',
                          textAlign: TextAlign.center,
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (authProvider.userEmail != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            authProvider.userEmail!,
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          'Halaman Profil & About lengkap beserta informasi tim pengembang akan diselesaikan pada task T05.',
                          textAlign: TextAlign.center,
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
                  key: const Key('profile_placeholder_logout_button'),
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
