import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/formatters.dart';
import 'package:hydrostep/models/water_log_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/water_provider.dart';
import 'package:hydrostep/widgets/state_views.dart';
import 'package:provider/provider.dart';

class WaterHistoryScreen extends StatefulWidget {
  const WaterHistoryScreen({super.key});

  @override
  State<WaterHistoryScreen> createState() => _WaterHistoryScreenState();
}

class _WaterHistoryScreenState extends State<WaterHistoryScreen> {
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
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    await waterProvider.loadWaterHistory(
      userId: userId,
      date: DateTime.now(),
    );
  }

  Future<void> _refreshHistory() async {
    final authProvider = context.read<AuthProvider>();
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    await waterProvider.loadWaterHistory(
      userId: userId,
      date: waterProvider.historyFilterDate,
      showAll: waterProvider.isShowingAllHistory,
    );
  }

  Future<void> _selectToday() async {
    final authProvider = context.read<AuthProvider>();
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      _showSnackBar(
        'Sesi pengguna tidak ditemukan. Silakan masuk ulang.',
        isError: true,
      );
      return;
    }

    await waterProvider.loadWaterHistory(
      userId: userId,
      date: DateTime.now(),
    );
  }

  Future<void> _selectAllHistory() async {
    final authProvider = context.read<AuthProvider>();
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      _showSnackBar(
        'Sesi pengguna tidak ditemukan. Silakan masuk ulang.',
        isError: true,
      );
      return;
    }

    await waterProvider.loadWaterHistory(
      userId: userId,
      showAll: true,
    );
  }

  Future<void> _pickDate() async {
    final waterProvider = context.read<WaterProvider>();
    final now = DateTime.now();
    final currentFilter = waterProvider.historyFilterDate ?? now;
    final initialDate = currentFilter.isAfter(now) ? now : currentFilter;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: now,
      helpText: 'Pilih Tanggal Riwayat',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );

    if (picked == null || !mounted) {
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final userId = authProvider.userId;
    if (userId == null) {
      _showSnackBar(
        'Sesi pengguna tidak ditemukan. Silakan masuk ulang.',
        isError: true,
      );
      return;
    }

    await waterProvider.loadWaterHistory(
      userId: userId,
      date: picked,
    );
  }

  Future<void> _showEditLogDialog(WaterLogModel log) async {
    final result = await showDialog<_EditWaterLogResult>(
      context: context,
      builder: (_) => _EditWaterLogDialog(log: log),
    );

    if (result == null || !mounted) {
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      _showSnackBar(
        'Sesi pengguna tidak ditemukan. Silakan masuk ulang.',
        isError: true,
      );
      return;
    }

    final success = await waterProvider.updateWaterLog(
      logId: log.id,
      userId: userId,
      amountMl: result.amountMl,
      note: result.note,
      loggedAt: log.loggedAt,
    );

    if (!mounted) {
      return;
    }

    if (success) {
      _showSnackBar(
        'Catatan minum diperbarui menjadi ${AppFormatters.formatNumber(result.amountMl)} ml.',
      );
    } else {
      _showSnackBar(
        waterProvider.errorMessage ?? 'Gagal memperbarui catatan minum.',
        isError: true,
      );
    }
  }

  Future<void> _showDeleteConfirmationDialog(WaterLogModel log) async {
    final colorScheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Catatan Minum?'),
          content: Text(
            'Catatan minum sebesar ${AppFormatters.formatNumber(log.amountMl)} ml pada ${_formatDateTimeLabel(log.loggedAt)} akan dihapus permanen.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const Key('water_delete_confirm_button'),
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
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      _showSnackBar(
        'Sesi pengguna tidak ditemukan. Silakan masuk ulang.',
        isError: true,
      );
      return;
    }

    final success = await waterProvider.deleteWaterLog(
      logId: log.id,
      userId: userId,
    );

    if (!mounted) {
      return;
    }

    if (success) {
      _showSnackBar('Catatan minum berhasil dihapus.');
    } else {
      _showSnackBar(
        waterProvider.errorMessage ?? 'Gagal menghapus catatan minum.',
        isError: true,
      );
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? colorScheme.error : AppTheme.hydrationBlue,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatDateTimeLabel(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '${AppFormatters.formatIndonesianDate(dateTime)} pukul $hour:$minute';
  }

  String _formatShortDate(DateTime date) {
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final waterProvider = context.watch<WaterProvider>();
    final now = DateTime.now();
    final filterDate = waterProvider.historyFilterDate;
    final isShowingAll = waterProvider.isShowingAllHistory;
    final isTodaySelected =
        !isShowingAll && filterDate != null && _isSameDay(filterDate, now);
    final isCustomDateSelected =
        !isShowingAll && filterDate != null && !isTodaySelected;

    final showInitialLoading =
        waterProvider.isHistoryLoading && !waterProvider.hasHistoryLoaded;
    final showBlockingError =
        waterProvider.historyErrorMessage != null &&
        !waterProvider.hasHistoryLoaded;
    final showInlineError =
        waterProvider.historyErrorMessage != null &&
        waterProvider.hasHistoryLoaded;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Hidrasi'),
        actions: [
          IconButton(
            key: const Key('water_history_datepicker_appbar_button'),
            tooltip: 'Pilih Tanggal',
            onPressed: waterProvider.isHistoryLoading || waterProvider.isSubmitting
                ? null
                : _pickDate,
            icon: const Icon(Icons.calendar_month_rounded),
          ),
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: waterProvider.isHistoryLoading || waterProvider.isSubmitting
                ? null
                : _refreshHistory,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        key: const Key('water_history_refresh_indicator'),
        onRefresh: _refreshHistory,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            _HistoryFilterBar(
              isTodaySelected: isTodaySelected,
              isCustomDateSelected: isCustomDateSelected,
              isShowingAll: isShowingAll,
              customDateLabel: isCustomDateSelected
                  ? _formatShortDate(filterDate)
                  : 'Pilih Tanggal',
              isBusy: waterProvider.isHistoryLoading || waterProvider.isSubmitting,
              onSelectToday: _selectToday,
              onPickDate: _pickDate,
              onSelectAll: _selectAllHistory,
            ),
            const SizedBox(height: 12),
            if (showInitialLoading)
              const AppLoadingView(
                key: Key('water_history_loading_view'),
                message: 'Memuat riwayat hidrasi...',
              )
            else if (showBlockingError)
              AppErrorStateCard(
                key: const Key('water_history_error_state'),
                title: 'Riwayat Hidrasi Gagal Dimuat',
                message: waterProvider.historyErrorMessage!,
                retryButtonKey: const Key('water_history_retry_button'),
                onRetry: _refreshHistory,
              )
            else ...[
              if (showInlineError) ...[
                _InlineHistoryErrorBanner(
                  message: waterProvider.historyErrorMessage!,
                  onRetry: _refreshHistory,
                ),
                const SizedBox(height: 12),
              ],
              if (waterProvider.isHistoryLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(),
                ),
              _HistorySummaryCard(
                totalWaterMl: waterProvider.historyTotalWaterMl,
                logsCount: waterProvider.historyLogsCount,
                dailyTargetMl: waterProvider.dailyTargetMl,
                filterDate: filterDate,
                isTodaySelected: isTodaySelected,
                isShowingAll: isShowingAll,
              ),
              const SizedBox(height: 16),
              if (waterProvider.historyLogs.isEmpty)
                AppEmptyStateCard(
                  key: const Key('water_history_empty_state'),
                  icon: Icons.water_drop_outlined,
                  title: isShowingAll
                      ? 'Belum Ada Riwayat Hidrasi'
                      : isTodaySelected
                      ? 'Belum Ada Catatan Minum Hari Ini'
                      : 'Belum Ada Catatan pada Tanggal Ini',
                  description: isShowingAll
                      ? 'Anda belum memiliki catatan asupan air minum. Mulai catat dari halaman Hidrasi & Target.'
                      : 'Tidak ditemukan catatan minum untuk ${AppFormatters.formatIndonesianDate(filterDate!)}.',
                  actionLabel: isShowingAll
                      ? null
                      : (isTodaySelected
                            ? 'Tampilkan Semua'
                            : 'Kembali ke Hari Ini'),
                  onAction: isShowingAll
                      ? null
                      : (isTodaySelected ? _selectAllHistory : _selectToday),
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < waterProvider.historyLogs.length; i++) ...[
                        _WaterHistoryLogTile(
                          log: waterProvider.historyLogs[i],
                          showDate: isShowingAll,
                          isBusy: waterProvider.isSubmitting,
                          onEdit: () =>
                              _showEditLogDialog(waterProvider.historyLogs[i]),
                          onDelete: () => _showDeleteConfirmationDialog(
                            waterProvider.historyLogs[i],
                          ),
                        ),
                        if (i < waterProvider.historyLogs.length - 1)
                          Divider(
                            height: 1,
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                      ],
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HistoryFilterBar extends StatelessWidget {
  const _HistoryFilterBar({
    required this.isTodaySelected,
    required this.isCustomDateSelected,
    required this.isShowingAll,
    required this.customDateLabel,
    required this.isBusy,
    required this.onSelectToday,
    required this.onPickDate,
    required this.onSelectAll,
  });

  final bool isTodaySelected;
  final bool isCustomDateSelected;
  final bool isShowingAll;
  final String customDateLabel;
  final bool isBusy;
  final VoidCallback onSelectToday;
  final VoidCallback onPickDate;
  final VoidCallback onSelectAll;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('water_history_filter_today_chip'),
            label: const Text('Hari Ini'),
            selected: isTodaySelected,
            selectedColor: AppTheme.hydrationBlue.withValues(alpha: 0.16),
            onSelected: isBusy ? null : (_) => onSelectToday(),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const Key('water_history_filter_date_chip'),
            avatar: const Icon(Icons.calendar_today_rounded, size: 16),
            label: Text(customDateLabel),
            selected: isCustomDateSelected,
            selectedColor: AppTheme.hydrationBlue.withValues(alpha: 0.16),
            onSelected: isBusy ? null : (_) => onPickDate(),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const Key('water_history_filter_all_chip'),
            label: const Text('Semua'),
            selected: isShowingAll,
            selectedColor: AppTheme.hydrationBlue.withValues(alpha: 0.16),
            onSelected: isBusy ? null : (_) => onSelectAll(),
          ),
        ],
      ),
    );
  }
}

class _HistorySummaryCard extends StatelessWidget {
  const _HistorySummaryCard({
    required this.totalWaterMl,
    required this.logsCount,
    required this.dailyTargetMl,
    required this.filterDate,
    required this.isTodaySelected,
    required this.isShowingAll,
  });

  final int totalWaterMl;
  final int logsCount;
  final int dailyTargetMl;
  final DateTime? filterDate;
  final bool isTodaySelected;
  final bool isShowingAll;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isTargetReached =
        !isShowingAll && dailyTargetMl > 0 && totalWaterMl >= dailyTargetMl;

    final title = isShowingAll
        ? 'Ringkasan Semua Riwayat'
        : isTodaySelected
        ? 'Ringkasan Hari Ini'
        : 'Ringkasan Tanggal Dipilih';
    final subtitle = isShowingAll || filterDate == null
        ? 'Seluruh catatan asupan air tersimpan'
        : AppFormatters.formatIndonesianDate(filterDate!);

    return Card(
      color: colorScheme.surfaceContainerLowest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    (isTargetReached
                            ? AppTheme.activityGreen
                            : AppTheme.hydrationBlue)
                        .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                isTargetReached
                    ? Icons.check_circle_rounded
                    : Icons.water_drop_rounded,
                color: isTargetReached
                    ? AppTheme.activityGreen
                    : AppTheme.hydrationBlue,
                size: 28,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${AppFormatters.formatNumber(totalWaterMl)} ml',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isTargetReached
                              ? AppTheme.activityGreen
                              : AppTheme.hydrationBlue,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$logsCount catatan',
                          style: textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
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
      ),
    );
  }
}

class _WaterHistoryLogTile extends StatelessWidget {
  const _WaterHistoryLogTile({
    required this.log,
    required this.showDate,
    required this.isBusy,
    required this.onEdit,
    required this.onDelete,
  });

  final WaterLogModel log;
  final bool showDate;
  final bool isBusy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formatTimestamp(DateTime dateTime) {
    final time = _formatTime(dateTime);
    if (!showDate) {
      return time;
    }
    return '${AppFormatters.formatIndonesianDate(dateTime)} • $time';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final hasNote = log.note != null && log.note!.isNotEmpty;

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      leading: CircleAvatar(
        backgroundColor: AppTheme.hydrationBlue.withValues(alpha: 0.14),
        foregroundColor: AppTheme.hydrationBlue,
        child: const Icon(Icons.water_drop_rounded, size: 20),
      ),
      title: Text(
        '+${AppFormatters.formatNumber(log.amountMl)} ml',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasNote)
            Text(
              log.note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            )
          else
            Text(
              'Tanpa catatan',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 2),
          Text(
            _formatTimestamp(log.loggedAt),
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Edit catatan',
            onPressed: isBusy ? null : onEdit,
            icon: const Icon(Icons.edit_outlined),
            color: AppTheme.hydrationBlue,
          ),
          IconButton(
            tooltip: 'Hapus catatan',
            onPressed: isBusy ? null : onDelete,
            icon: const Icon(Icons.delete_outline_rounded),
            color: colorScheme.error,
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

    return Card(
      color: colorScheme.errorContainer.withValues(alpha: 0.55),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: colorScheme.error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onErrorContainer,
                ),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditWaterLogResult {
  const _EditWaterLogResult({
    required this.amountMl,
    required this.note,
  });

  final int amountMl;
  final String? note;
}

class _EditWaterLogDialog extends StatefulWidget {
  const _EditWaterLogDialog({required this.log});

  final WaterLogModel log;

  @override
  State<_EditWaterLogDialog> createState() => _EditWaterLogDialogState();
}

class _EditWaterLogDialogState extends State<_EditWaterLogDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.log.amountMl.toString(),
    );
    _noteController = TextEditingController(text: widget.log.note ?? '');
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final amountMl = int.parse(_amountController.text.trim());
    final rawNote = _noteController.text.trim();
    Navigator.of(context).pop(
      _EditWaterLogResult(
        amountMl: amountMl,
        note: rawNote.isEmpty ? null : rawNote,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Catatan Minum'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('water_edit_amount_input'),
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Jumlah Air (ml)',
                  hintText: 'Contoh: 250',
                  suffixText: 'ml',
                  prefixIcon: Icon(Icons.water_drop_outlined),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Jumlah air wajib diisi.';
                  }
                  final parsed = int.tryParse(trimmed);
                  if (parsed == null || parsed <= 0) {
                    return 'Jumlah air harus lebih dari 0 ml.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('water_edit_note_input'),
                controller: _noteController,
                maxLength: 80,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  hintText: 'Contoh: Setelah olahraga pagi',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('water_edit_save_button'),
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
