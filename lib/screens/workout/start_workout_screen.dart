import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/core/utils/app_constants.dart';
import 'package:hydrostep/core/utils/formatters.dart';
import 'package:hydrostep/core/utils/workout_step_detector.dart';
import 'package:hydrostep/models/workout_log_model.dart';
import 'package:hydrostep/providers/auth_provider.dart';
import 'package:hydrostep/providers/workout_provider.dart';
import 'package:hydrostep/widgets/state_views.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';

typedef AccelerometerStreamFactory = Stream<AccelerometerEvent> Function();

enum _WorkoutSessionState { idle, running, paused, stopped }

class StartWorkoutScreen extends StatefulWidget {
  const StartWorkoutScreen({
    super.key,
    this.accelerometerStreamFactory,
  });

  final AccelerometerStreamFactory? accelerometerStreamFactory;

  @override
  State<StartWorkoutScreen> createState() => _StartWorkoutScreenState();
}

class _StartWorkoutScreenState extends State<StartWorkoutScreen> {
  final WorkoutStepDetector _stepDetector = WorkoutStepDetector();

  String _selectedActivity = WorkoutActivityTypes.walking;
  _WorkoutSessionState _sessionState = _WorkoutSessionState.idle;
  int _elapsedSeconds = 0;
  int _sessionSteps = 0;
  bool _sensorUnavailable = false;
  bool _hasReceivedSensorEvent = false;
  String? _sensorWarningMessage;

  Timer? _timer;
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadWorkoutDataIfNeeded();
    });
  }

  @override
  void dispose() {
    _stopTimer();
    _stopAccelerometer();
    super.dispose();
  }

  Future<void> _loadWorkoutDataIfNeeded() async {
    if (!mounted) {
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final workoutProvider = context.read<WorkoutProvider>();
    final userId = authProvider.userId;

    if (userId == null) {
      return;
    }

    if (workoutProvider.loadedUserId == userId && workoutProvider.hasLoaded) {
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

  Future<void> _refreshWorkoutData() async {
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

  void _startSession() {
    _stepDetector.reset();
    setState(() {
      _elapsedSeconds = 0;
      _sessionSteps = 0;
      _sensorUnavailable = false;
      _hasReceivedSensorEvent = false;
      _sensorWarningMessage = null;
      _sessionState = _WorkoutSessionState.running;
    });
    _startTimer();
    _startAccelerometer();
  }

  void _pauseSession() {
    _stopTimer();
    _stopAccelerometer();
    setState(() {
      _sessionState = _WorkoutSessionState.paused;
    });
  }

  void _resumeSession() {
    _stepDetector.reset();
    setState(() {
      _sensorUnavailable = false;
      _sensorWarningMessage = null;
      _sessionState = _WorkoutSessionState.running;
    });
    _startTimer();
    _startAccelerometer();
  }

  void _stopSession() {
    _stopTimer();
    _stopAccelerometer();
    setState(() {
      _sessionState = _WorkoutSessionState.stopped;
    });
  }

  void _resetSession() {
    _stopTimer();
    _stopAccelerometer();
    _stepDetector.reset();
    setState(() {
      _elapsedSeconds = 0;
      _sessionSteps = 0;
      _sensorUnavailable = false;
      _hasReceivedSensorEvent = false;
      _sensorWarningMessage = null;
      _sessionState = _WorkoutSessionState.idle;
    });
  }

  void _startTimer() {
    _stopTimer();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _sessionState != _WorkoutSessionState.running) {
        return;
      }
      setState(() {
        _elapsedSeconds++;
      });
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _startAccelerometer() {
    _stopAccelerometer();
    try {
      final streamFactory =
          widget.accelerometerStreamFactory ??
          () => accelerometerEventStream(
            samplingPeriod: SensorInterval.gameInterval,
          );
      final stream = streamFactory();
      _accelerometerSubscription = stream.listen(
        (event) {
          if (!mounted || _sessionState != _WorkoutSessionState.running) {
            return;
          }
          final detectedStep = _stepDetector.processSample(
            x: event.x,
            y: event.y,
            z: event.z,
          );
          if (!_hasReceivedSensorEvent || detectedStep) {
            setState(() {
              _hasReceivedSensorEvent = true;
              _sensorUnavailable = false;
              _sensorWarningMessage = null;
              if (detectedStep) {
                _sessionSteps++;
              }
            });
          }
        },
        onError: (_) {
          if (!mounted) {
            return;
          }
          _stopAccelerometer();
          setState(() {
            _sensorUnavailable = true;
            _sensorWarningMessage =
                'Sensor Accelerometer tidak tersedia di perangkat/emulator ini. Gunakan mode fallback langkah di bawah.';
          });
        },
        cancelOnError: false,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _sensorUnavailable = true;
        _sensorWarningMessage =
            'Gagal mengaktifkan sensor Accelerometer. Gunakan mode fallback langkah di bawah.';
      });
    }
  }

  void _stopAccelerometer() {
    _accelerometerSubscription?.cancel();
    _accelerometerSubscription = null;
  }

  void _addSimulatedSteps(int delta) {
    if (delta <= 0) {
      return;
    }
    setState(() {
      _sessionSteps += delta;
    });
  }

  Future<void> _showManualStepsDialog() async {
    final newSteps = await showDialog<int>(
      context: context,
      builder: (_) => _ManualStepsDialog(initialSteps: _sessionSteps),
    );

    if (newSteps == null || !mounted) {
      return;
    }

    setState(() {
      _sessionSteps = newSteps;
    });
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

  String get _statusLabel {
    switch (_sessionState) {
      case _WorkoutSessionState.idle:
        return 'Siap Dimulai';
      case _WorkoutSessionState.running:
        return 'Sedang Berjalan';
      case _WorkoutSessionState.paused:
        return 'Dijeda';
      case _WorkoutSessionState.stopped:
        return 'Sesi Selesai';
    }
  }

  String get _sensorStatusText {
    if (_sensorUnavailable && _sensorWarningMessage != null) {
      return _sensorWarningMessage!;
    }
    switch (_sessionState) {
      case _WorkoutSessionState.idle:
        return 'Sensor Accelerometer siap aktif saat sesi dimulai.';
      case _WorkoutSessionState.running:
        return _hasReceivedSensorEvent
            ? 'Sensor Accelerometer aktif mendeteksi gerakan secara langsung.'
            : 'Mendengarkan sensor Accelerometer (atau gunakan fallback emulator di bawah).';
      case _WorkoutSessionState.paused:
        return 'Penghitungan sensor dijeda sementara.';
      case _WorkoutSessionState.stopped:
        return 'Perekaman sensor selesai untuk sesi ini.';
    }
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

  @override
  Widget build(BuildContext context) {
    final workoutProvider = context.watch<WorkoutProvider>();

    final showInitialLoading =
        workoutProvider.isLoading && !workoutProvider.hasLoaded;
    final showBlockingError =
        workoutProvider.errorMessage != null && !workoutProvider.hasLoaded;
    final showInlineError =
        workoutProvider.errorMessage != null && workoutProvider.hasLoaded;

    return Scaffold(
      key: const Key('start_workout_screen'),
      appBar: AppBar(
        title: const Text('Mulai Olahraga'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang ringkasan olahraga',
            onPressed: workoutProvider.isLoading ? null : _refreshWorkoutData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        key: const Key('workout_refresh_indicator'),
        onRefresh: _refreshWorkoutData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            if (showInitialLoading)
              const AppLoadingView(
                key: Key('workout_loading_view'),
                message: 'Memuat data olahraga hari ini...',
              )
            else if (showBlockingError) ...[
              AppErrorStateCard(
                key: const Key('workout_error_state'),
                title: 'Data Olahraga Gagal Dimuat',
                message: workoutProvider.errorMessage!,
                retryButtonKey: const Key('workout_retry_button'),
                onRetry: _refreshWorkoutData,
              ),
              const SizedBox(height: 16),
            ] else ...[
              if (showInlineError) ...[
                _InlineWorkoutErrorBanner(
                  message: workoutProvider.errorMessage!,
                  onRetry: _refreshWorkoutData,
                ),
                const SizedBox(height: 12),
              ],
              _TodayWorkoutSummaryBanner(
                totalDurationSeconds: workoutProvider.totalDurationSeconds,
                totalStepsCount: workoutProvider.totalStepsCount,
                dailyStepTarget: workoutProvider.dailyStepTarget,
                sessionsCount: workoutProvider.sessionsCount,
                stepProgress: workoutProvider.stepProgress,
                stepPercentage: workoutProvider.stepPercentage,
              ),
              const SizedBox(height: 16),
            ],
            _ActivitySelectorCard(
              selectedActivity: _selectedActivity,
              isLocked:
                  _sessionState == _WorkoutSessionState.running ||
                  _sessionState == _WorkoutSessionState.paused,
              iconForActivity: _iconForActivity,
              onSelectActivity: (activity) {
                setState(() {
                  _selectedActivity = activity;
                });
              },
            ),
            const SizedBox(height: 16),
            _TimerSessionCard(
              activityType: _selectedActivity,
              activityIcon: _iconForActivity(_selectedActivity),
              statusLabel: _statusLabel,
              formattedClock: _formatClock(_elapsedSeconds),
              sessionState: _sessionState,
              onStart: _startSession,
              onPause: _pauseSession,
              onResume: _resumeSession,
              onStop: _stopSession,
              onReset: _resetSession,
            ),
            const SizedBox(height: 16),
            _StepSensorCard(
              sessionSteps: _sessionSteps,
              sensorStatusText: _sensorStatusText,
              sensorUnavailable: _sensorUnavailable,
              isRunning: _sessionState == _WorkoutSessionState.running,
              canAdjustSteps: _sessionState != _WorkoutSessionState.idle,
              onSimulate10: () => _addSimulatedSteps(10),
              onSimulate50: () => _addSimulatedSteps(50),
              onOpenManualInput: _showManualStepsDialog,
            ),
            if (_sessionState == _WorkoutSessionState.stopped) ...[
              const SizedBox(height: 16),
              _CompletedSessionSummaryCard(
                activityType: _selectedActivity,
                elapsedSeconds: _elapsedSeconds,
                sessionSteps: _sessionSteps,
                onReset: _resetSession,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TodayWorkoutSummaryBanner extends StatelessWidget {
  const _TodayWorkoutSummaryBanner({
    required this.totalDurationSeconds,
    required this.totalStepsCount,
    required this.dailyStepTarget,
    required this.sessionsCount,
    required this.stepProgress,
    required this.stepPercentage,
  });

  final int totalDurationSeconds;
  final int totalStepsCount;
  final int dailyStepTarget;
  final int sessionsCount;
  final double stepProgress;
  final int stepPercentage;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      key: const Key('workout_today_summary_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                        'Aktivitas Olahraga Hari Ini',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        sessionsCount > 0
                            ? '$sessionsCount sesi tercatat (${AppFormatters.formatDuration(totalDurationSeconds)})'
                            : 'Belum ada sesi tersimpan hari ini',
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
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: stepProgress,
                minHeight: 8,
                backgroundColor: AppTheme.activityGreen.withValues(alpha: 0.14),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.activityGreen,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${AppFormatters.formatNumber(totalStepsCount)} / ${AppFormatters.formatNumber(dailyStepTarget)} langkah harian',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivitySelectorCard extends StatelessWidget {
  const _ActivitySelectorCard({
    required this.selectedActivity,
    required this.isLocked,
    required this.iconForActivity,
    required this.onSelectActivity,
  });

  final String selectedActivity;
  final bool isLocked;
  final IconData Function(String) iconForActivity;
  final ValueChanged<String> onSelectActivity;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pilih Jenis Olahraga',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (isLocked) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Terkunci saat sesi aktif',
                      textAlign: TextAlign.end,
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: WorkoutActivityTypes.all.map((activity) {
                final selected = activity == selectedActivity;
                return ChoiceChip(
                  key: Key('workout_activity_chip_$activity'),
                  avatar: Icon(
                    iconForActivity(activity),
                    size: 18,
                    color: selected
                        ? Colors.white
                        : AppTheme.activityGreen,
                  ),
                  label: Text(activity),
                  selected: selected,
                  selectedColor: AppTheme.activityGreen,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : colorScheme.onSurface,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  ),
                  onSelected: isLocked
                      ? null
                      : (isSelected) {
                          if (isSelected) {
                            onSelectActivity(activity);
                          }
                        },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimerSessionCard extends StatelessWidget {
  const _TimerSessionCard({
    required this.activityType,
    required this.activityIcon,
    required this.statusLabel,
    required this.formattedClock,
    required this.sessionState,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onStop,
    required this.onReset,
  });

  final String activityType;
  final IconData activityIcon;
  final String statusLabel;
  final String formattedClock;
  final _WorkoutSessionState sessionState;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(activityIcon, color: AppTheme.activityGreen),
                    const SizedBox(width: 8),
                    Text(
                      activityType,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Container(
                  key: const Key('workout_session_status_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.activityGreen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusLabel,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppTheme.activityGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              formattedClock,
              key: const Key('workout_timer_display'),
              style: textTheme.displayMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Durasi Sesi Olahraga',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            if (sessionState == _WorkoutSessionState.idle)
              FilledButton.icon(
                key: const Key('workout_start_button'),
                onPressed: onStart,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Mulai Sesi'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.activityGreen,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              )
            else if (sessionState == _WorkoutSessionState.running)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('workout_pause_button'),
                      onPressed: onPause,
                      icon: const Icon(Icons.pause_rounded),
                      label: const Text('Jeda'),
                      style: OutlinedButton.styleFrom(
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
                      key: const Key('workout_stop_button'),
                      onPressed: onStop,
                      icon: const Icon(Icons.stop_rounded),
                      label: const Text('Selesai'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colorScheme.error,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else if (sessionState == _WorkoutSessionState.paused)
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('workout_resume_button'),
                      onPressed: onResume,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Lanjutkan'),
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('workout_stop_button'),
                      onPressed: onStop,
                      icon: const Icon(Icons.stop_rounded),
                      label: const Text('Selesai'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colorScheme.error,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              OutlinedButton.icon(
                key: const Key('workout_reset_button'),
                onPressed: onReset,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Reset / Sesi Baru'),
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
    );
  }
}

class _StepSensorCard extends StatelessWidget {
  const _StepSensorCard({
    required this.sessionSteps,
    required this.sensorStatusText,
    required this.sensorUnavailable,
    required this.isRunning,
    required this.canAdjustSteps,
    required this.onSimulate10,
    required this.onSimulate50,
    required this.onOpenManualInput,
  });

  final int sessionSteps;
  final String sensorStatusText;
  final bool sensorUnavailable;
  final bool isRunning;
  final bool canAdjustSteps;
  final VoidCallback onSimulate10;
  final VoidCallback onSimulate50;
  final VoidCallback onOpenManualInput;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                    Icons.sensors_rounded,
                    color: AppTheme.activityGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Estimasi Langkah (Sensor Gerak)',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${AppFormatters.formatNumber(sessionSteps)} langkah',
                        key: const Key('workout_session_steps_text'),
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.activityGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: sensorUnavailable
                    ? colorScheme.errorContainer.withValues(alpha: 0.5)
                    : colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    sensorUnavailable
                        ? Icons.warning_amber_rounded
                        : (isRunning
                            ? Icons.check_circle_outline_rounded
                            : Icons.info_outline_rounded),
                    size: 18,
                    color: sensorUnavailable
                        ? colorScheme.error
                        : (isRunning
                            ? AppTheme.activityGreen
                            : colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      sensorStatusText,
                      key: const Key('workout_sensor_status_text'),
                      style: textTheme.bodySmall?.copyWith(
                        color: sensorUnavailable
                            ? colorScheme.onErrorContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Fallback Aman Emulator / Simulasi Langkah',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('workout_simulate_10_steps_button'),
                  onPressed: canAdjustSteps ? onSimulate10 : null,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('+10 Langkah'),
                ),
                OutlinedButton.icon(
                  key: const Key('workout_simulate_50_steps_button'),
                  onPressed: canAdjustSteps ? onSimulate50 : null,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('+50 Langkah'),
                ),
                FilledButton.tonalIcon(
                  key: const Key('workout_manual_steps_button'),
                  onPressed: canAdjustSteps ? onOpenManualInput : null,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Input Manual'),
                ),
              ],
            ),
            if (!canAdjustSteps) ...[
              const SizedBox(height: 6),
              Text(
                'Tekan "Mulai Sesi" terlebih dahulu untuk mengaktifkan sensor atau simulasi langkah.',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CompletedSessionSummaryCard extends StatelessWidget {
  const _CompletedSessionSummaryCard({
    required this.activityType,
    required this.elapsedSeconds,
    required this.sessionSteps,
    required this.onReset,
  });

  final String activityType;
  final int elapsedSeconds;
  final int sessionSteps;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      key: const Key('workout_completed_summary_card'),
      color: AppTheme.activityGreen.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppTheme.activityGreen,
                ),
                const SizedBox(width: 8),
                Text(
                  'Ringkasan Sesi Selesai',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Jenis Olahraga: $activityType',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Durasi: ${AppFormatters.formatDuration(elapsedSeconds)}',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Estimasi Langkah: ${AppFormatters.formatNumber(sessionSteps)} langkah',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            Text(
              'Fitur ambil/unggah foto bukti olahraga (Kamera/Galeri) & simpan permanen ke Supabase akan ditambahkan pada tahap T12.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Siapkan Sesi Baru'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineWorkoutErrorBanner extends StatelessWidget {
  const _InlineWorkoutErrorBanner({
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
            onPressed: onRetry,
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

class _ManualStepsDialog extends StatefulWidget {
  const _ManualStepsDialog({required this.initialSteps});

  final int initialSteps;

  @override
  State<_ManualStepsDialog> createState() => _ManualStepsDialogState();
}

class _ManualStepsDialogState extends State<_ManualStepsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialSteps.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Atur Estimasi Langkah (Fallback)'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Gunakan input ini bila menguji di emulator tanpa sensor gerak fisik.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('workout_manual_steps_input'),
                controller: _controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Jumlah Langkah',
                  hintText: 'Contoh: 500',
                  suffixText: 'langkah',
                  prefixIcon: Icon(Icons.directions_walk_rounded),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Jumlah langkah wajib diisi.';
                  }
                  final parsed = int.tryParse(trimmed);
                  if (parsed == null || parsed < 0) {
                    return 'Jumlah langkah tidak boleh negatif.';
                  }
                  return null;
                },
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
          key: const Key('workout_manual_steps_save_button'),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(int.parse(_controller.text.trim()));
            }
          },
          child: const Text('Terapkan'),
        ),
      ],
    );
  }
}
