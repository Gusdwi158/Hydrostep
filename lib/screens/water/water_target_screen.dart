import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/core/utils/formatters.dart';
import 'package:hydrostep/models/water_log_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/dashboard_provider.dart';
import 'package:hydrostep/providers/water_provider.dart';
import 'package:hydrostep/screens/water/water_history_screen.dart';
import 'package:hydrostep/widgets/state_views.dart';
import 'package:provider/provider.dart';

class WaterTargetScreen extends StatefulWidget {
  const WaterTargetScreen({super.key});

  @override
  State<WaterTargetScreen> createState() => _WaterTargetScreenState();
}

class _WaterTargetScreenState extends State<WaterTargetScreen> {
  final _manualFormKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadWaterDataIfNeeded();
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadWaterDataIfNeeded() async {
    if (!mounted) {
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    if (waterProvider.loadedUserId == userId && waterProvider.hasLoaded) {
      return;
    }

    final fallbackTarget =
        authProvider.userProfile?.dailyWaterTargetMl ??
        AppConstants.defaultDailyWaterTargetMl;

    await waterProvider.loadWaterData(
      userId: userId,
      date: DateTime.now(),
      fallbackTargetMl: fallbackTarget,
    );
  }

  Future<void> _refreshWaterData() async {
    final authProvider = context.read<AuthProvider>();
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    final fallbackTarget =
        authProvider.userProfile?.dailyWaterTargetMl ??
        AppConstants.defaultDailyWaterTargetMl;

    await waterProvider.loadWaterData(
      userId: userId,
      date: DateTime.now(),
      fallbackTargetMl: fallbackTarget,
    );
  }

  Future<void> _submitWaterAmount({
    required int amountMl,
    String? note,
    bool clearManualForm = false,
  }) async {
    final authProvider = context.read<AuthProvider>();
    final waterProvider = context.read<WaterProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      _showSnackBar('Sesi pengguna tidak ditemukan. Silakan masuk ulang.', isError: true);
      return;
    }

    final success = await waterProvider.addWaterLog(
      userId: userId,
      amountMl: amountMl,
      note: note,
    );

    if (!mounted) {
      return;
    }

    if (success) {
      if (clearManualForm) {
        _amountController.clear();
        _noteController.clear();
        FocusScope.of(context).unfocus();
      }
      _showSnackBar(
        'Berhasil mencatat +${AppFormatters.formatNumber(amountMl)} ml air minum.',
      );
    } else {
      _showSnackBar(
        waterProvider.errorMessage ?? 'Gagal mencatat asupan air.',
        isError: true,
      );
    }
  }

  Future<void> _handleManualSubmit() async {
    if (!(_manualFormKey.currentState?.validate() ?? false)) {
      return;
    }

    final amount = int.parse(_amountController.text.trim());
    final noteText = _noteController.text.trim();

    await _submitWaterAmount(
      amountMl: amount,
      note: noteText.isEmpty ? null : noteText,
      clearManualForm: true,
    );
  }

  Future<void> _showEditTargetDialog(int currentTargetMl) async {
    final newTarget = await showDialog<int>(
      context: context,
      builder: (_) => _EditWaterTargetDialog(currentTargetMl: currentTargetMl),
    );

    if (newTarget == null || !mounted) {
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

    final success = await waterProvider.updateDailyTarget(
      userId: userId,
      targetMl: newTarget,
    );

    if (!mounted) {
      return;
    }

    if (success) {
      try {
        context.read<DashboardProvider>().syncTargets(
          dailyWaterTargetMl: newTarget,
        );
      } on ProviderNotFoundException {
        // Aman bila WaterTargetScreen dirender terpisah saat pengujian unit/widget.
      }
      await authProvider.refreshProfile();
      if (!mounted) {
        return;
      }
      _showSnackBar(
        'Target harian diperbarui menjadi ${AppFormatters.formatNumber(newTarget)} ml.',
      );
    } else {
      _showSnackBar(
        waterProvider.errorMessage ?? 'Gagal memperbarui target harian.',
        isError: true,
      );
    }
  }

  void _openHistoryScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const WaterHistoryScreen(),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    final waterProvider = context.watch<WaterProvider>();

    final showInitialLoading =
        waterProvider.isLoading && !waterProvider.hasLoaded;
    final showBlockingError =
        waterProvider.errorMessage != null && !waterProvider.hasLoaded;
    final showInlineError =
        waterProvider.errorMessage != null && waterProvider.hasLoaded;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hidrasi & Target'),
        actions: [
          IconButton(
            key: const Key('water_history_appbar_button'),
            tooltip: 'Riwayat Hidrasi',
            onPressed: _openHistoryScreen,
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: waterProvider.isLoading || waterProvider.isSubmitting
                ? null
                : _refreshWaterData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        key: const Key('water_refresh_indicator'),
        onRefresh: _refreshWaterData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            if (showInitialLoading)
              const AppLoadingView(
                key: Key('water_loading_view'),
                message: 'Memuat data hidrasi hari ini...',
              )
            else if (showBlockingError)
              AppErrorStateCard(
                key: const Key('water_error_state'),
                title: 'Data Hidrasi Gagal Dimuat',
                message: waterProvider.errorMessage!,
                retryButtonKey: const Key('water_retry_button'),
                onRetry: _refreshWaterData,
              )
            else ...[
              if (showInlineError) ...[
                _InlineWaterErrorBanner(
                  message: waterProvider.errorMessage!,
                  onRetry: _refreshWaterData,
                ),
                const SizedBox(height: 12),
              ],
              _HydrationProgressCard(
                totalWaterMl: waterProvider.totalWaterMl,
                dailyTargetMl: waterProvider.dailyTargetMl,
                progress: waterProvider.progress,
                percentage: waterProvider.percentage,
                remainingMl: waterProvider.remainingMl,
                isTargetReached: waterProvider.isTargetReached,
                isBusy: waterProvider.isLoading || waterProvider.isSubmitting,
                onEditTarget: () =>
                    _showEditTargetDialog(waterProvider.dailyTargetMl),
              ),
              const SizedBox(height: 16),
              _QuickAddCard(
                isSubmitting: waterProvider.isSubmitting,
                onQuickAdd: (amount) => _submitWaterAmount(amountMl: amount),
              ),
              const SizedBox(height: 16),
              _ManualWaterInputCard(
                formKey: _manualFormKey,
                amountController: _amountController,
                noteController: _noteController,
                isSubmitting: waterProvider.isSubmitting,
                onSubmit: _handleManualSubmit,
              ),
              const SizedBox(height: 16),
              _TodayLogsSection(
                logs: waterProvider.logs,
                onOpenHistory: _openHistoryScreen,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InlineWaterErrorBanner extends StatelessWidget {
  const _InlineWaterErrorBanner({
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

class _HydrationProgressCard extends StatelessWidget {
  const _HydrationProgressCard({
    required this.totalWaterMl,
    required this.dailyTargetMl,
    required this.progress,
    required this.percentage,
    required this.remainingMl,
    required this.isTargetReached,
    required this.isBusy,
    required this.onEditTarget,
  });

  final int totalWaterMl;
  final int dailyTargetMl;
  final double progress;
  final int percentage;
  final int remainingMl;
  final bool isTargetReached;
  final bool isBusy;
  final VoidCallback onEditTarget;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accentColor = isTargetReached
        ? AppTheme.activityGreen
        : AppTheme.hydrationBlue;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Asupan Air Hari Ini',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppFormatters.formatIndonesianDate(DateTime.now()),
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('water_edit_target_button'),
                  onPressed: isBusy ? null : onEditTarget,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Ubah Target'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _WaterGlassIndicator(
                  progress: progress,
                  accentColor: accentColor,
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$percentage% Tercapai',
                          style: textTheme.labelMedium?.copyWith(
                            color: accentColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${AppFormatters.formatNumber(totalWaterMl)} ml',
                        style: textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'dari target ${AppFormatters.formatNumber(dailyTargetMl)} ml',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            isTargetReached
                                ? Icons.check_circle_rounded
                                : Icons.water_drop_outlined,
                            size: 18,
                            color: accentColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              isTargetReached
                                  ? 'Target harian tercapai!'
                                  : 'Sisa target: ${AppFormatters.formatNumber(remainingMl)} ml',
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: isTargetReached
                                    ? AppTheme.activityGreen
                                    : colorScheme.onSurface,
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
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                backgroundColor: colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaterGlassIndicator extends StatelessWidget {
  const _WaterGlassIndicator({
    required this.progress,
    required this.accentColor,
  });

  final double progress;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: 76,
      height: 112,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(10),
          topRight: Radius.circular(10),
          bottomLeft: Radius.circular(18),
          bottomRight: Radius.circular(18),
        ),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.45),
          width: 2.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(6),
          topRight: Radius.circular(6),
          bottomLeft: Radius.circular(14),
          bottomRight: Radius.circular(14),
        ),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Container(
              color: accentColor.withValues(alpha: 0.08),
            ),
            AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              heightFactor: progress.clamp(0.0, 1.0),
              widthFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      accentColor.withValues(alpha: 0.72),
                      accentColor,
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: Icon(
                Icons.water_drop_rounded,
                size: 28,
                color: progress > 0.55 ? Colors.white : accentColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddCard extends StatelessWidget {
  const _QuickAddCard({
    required this.isSubmitting,
    required this.onQuickAdd,
  });

  final bool isSubmitting;
  final ValueChanged<int> onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    const quickAmounts = <int>[200, 250, 500];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Catat Cepat',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Tambahkan asupan air minum dalam satu ketukan.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: quickAmounts.map((amount) {
                final isLast = amount == quickAmounts.last;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: isLast ? 0 : 8),
                    child: FilledButton.tonalIcon(
                      key: Key('water_quick_add_${amount}_button'),
                      onPressed: isSubmitting ? null : () => onQuickAdd(amount),
                      icon: const Icon(Icons.local_drink_rounded, size: 18),
                      label: Text('+$amount ml'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        backgroundColor: AppTheme.hydrationBlue.withValues(
                          alpha: 0.12,
                        ),
                        foregroundColor: AppTheme.hydrationBlue,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualWaterInputCard extends StatelessWidget {
  const _ManualWaterInputCard({
    required this.formKey,
    required this.amountController,
    required this.noteController,
    required this.isSubmitting,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController amountController;
  final TextEditingController noteController;
  final bool isSubmitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Catat Manual',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('water_manual_amount_input'),
                controller: amountController,
                enabled: !isSubmitting,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Jumlah Air (ml)',
                  hintText: 'Contoh: 350',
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
                key: const Key('water_manual_note_input'),
                controller: noteController,
                enabled: !isSubmitting,
                textInputAction: TextInputAction.done,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  hintText: 'Contoh: Setelah jalan pagi',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
                onFieldSubmitted: (_) {
                  if (!isSubmitting) {
                    onSubmit();
                  }
                },
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('water_manual_submit_button'),
                onPressed: isSubmitting ? null : onSubmit,
                icon: isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.add_rounded),
                label: Text(isSubmitting ? 'Menyimpan...' : 'Catat Minum'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayLogsSection extends StatelessWidget {
  const _TodayLogsSection({
    required this.logs,
    required this.onOpenHistory,
  });

  final List<WaterLogModel> logs;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final previewLogs = logs.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Catatan Minum Hari Ini',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('water_view_history_button'),
              onPressed: onOpenHistory,
              icon: const Icon(Icons.history_rounded, size: 18),
              label: const Text('Lihat Riwayat'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (logs.isEmpty)
          const AppEmptyStateCard(
            key: Key('water_empty_state'),
            icon: Icons.water_drop_outlined,
            title: 'Belum Ada Catatan Minum Hari Ini',
            description:
                'Gunakan tombol catat cepat atau form manual di atas untuk mulai mencatat asupan air Anda.',
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < previewLogs.length; i++) ...[
                  _WaterLogPreviewTile(log: previewLogs[i]),
                  if (i < previewLogs.length - 1)
                    Divider(
                      height: 1,
                      color: colorScheme.outlineVariant,
                    ),
                ],
                if (logs.length > previewLogs.length)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: TextButton(
                      onPressed: onOpenHistory,
                      child: Text(
                        'Lihat semua ${logs.length} catatan hari ini',
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _WaterLogPreviewTile extends StatelessWidget {
  const _WaterLogPreviewTile({required this.log});

  final WaterLogModel log;

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: AppTheme.hydrationBlue.withValues(alpha: 0.14),
        foregroundColor: AppTheme.hydrationBlue,
        child: const Icon(Icons.water_drop_rounded, size: 20),
      ),
      title: Text(
        '+${AppFormatters.formatNumber(log.amountMl)} ml',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        log.note != null && log.note!.isNotEmpty
            ? log.note!
            : 'Catatan minum air',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Text(
        _formatTime(log.loggedAt),
        style: textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _EditWaterTargetDialog extends StatefulWidget {
  const _EditWaterTargetDialog({required this.currentTargetMl});

  final int currentTargetMl;

  @override
  State<_EditWaterTargetDialog> createState() => _EditWaterTargetDialogState();
}

class _EditWaterTargetDialogState extends State<_EditWaterTargetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.currentTargetMl.toString(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(int.parse(_controller.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Target Harian'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Masukkan target asupan air minum harian Anda dalam satuan mililiter (ml).',
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('water_target_dialog_input'),
                controller: _controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Target Harian (ml)',
                  hintText: 'Contoh: 2000',
                  suffixText: 'ml',
                  prefixIcon: Icon(Icons.flag_rounded),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Target harian wajib diisi.';
                  }
                  final parsed = int.tryParse(trimmed);
                  if (parsed == null || parsed <= 0) {
                    return 'Target harian harus lebih dari 0 ml.';
                  }
                  return null;
                },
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
          key: const Key('water_target_dialog_save_button'),
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
