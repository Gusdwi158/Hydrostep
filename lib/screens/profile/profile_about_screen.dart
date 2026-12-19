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

class ProfileAboutScreen extends StatelessWidget {
  const ProfileAboutScreen({super.key});

  Future<void> _handleRefreshProfile(BuildContext context) async {
    final authProvider = context.read<AuthProvider>();
    final dashboardProvider = context.read<DashboardProvider>();

    final refreshed = await authProvider.refreshProfile();
    if (!context.mounted) {
      return;
    }

    if (refreshed) {
      final profile = authProvider.userProfile;
      if (profile != null) {
        dashboardProvider.syncTargets(
          dailyWaterTargetMl: profile.dailyWaterTargetMl,
          dailyStepTarget: profile.dailyStepTarget,
        );
      }
    }
  }

  Future<void> _confirmAndLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('logout_confirm_dialog'),
        icon: const Icon(Icons.logout_rounded),
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Anda akan keluar dari sesi saat ini dan kembali ke halaman masuk.',
        ),
        actions: [
          TextButton(
            key: const Key('logout_cancel_button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('logout_confirm_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final dashboardProvider = context.read<DashboardProvider>();
    final waterProvider = context.read<WaterProvider>();
    final workoutProvider = context.read<WorkoutProvider>();
    final success = await authProvider.logout();

    if (!context.mounted) {
      return;
    }

    if (success) {
      dashboardProvider.reset();
      waterProvider.reset();
      workoutProvider.reset();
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

  String _extractInitials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return 'HS';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final authProvider = context.watch<AuthProvider>();
    final profile = authProvider.userProfile;
    final fullName = (profile?.fullName.trim().isNotEmpty ?? false)
        ? profile!.fullName.trim()
        : 'Pengguna ${AppConstants.appName}';
    final email = authProvider.userEmail ?? 'Email belum tersedia';
    final isLoggingOut = authProvider.isLoading;
    final isRefreshing = authProvider.isRefreshingProfile;
    final errorMessage = authProvider.errorMessage;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil & About'),
        actions: [
          IconButton(
            tooltip: 'Perbarui profil',
            onPressed: isRefreshing || isLoggingOut
                ? null
                : () => _handleRefreshProfile(context),
            icon: isRefreshing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: colorScheme.primary,
                    ),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        key: const Key('profile_refresh_indicator'),
        onRefresh: () => _handleRefreshProfile(context),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            if (errorMessage != null) ...[
              AppErrorStateCard(
                key: const Key('profile_error_state'),
                title: 'Gagal Memperbarui Profil',
                message: errorMessage,
                retryButtonKey: const Key('profile_retry_button'),
                onRetry: () => _handleRefreshProfile(context),
              ),
              const SizedBox(height: 16),
            ],
            _AccountSummaryCard(
              fullName: fullName,
              email: email,
              initials: _extractInitials(fullName),
              waterTargetMl:
                  profile?.dailyWaterTargetMl ??
                  AppConstants.defaultDailyWaterTargetMl,
              stepTarget:
                  profile?.dailyStepTarget ??
                  AppConstants.defaultDailyStepTarget,
            ),
            const SizedBox(height: 16),
            const _AboutAppCard(),
            const SizedBox(height: 16),
            const _TeamMembersCard(),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              key: const Key('profile_logout_button'),
              onPressed: isLoggingOut
                  ? null
                  : () => _confirmAndLogout(context),
              icon: isLoggingOut
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: colorScheme.error,
                      ),
                    )
                  : Icon(Icons.logout_rounded, color: colorScheme.error),
              label: Text(
                isLoggingOut ? 'Sedang keluar...' : 'Keluar Akun',
                style: TextStyle(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                side: BorderSide(color: colorScheme.error.withValues(alpha: 0.6)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountSummaryCard extends StatelessWidget {
  const _AccountSummaryCard({
    required this.fullName,
    required this.email,
    required this.initials,
    required this.waterTargetMl,
    required this.stepTarget,
  });

  final String fullName;
  final String email;
  final String initials;
  final int waterTargetMl;
  final int stepTarget;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      key: const Key('profile_account_card'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppTheme.hydrationBlue,
                  foregroundColor: Colors.white,
                  child: Text(
                    initials,
                    style: textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fullName,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.activityGreen.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Akun Aktif',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppTheme.activityGreen,
                            fontWeight: FontWeight.w600,
                          ),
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
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _ProfileTargetChip(
                    icon: Icons.water_drop_rounded,
                    label: 'Target Air',
                    value: '${AppFormatters.formatNumber(waterTargetMl)} ml',
                    accentColor: AppTheme.hydrationBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ProfileTargetChip(
                    icon: Icons.directions_walk_rounded,
                    label: 'Target Langkah',
                    value: '${AppFormatters.formatNumber(stepTarget)} langkah',
                    accentColor: AppTheme.activityGreen,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileTargetChip extends StatelessWidget {
  const _ProfileTargetChip({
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
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutAppCard extends StatelessWidget {
  const _AboutAppCard();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      key: const Key('profile_about_card'),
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
                    Icons.info_outline_rounded,
                    color: AppTheme.hydrationBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tentang ${AppConstants.appName}',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Versi ${AppConstants.appVersion}',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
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
                fontWeight: FontWeight.w600,
                color: AppTheme.hydrationBlue,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              AppConstants.appDescription,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Mata Kuliah',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  'UAS Pemrograman Mobile',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamMembersCard extends StatelessWidget {
  const _TeamMembersCard();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      key: const Key('profile_team_card'),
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
                    Icons.groups_rounded,
                    color: AppTheme.activityGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tim Pengembang',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${AppConstants.teamMembers.length} Anggota Kelompok',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < AppConstants.teamMembers.length; i++) ...[
              _TeamMemberTile(
                member: AppConstants.teamMembers[i],
                index: i + 1,
              ),
              if (i < AppConstants.teamMembers.length - 1)
                const Divider(height: 20),
            ],
          ],
        ),
      ),
    );
  }
}

class _TeamMemberTile extends StatelessWidget {
  const _TeamMemberTile({
    required this.member,
    required this.index,
  });

  final TeamMemberInfo member;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: index == 1
              ? AppTheme.hydrationBlue.withValues(alpha: 0.14)
              : AppTheme.activityGreen.withValues(alpha: 0.14),
          foregroundColor:
              index == 1 ? AppTheme.hydrationBlue : AppTheme.activityGreen,
          child: Text(
            '$index',
            style: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color:
                  index == 1 ? AppTheme.hydrationBlue : AppTheme.activityGreen,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.fullName,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'NIM: ${member.nim}',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${member.role} • ${member.moduleScope}',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
