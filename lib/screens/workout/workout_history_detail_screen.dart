import 'package:flutter/material.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/formatters.dart';
import 'package:hydrostep/models/workout_log_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/workout_provider.dart';
import 'package:hydrostep/widgets/state_views.dart';
import 'package:provider/provider.dart';

typedef WorkoutNetworkPhotoBuilder =
    Widget Function(
      BuildContext context,
      String photoUrl, {
      double? width,
      double? height,
      BoxFit fit,
    });

class WorkoutHistoryDetailScreen extends StatefulWidget {
  const WorkoutHistoryDetailScreen({
    super.key,
    this.photoBuilder,
  });

  final WorkoutNetworkPhotoBuilder? photoBuilder;

  @override
  State<WorkoutHistoryDetailScreen> createState() =>
      _WorkoutHistoryDetailScreenState();
}

class _WorkoutHistoryDetailScreenState
    extends State<WorkoutHistoryDetailScreen> {
  static const String _allFilterLabel = 'Semua';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialHistory();
    });
  }

  Future<void> _loadInitialHistory() async {
    if (!mounted) {
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final workoutProvider = context.read<WorkoutProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    await workoutProvider.loadWorkoutHistory(userId: userId);
  }

  Future<void> _refreshHistory() async {
    final authProvider = context.read<AuthProvider>();
    final workoutProvider = context.read<WorkoutProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    await workoutProvider.loadWorkoutHistory(
      userId: userId,
      activityType: workoutProvider.historyFilterActivityType,
    );
  }

  Future<void> _selectActivityFilter(String? activityType) async {
    final authProvider = context.read<AuthProvider>();
    final workoutProvider = context.read<WorkoutProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      _showSnackBar(
        'Sesi pengguna tidak ditemukan. Silakan masuk ulang.',
        isError: true,
      );
      return;
    }

    await workoutProvider.setHistoryActivityFilter(
      userId: userId,
      activityType: activityType,
    );
  }

  Future<void> _openDetailScreen(WorkoutLogModel log) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => WorkoutDetailScreen(
          log: log,
          photoBuilder: widget.photoBuilder,
        ),
      ),
    );

    if (deleted == true && mounted) {
      _showSnackBar('Sesi olahraga berhasil dihapus.');
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? colorScheme.error : AppTheme.activityGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final workoutProvider = context.watch<WorkoutProvider>();
    final activeFilter = workoutProvider.historyFilterActivityType;
    final historyLogs = workoutProvider.historyLogs;

    final showInitialLoading =
        workoutProvider.isHistoryLoading && !workoutProvider.hasHistoryLoaded;
    final showBlockingError =
        workoutProvider.historyErrorMessage != null &&
        !workoutProvider.hasHistoryLoaded;
    final showInlineError =
        workoutProvider.historyErrorMessage != null &&
        workoutProvider.hasHistoryLoaded;
    final isBusy =
        workoutProvider.isHistoryLoading || workoutProvider.isSubmitting;

    return Scaffold(
      key: const Key('workout_history_screen'),
      appBar: AppBar(
        title: const Text('Riwayat Olahraga'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: isBusy ? null : _refreshHistory,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        key: const Key('workout_history_refresh_indicator'),
        onRefresh: _refreshHistory,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            _ActivityFilterBar(
              activeFilter: activeFilter,
              isBusy: isBusy,
              onSelectFilter: _selectActivityFilter,
            ),
            if (workoutProvider.isHistoryLoading &&
                workoutProvider.hasHistoryLoaded) ...[
              const SizedBox(height: 10),
              const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(999)),
                child: LinearProgressIndicator(
                  key: Key('workout_history_filter_loading'),
                  minHeight: 4,
                  color: AppTheme.activityGreen,
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (showInitialLoading)
              const AppLoadingView(
                key: Key('workout_history_loading_view'),
                message: 'Memuat riwayat olahraga...',
              )
            else if (showBlockingError)
              AppErrorStateCard(
                key: const Key('workout_history_error_state'),
                title: 'Riwayat Olahraga Gagal Dimuat',
                message: workoutProvider.historyErrorMessage!,
                retryButtonKey: const Key('workout_history_retry_button'),
                onRetry: _refreshHistory,
              )
            else ...[
              if (showInlineError) ...[
                _InlineHistoryErrorBanner(
                  message: workoutProvider.historyErrorMessage!,
                  onRetry: _refreshHistory,
                ),
                const SizedBox(height: 12),
              ],
              if (historyLogs.isEmpty)
                AppEmptyStateCard(
                  key: const Key('workout_history_empty_state'),
                  icon: Icons.directions_run_rounded,
                  title: activeFilter == null
                      ? 'Belum Ada Riwayat Olahraga'
                      : 'Belum Ada Sesi $activeFilter',
                  description: activeFilter == null
                      ? 'Sesi olahraga yang Anda simpan akan tampil di sini lengkap dengan durasi, langkah, catatan, dan foto bukti.'
                      : 'Belum ada riwayat olahraga pada kategori $activeFilter. Pilih kategori lain atau tampilkan semua sesi.',
                  actionLabel: activeFilter == null
                      ? 'Mulai Olahraga'
                      : 'Tampilkan Semua',
                  onAction: activeFilter == null
                      ? () => Navigator.of(context).maybePop()
                      : () => _selectActivityFilter(_allFilterLabel),
                )
              else ...[
                _HistorySummaryStrip(
                  logs: historyLogs,
                  activeFilter: activeFilter,
                ),
                const SizedBox(height: 12),
                ...historyLogs.map(
                  (log) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _WorkoutHistoryCard(
                      log: log,
                      photoBuilder: widget.photoBuilder,
                      onTap: () => _openDetailScreen(log),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class WorkoutDetailScreen extends StatefulWidget {
  const WorkoutDetailScreen({
    super.key,
    required this.log,
    this.photoBuilder,
  });

  final WorkoutLogModel log;
  final WorkoutNetworkPhotoBuilder? photoBuilder;

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  Future<void> _confirmAndDelete() async {
    final workoutProvider = context.read<WorkoutProvider>();
    if (workoutProvider.isSubmitting) {
      return;
    }

    final colorScheme = Theme.of(context).colorScheme;
    final hasPhoto =
        widget.log.photoUrl != null && widget.log.photoUrl!.trim().isNotEmpty;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Sesi Olahraga?'),
          content: Text(
            'Sesi ${widget.log.activityType} pada ${_formatDateTimeLabel(widget.log.loggedAt)} akan dihapus permanen${hasPhoto ? ' beserta foto buktinya' : ''}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const Key('workout_delete_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
              ),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      _showErrorSnackBar(
        'Sesi pengguna tidak ditemukan. Silakan masuk ulang.',
      );
      return;
    }

    final success = await workoutProvider.deleteWorkoutLog(
      logId: widget.log.id,
      userId: userId,
      photoUrl: widget.log.photoUrl,
    );

    if (!mounted) {
      return;
    }

    if (success) {
      Navigator.of(context).pop(true);
    } else {
      _showErrorSnackBar(
        workoutProvider.errorMessage ??
            'Gagal menghapus sesi olahraga. Silakan coba lagi.',
      );
    }
  }

  void _showErrorSnackBar(String message) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final workoutProvider = context.watch<WorkoutProvider>();
    final isSubmitting = workoutProvider.isSubmitting;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final log = widget.log;
    final hasPhoto = log.photoUrl != null && log.photoUrl!.trim().isNotEmpty;
    final noteText = log.note?.trim();
    final hasNote = noteText != null && noteText.isNotEmpty;

    return Scaffold(
      key: const Key('workout_detail_screen'),
      appBar: AppBar(
        title: const Text('Detail Olahraga'),
        actions: [
          IconButton(
            key: const Key('workout_detail_appbar_delete_button'),
            tooltip: 'Hapus Sesi',
            onPressed: isSubmitting ? null : _confirmAndDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              color: isSubmitting ? null : colorScheme.error,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (hasPhoto)
            Card(
              key: const Key('workout_detail_photo_card'),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 250,
                    child: _buildWorkoutPhoto(
                      context,
                      log.photoUrl!,
                      photoBuilder: widget.photoBuilder,
                      width: double.infinity,
                      height: 250,
                      isDetailView: true,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.photo_camera_back_rounded,
                          size: 18,
                          color: AppTheme.activityGreen,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Foto Bukti Olahraga',
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            Card(
              key: const Key('workout_detail_no_photo_card'),
              color: colorScheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.no_photography_outlined,
                      size: 36,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tidak ada foto bukti pada sesi ini',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.activityGreen.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          _iconForActivity(log.activityType),
                          color: AppTheme.activityGreen,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              log.activityType,
                              key: const Key('workout_detail_activity_type'),
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_rounded,
                                  size: 14,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _formatDateTimeLabel(log.loggedAt),
                                    key: const Key('workout_detail_date'),
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _DetailMetricTile(
                          metricKey: const Key('workout_detail_duration'),
                          icon: Icons.timer_outlined,
                          label: 'Durasi',
                          value: AppFormatters.formatDuration(
                            log.durationSeconds,
                          ),
                          subtitle: _formatClock(log.durationSeconds),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DetailMetricTile(
                          metricKey: const Key('workout_detail_steps'),
                          icon: Icons.directions_walk_rounded,
                          label: 'Jumlah Langkah',
                          value:
                              '${AppFormatters.formatNumber(log.stepsCount)} langkah',
                          subtitle: 'Tercatat pada sesi',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.notes_rounded,
                        size: 20,
                        color: AppTheme.activityGreen,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Catatan Sesi',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    hasNote ? noteText : 'Tidak ada catatan untuk sesi ini.',
                    key: const Key('workout_detail_note'),
                    style: textTheme.bodyMedium?.copyWith(
                      color: hasNote
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                      fontStyle: hasNote ? FontStyle.normal : FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            key: const Key('workout_detail_delete_button'),
            onPressed: isSubmitting ? null : _confirmAndDelete,
            icon: isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.delete_outline_rounded),
            label: Text(
              isSubmitting ? 'Menghapus Sesi...' : 'Hapus Sesi Olahraga',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityFilterBar extends StatelessWidget {
  const _ActivityFilterBar({
    required this.activeFilter,
    required this.isBusy,
    required this.onSelectFilter,
  });

  final String? activeFilter;
  final bool isBusy;
  final ValueChanged<String?> onSelectFilter;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final options = <String>['Semua', ...WorkoutActivityTypes.all];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Filter Jenis Olahraga',
          style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: options.map((option) {
              final isSelected =
                  (option == 'Semua' && activeFilter == null) ||
                  option == activeFilter;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  key: Key('workout_filter_chip_$option'),
                  avatar: option == 'Semua'
                      ? Icon(
                          Icons.filter_list_rounded,
                          size: 16,
                          color: isSelected
                              ? Colors.white
                              : AppTheme.activityGreen,
                        )
                      : Icon(
                          _iconForActivity(option),
                          size: 16,
                          color: isSelected
                              ? Colors.white
                              : AppTheme.activityGreen,
                        ),
                  label: Text(option),
                  selected: isSelected,
                  selectedColor: AppTheme.activityGreen,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : colorScheme.onSurface,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  ),
                  onSelected: isBusy
                      ? null
                      : (selected) {
                          if (selected) {
                            onSelectFilter(option == 'Semua' ? null : option);
                          }
                        },
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _HistorySummaryStrip extends StatelessWidget {
  const _HistorySummaryStrip({
    required this.logs,
    required this.activeFilter,
  });

  final List<WorkoutLogModel> logs;
  final String? activeFilter;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    var totalDuration = 0;
    var totalSteps = 0;
    for (final log in logs) {
      if (log.durationSeconds > 0) {
        totalDuration += log.durationSeconds;
      }
      if (log.stepsCount > 0) {
        totalSteps += log.stepsCount;
      }
    }

    return Container(
      key: const Key('workout_history_summary_strip'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.activityGreen.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.insights_rounded,
            color: AppTheme.activityGreen,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activeFilter == null
                      ? 'Menampilkan ${logs.length} sesi olahraga'
                      : 'Menampilkan ${logs.length} sesi $activeFilter',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Total ${AppFormatters.formatDuration(totalDuration)} • ${AppFormatters.formatNumber(totalSteps)} langkah',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkoutHistoryCard extends StatelessWidget {
  const _WorkoutHistoryCard({
    required this.log,
    required this.onTap,
    this.photoBuilder,
  });

  final WorkoutLogModel log;
  final VoidCallback onTap;
  final WorkoutNetworkPhotoBuilder? photoBuilder;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = log.photoUrl != null && log.photoUrl!.trim().isNotEmpty;
    final hasNote = log.note != null && log.note!.trim().isNotEmpty;

    return Card(
      key: Key('workout_history_item_${log.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: hasPhoto
                      ? _buildWorkoutPhoto(
                          context,
                          log.photoUrl!,
                          photoBuilder: photoBuilder,
                          width: 64,
                          height: 64,
                          isDetailView: false,
                        )
                      : Container(
                          color: AppTheme.activityGreen.withValues(alpha: 0.14),
                          alignment: Alignment.center,
                          child: Icon(
                            _iconForActivity(log.activityType),
                            color: AppTheme.activityGreen,
                            size: 28,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            log.activityType,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (hasPhoto)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.activityGreen.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.photo_rounded,
                                  size: 12,
                                  color: AppTheme.activityGreen,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'Foto',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppTheme.activityGreen,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${AppFormatters.formatDuration(log.durationSeconds)} • ${AppFormatters.formatNumber(log.stepsCount)} langkah',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppTheme.activityGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDateTimeLabel(log.loggedAt),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (hasNote) ...[
                      const SizedBox(height: 4),
                      Text(
                        log.note!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailMetricTile extends StatelessWidget {
  const _DetailMetricTile({
    required this.metricKey,
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
  });

  final Key metricKey;
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;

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
              Icon(icon, size: 16, color: AppTheme.activityGreen),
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
            key: metricKey,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineHistoryErrorBanner extends StatelessWidget {
  const _InlineHistoryErrorBanner({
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
      key: const Key('workout_history_inline_error'),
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
            key: const Key('workout_history_inline_retry_button'),
            onPressed: onRetry,
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

Widget _buildWorkoutPhoto(
  BuildContext context,
  String photoUrl, {
  required WorkoutNetworkPhotoBuilder? photoBuilder,
  double? width,
  double? height,
  required bool isDetailView,
}) {
  if (photoBuilder != null) {
    return photoBuilder(
      context,
      photoUrl,
      width: width,
      height: height,
      fit: BoxFit.cover,
    );
  }

  final colorScheme = Theme.of(context).colorScheme;
  final textTheme = Theme.of(context).textTheme;

  return Image.network(
    photoUrl,
    width: width,
    height: height,
    fit: BoxFit.cover,
    loadingBuilder: (context, child, loadingProgress) {
      if (loadingProgress == null) {
        return child;
      }
      return Container(
        width: width,
        height: height,
        color: colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: isDetailView
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppTheme.activityGreen,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Memuat foto bukti...',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            : const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppTheme.activityGreen,
                ),
              ),
      );
    },
    errorBuilder: (context, error, stackTrace) {
      return Container(
        width: width,
        height: height,
        color: colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        padding: EdgeInsets.all(isDetailView ? 16 : 6),
        child: isDetailView
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.broken_image_outlined,
                    size: 36,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Foto bukti tidak dapat dimuat. Periksa koneksi internet Anda.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            : Icon(
                Icons.broken_image_outlined,
                size: 24,
                color: colorScheme.onSurfaceVariant,
              ),
      );
    },
  );
}

IconData _iconForActivity(String activityType) {
  switch (activityType) {
    case WorkoutActivityTypes.running:
      return Icons.directions_run_rounded;
    case WorkoutActivityTypes.stretching:
      return Icons.self_improvement_rounded;
    case WorkoutActivityTypes.cycling:
      return Icons.directions_bike_rounded;
    case WorkoutActivityTypes.walking:
    default:
      return Icons.directions_walk_rounded;
  }
}

String _formatDateTimeLabel(DateTime dateTime) {
  final hour = dateTime.hour.toString().padLeft(2, '0');
  final minute = dateTime.minute.toString().padLeft(2, '0');
  return '${AppFormatters.formatIndonesianDate(dateTime)} pukul $hour:$minute';
}

String _formatClock(int totalSeconds) {
  final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
  final hours = safeSeconds ~/ 3600;
  final minutes = (safeSeconds % 3600) ~/ 60;
  final seconds = safeSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    final hh = hours.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
  return '$mm:$ss';
}
