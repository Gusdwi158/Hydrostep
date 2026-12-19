import 'package:flutter/material.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/core/utils/formatters.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/dashboard_provider.dart';
import 'package:hydrostep/providers/water_provider.dart';
import 'package:hydrostep/providers/workout_provider.dart';
import 'package:hydrostep/widgets/state_views.dart';
import 'package:provider/provider.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onNavigateToTab,
  });

  final ValueChanged<int> onNavigateToTab;

  Future<void> _handleRefresh(BuildContext context) async {
    final authProvider = context.read<AuthProvider>();
    final dashboardProvider = context.read<DashboardProvider>();
    final waterProvider = context.read<WaterProvider>();
    final workoutProvider = context.read<WorkoutProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    await authProvider.refreshProfile();
    final profile = authProvider.userProfile;
    final fallbackWaterTarget =
        profile?.dailyWaterTargetMl ?? AppConstants.defaultDailyWaterTargetMl;
    final fallbackStepTarget =
        profile?.dailyStepTarget ?? AppConstants.defaultDailyStepTarget;

    await Future.wait<void>(<Future<void>>[
      dashboardProvider.loadTodaySummary(
        userId: userId,
        fallbackWaterTargetMl: fallbackWaterTarget,
        fallbackStepTarget: fallbackStepTarget,
        isRefresh: true,
      ),
      waterProvider.loadWaterData(
        userId: userId,
        date: DateTime.now(),
        fallbackTargetMl: fallbackWaterTarget,
      ),
      workoutProvider.loadWorkoutData(
        userId: userId,
        date: DateTime.now(),
        fallbackStepTarget: fallbackStepTarget,
      ),
    ]);
  }

  Future<void> _handleRetry(BuildContext context) async {
    final authProvider = context.read<AuthProvider>();
    final dashboardProvider = context.read<DashboardProvider>();
    final waterProvider = context.read<WaterProvider>();
    final workoutProvider = context.read<WorkoutProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    final profile = authProvider.userProfile;
    final fallbackWaterTarget =
        profile?.dailyWaterTargetMl ?? AppConstants.defaultDailyWaterTargetMl;
    final fallbackStepTarget =
        profile?.dailyStepTarget ?? AppConstants.defaultDailyStepTarget;

    await Future.wait<void>(<Future<void>>[
      dashboardProvider.loadTodaySummary(
        userId: userId,
        fallbackWaterTargetMl: fallbackWaterTarget,
        fallbackStepTarget: fallbackStepTarget,
        isRefresh: false,
      ),
      waterProvider.loadWaterData(
        userId: userId,
        date: DateTime.now(),
        fallbackTargetMl: fallbackWaterTarget,
      ),
      workoutProvider.loadWorkoutData(
        userId: userId,
        date: DateTime.now(),
        fallbackStepTarget: fallbackStepTarget,
      ),
    ]);
  }

  Future<void> _retryWater(BuildContext context) async {
    final authProvider = context.read<AuthProvider>();
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    final fallbackWaterTarget =
        authProvider.userProfile?.dailyWaterTargetMl ??
        AppConstants.defaultDailyWaterTargetMl;

    await waterProvider.loadWaterData(
      userId: userId,
      date: DateTime.now(),
      fallbackTargetMl: fallbackWaterTarget,
    );
  }

  Future<void> _retryWorkout(BuildContext context) async {
    final authProvider = context.read<AuthProvider>();
    final workoutProvider = context.read<WorkoutProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    final fallbackStepTarget =
        authProvider.userProfile?.dailyStepTarget ??
        AppConstants.defaultDailyStepTarget;

    await workoutProvider.loadWorkoutData(
      userId: userId,
      date: DateTime.now(),
      fallbackStepTarget: fallbackStepTarget,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final dashboardProvider = context.watch<DashboardProvider>();
    final waterProvider = context.watch<WaterProvider>();
    final workoutProvider = context.watch<WorkoutProvider>();
    final profile = authProvider.userProfile;
    final displayName = (profile?.fullName.trim().isNotEmpty ?? false)
        ? profile!.fullName.trim()
        : 'Pengguna';

    final showInitialLoading =
        (dashboardProvider.isLoading && !dashboardProvider.hasLoaded) ||
        (waterProvider.isLoading && !waterProvider.hasLoaded) ||
        (workoutProvider.isLoading && !workoutProvider.hasLoaded);
    final showBlockingError =
        dashboardProvider.errorMessage != null && !dashboardProvider.hasLoaded;
    final hasHydrationBlockingError =
        waterProvider.errorMessage != null && !waterProvider.hasLoaded;
    final hasWorkoutBlockingError =
        workoutProvider.errorMessage != null && !workoutProvider.hasLoaded;
    final activeRefreshError =
        (dashboardProvider.hasLoaded ? dashboardProvider.errorMessage : null) ??
        (waterProvider.hasLoaded ? waterProvider.errorMessage : null) ??
        (workoutProvider.hasLoaded ? workoutProvider.errorMessage : null);
    final showInlineRefreshError = activeRefreshError != null;
    final hasWaterActivity =
        waterProvider.totalWaterMl > 0 || waterProvider.logsCount > 0;
    final hasWorkoutActivity =
        workoutProvider.totalDurationSeconds > 0 ||
        workoutProvider.totalStepsCount > 0 ||
        workoutProvider.sessionsCount > 0;
    final isDashboardEmpty = !hasWaterActivity && !hasWorkoutActivity;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard ${AppConstants.appName}'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed:
                dashboardProvider.isLoading ||
                    dashboardProvider.isRefreshing ||
                    waterProvider.isLoading ||
                    workoutProvider.isLoading
                ? null
                : () => _handleRefresh(context),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        key: const Key('dashboard_refresh_indicator'),
        onRefresh: () => _handleRefresh(context),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _GreetingHeaderCard(
              displayName: displayName,
              todayLabel: AppFormatters.formatIndonesianDate(DateTime.now()),
            ),
            const SizedBox(height: 16),
            if (showInitialLoading)
              const AppLoadingView(
                key: Key('dashboard_loading_view'),
                message: 'Memuat ringkasan hidrasi dan olahraga hari ini...',
              )
            else if (showBlockingError)
              AppErrorStateCard(
                key: const Key('dashboard_error_state'),
                title: 'Ringkasan Harian Gagal Dimuat',
                message: dashboardProvider.errorMessage!,
                retryButtonKey: const Key('dashboard_retry_button'),
                onRetry: () => _handleRetry(context),
              )
            else ...[
              if (showInlineRefreshError) ...[
                _InlineRefreshErrorBanner(
                  message: activeRefreshError,
                  onRetry: () => _handleRetry(context),
                ),
                const SizedBox(height: 16),
              ],
              if (!hasHydrationBlockingError &&
                  !hasWorkoutBlockingError &&
                  isDashboardEmpty) ...[
                AppEmptyStateCard(
                  key: const Key('dashboard_empty_state'),
                  icon: Icons.wb_sunny_outlined,
                  title: 'Belum Ada Aktivitas Hari Ini',
                  description:
                      'Catatan minum air dan sesi olahraga Anda hari ini masih kosong. Mulai catat sekarang untuk menjaga target harian.',
                  actionLabel: 'Catat Minum Pertama',
                  onAction: () => onNavigateToTab(1),
                ),
                const SizedBox(height: 16),
              ],
              if (hasHydrationBlockingError)
                AppErrorStateCard(
                  key: const Key('dashboard_water_error_state'),
                  title: 'Ringkasan Hidrasi Gagal Dimuat',
                  message: waterProvider.errorMessage!,
                  retryButtonKey: const Key('dashboard_water_retry_button'),
                  onRetry: () => _retryWater(context),
                )
              else
                _HydrationSummaryCard(
                  todayWaterMl: waterProvider.totalWaterMl,
                  dailyWaterTargetMl: waterProvider.dailyTargetMl,
                  waterLogsCount: waterProvider.logsCount,
                  waterProgress: waterProvider.progress,
                  waterPercentage: waterProvider.percentage,
                  remainingWaterMl: waterProvider.remainingMl,
                  isWaterTargetReached: waterProvider.isTargetReached,
                  onTapQuickAction: () => onNavigateToTab(1),
                ),
              const SizedBox(height: 16),
              if (hasWorkoutBlockingError)
                AppErrorStateCard(
                  key: const Key('dashboard_workout_error_state'),
                  title: 'Ringkasan Olahraga Gagal Dimuat',
                  message: workoutProvider.errorMessage!,
                  retryButtonKey: const Key('dashboard_workout_retry_button'),
                  onRetry: () => _retryWorkout(context),
                )
              else
                _WorkoutSummaryCard(
                  todayWorkoutDurationSeconds:
                      workoutProvider.totalDurationSeconds,
                  todayStepsCount: workoutProvider.totalStepsCount,
                  dailyStepTarget: workoutProvider.dailyStepTarget,
                  workoutSessionsCount: workoutProvider.sessionsCount,
                  stepProgress: workoutProvider.stepProgress,
                  stepPercentage: workoutProvider.stepPercentage,
                  onTapQuickAction: () => onNavigateToTab(2),
                ),
              const SizedBox(height: 16),
              _QuickNavigationSection(
                onOpenHydration: () => onNavigateToTab(1),
                onOpenWorkout: () => onNavigateToTab(2),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GreetingHeaderCard extends StatelessWidget {
  const _GreetingHeaderCard({
    required this.displayName,
    required this.todayLabel,
  });

  final String displayName;
  final String todayLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[
            AppTheme.hydrationBlue,
            Color(0xFF0369A1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.water_drop_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, $displayName!',
                      style: textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      todayLabel,
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            AppConstants.appTagline,
            style: textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineRefreshErrorBanner extends StatelessWidget {
  const _InlineRefreshErrorBanner({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      key: const Key('dashboard_inline_error_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.wifi_off_rounded,
            color: colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onErrorContainer,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const Key('dashboard_retry_button'),
            onPressed: onRetry,
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

class _HydrationSummaryCard extends StatelessWidget {
  const _HydrationSummaryCard({
    required this.todayWaterMl,
    required this.dailyWaterTargetMl,
    required this.waterLogsCount,
    required this.waterProgress,
    required this.waterPercentage,
    required this.remainingWaterMl,
    required this.isWaterTargetReached,
    required this.onTapQuickAction,
  });

  final int todayWaterMl;
  final int dailyWaterTargetMl;
  final int waterLogsCount;
  final double waterProgress;
  final int waterPercentage;
  final int remainingWaterMl;
  final bool isWaterTargetReached;
  final VoidCallback onTapQuickAction;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final formattedCurrent = AppFormatters.formatNumber(todayWaterMl);
    final formattedTarget = AppFormatters.formatNumber(dailyWaterTargetMl);
    final formattedRemaining = AppFormatters.formatNumber(remainingWaterMl);

    return Card(
      key: const Key('dashboard_water_card'),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.hydrationBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.water_drop_rounded,
                    color: AppTheme.hydrationBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Progres Hidrasi Hari Ini',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        waterLogsCount > 0
                            ? '$waterLogsCount catatan minum hari ini'
                            : 'Belum ada catatan minum hari ini',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.hydrationBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$waterPercentage%',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppTheme.hydrationBlue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '$formattedCurrent ml',
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.hydrationBlue,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '/ $formattedTarget ml',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: waterProgress,
                minHeight: 10,
                backgroundColor: AppTheme.hydrationBlue.withValues(alpha: 0.14),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.hydrationBlue,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  isWaterTargetReached
                      ? Icons.check_circle_rounded
                      : Icons.info_outline_rounded,
                  size: 18,
                  color: isWaterTargetReached
                      ? AppTheme.activityGreen
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isWaterTargetReached
                        ? 'Target minum air harian sudah tercapai!'
                        : 'Sisa $formattedRemaining ml lagi untuk mencapai target harian.',
                    style: textTheme.bodySmall?.copyWith(
                      color: isWaterTargetReached
                          ? AppTheme.activityGreen
                          : colorScheme.onSurfaceVariant,
                      fontWeight: isWaterTargetReached
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onTapQuickAction,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text('Buka Modul Hidrasi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutSummaryCard extends StatelessWidget {
  const _WorkoutSummaryCard({
    required this.todayWorkoutDurationSeconds,
    required this.todayStepsCount,
    required this.dailyStepTarget,
    required this.workoutSessionsCount,
    required this.stepProgress,
    required this.stepPercentage,
    required this.onTapQuickAction,
  });

  final int todayWorkoutDurationSeconds;
  final int todayStepsCount;
  final int dailyStepTarget;
  final int workoutSessionsCount;
  final double stepProgress;
  final int stepPercentage;
  final VoidCallback onTapQuickAction;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final formattedDuration = AppFormatters.formatDuration(
      todayWorkoutDurationSeconds,
    );
    final formattedSteps = AppFormatters.formatNumber(todayStepsCount);
    final formattedStepTarget = AppFormatters.formatNumber(dailyStepTarget);

    return Card(
      key: const Key('dashboard_workout_card'),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.activityGreen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.directions_run_rounded,
                    color: AppTheme.activityGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ringkasan Olahraga Hari Ini',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        workoutSessionsCount > 0
                            ? '$workoutSessionsCount sesi olahraga tercatat hari ini'
                            : 'Belum ada sesi olahraga hari ini',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.activityGreen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$stepPercentage%',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppTheme.activityGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    icon: Icons.timer_outlined,
                    label: 'Total Durasi',
                    value: formattedDuration,
                    accentColor: AppTheme.activityGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MetricTile(
                    icon: Icons.directions_walk_rounded,
                    label: 'Total Langkah',
                    value: '$formattedSteps langkah',
                    accentColor: AppTheme.activityGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Target Langkah Harian',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  '$formattedSteps / $formattedStepTarget',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: stepProgress,
                minHeight: 10,
                backgroundColor: AppTheme.activityGreen.withValues(alpha: 0.14),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.activityGreen,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onTapQuickAction,
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.activityGreen,
                ),
                icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                label: const Text('Buka Modul Olahraga'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accentColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickNavigationSection extends StatelessWidget {
  const _QuickNavigationSection({
    required this.onOpenHydration,
    required this.onOpenWorkout,
  });

  final VoidCallback onOpenHydration;
  final VoidCallback onOpenWorkout;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Aksi Cepat',
          style: textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const Key('dashboard_quick_water_button'),
                onPressed: onOpenHydration,
                icon: const Icon(Icons.local_drink_rounded),
                label: const Text('Catat Minum'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.hydrationBlue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                key: const Key('dashboard_quick_workout_button'),
                onPressed: onOpenWorkout,
                icon: const Icon(Icons.directions_run_rounded),
                label: const Text('Mulai Olahraga'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.activityGreen,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
