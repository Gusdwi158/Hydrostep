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
import 'package:hydrostep/screens/workout/workout_history_detail_screen.dart';
import 'package:hydrostep/widgets/state_views.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';

typedef AccelerometerStreamFactory = Stream<AccelerometerEvent> Function();
typedef WorkoutPhotoPicker = Future<XFile?> Function(ImageSource source);

enum _WorkoutSessionState { idle, running, paused, stopped }

class StartWorkoutScreen extends StatefulWidget {
  const StartWorkoutScreen({
    super.key,
    this.accelerometerStreamFactory,
    this.photoPicker,
  });

  final AccelerometerStreamFactory? accelerometerStreamFactory;
  final WorkoutPhotoPicker? photoPicker;

  @override
  State<StartWorkoutScreen> createState() => _StartWorkoutScreenState();
}

class _StartWorkoutScreenState extends State<StartWorkoutScreen> {
  final WorkoutStepDetector _stepDetector = WorkoutStepDetector();
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _noteController = TextEditingController();

  String _selectedActivity = WorkoutActivityTypes.walking;
  _WorkoutSessionState _sessionState = _WorkoutSessionState.idle;
  int _elapsedSeconds = 0;
  int _sessionSteps = 0;
  bool _sensorUnavailable = false;
  bool _hasReceivedSensorEvent = false;
  String? _sensorWarningMessage;
  Uint8List? _selectedPhotoBytes;
  String? _selectedPhotoName;
  bool _isPickingPhoto = false;
  String? _photoErrorMessage;
  String? _validationErrorMessage;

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
    _noteController.dispose();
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
      _validationErrorMessage = null;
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
    _noteController.clear();
    setState(() {
      _elapsedSeconds = 0;
      _sessionSteps = 0;
      _sensorUnavailable = false;
      _hasReceivedSensorEvent = false;
      _sensorWarningMessage = null;
      _selectedPhotoBytes = null;
      _selectedPhotoName = null;
      _photoErrorMessage = null;
      _validationErrorMessage = null;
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
        if (_elapsedSeconds > 0 && _validationErrorMessage != null) {
          _validationErrorMessage = null;
        }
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

  Future<void> _pickPhoto(ImageSource source) async {
    final workoutProvider = context.read<WorkoutProvider>();
    if (_isPickingPhoto ||
        workoutProvider.isSubmitting ||
        workoutProvider.isUploadingPhoto) {
      return;
    }

    setState(() {
      _isPickingPhoto = true;
      _photoErrorMessage = null;
    });

    try {
      final pickedFile = widget.photoPicker != null
          ? await widget.photoPicker!(source)
          : await _imagePicker.pickImage(
              source: source,
              maxWidth: 1600,
              maxHeight: 1600,
              imageQuality: 85,
            );

      if (pickedFile == null || !mounted) {
        return;
      }

      final bytes = await pickedFile.readAsBytes();
      if (!mounted) {
        return;
      }

      if (bytes.isEmpty) {
        setState(() {
          _photoErrorMessage =
              'File foto yang dipilih kosong atau tidak valid.';
        });
        return;
      }

      final rawName = pickedFile.name.trim().isNotEmpty
          ? pickedFile.name.trim()
          : pickedFile.path
                .split(RegExp(r'[/\\]'))
                .where((segment) => segment.isNotEmpty)
                .lastOrNull ??
              '';
      final resolvedName = rawName.isNotEmpty ? rawName : 'workout.jpg';

      setState(() {
        _selectedPhotoBytes = bytes;
        _selectedPhotoName = resolvedName;
        _photoErrorMessage = null;
      });
    } on PlatformException catch (e) {
      if (!mounted) {
        return;
      }
      final code = e.code.toLowerCase();
      final message =
          code.contains('denied') || code.contains('permission')
          ? 'Izin akses kamera/galeri ditolak. Aktifkan izin di pengaturan perangkat lalu coba lagi.'
          : (source == ImageSource.camera
                ? 'Kamera tidak tersedia atau gagal dibuka. Anda dapat memilih foto dari Galeri.'
                : 'Gagal memilih foto dari galeri. Silakan coba lagi.');
      setState(() {
        _photoErrorMessage = message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _photoErrorMessage =
            'Gagal memuat foto bukti olahraga. Silakan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isPickingPhoto = false;
        });
      }
    }
  }

  void _removeSelectedPhoto() {
    final workoutProvider = context.read<WorkoutProvider>();
    if (workoutProvider.isSubmitting || workoutProvider.isUploadingPhoto) {
      return;
    }
    setState(() {
      _selectedPhotoBytes = null;
      _selectedPhotoName = null;
      _photoErrorMessage = null;
    });
  }

  Future<void> _handleSaveSession() async {
    final authProvider = context.read<AuthProvider>();
    final workoutProvider = context.read<WorkoutProvider>();

    if (workoutProvider.isSubmitting || workoutProvider.isUploadingPhoto) {
      return;
    }

    final userId = authProvider.userId;
    if (userId == null) {
      _showSnackBar(
        'Sesi pengguna tidak ditemukan. Silakan masuk ulang.',
        isError: true,
      );
      return;
    }

    if (_elapsedSeconds <= 0) {
      const message =
          'Durasi olahraga harus lebih dari 0 detik. Mulai timer terlebih dahulu sebelum menyimpan sesi.';
      setState(() {
        _validationErrorMessage = message;
      });
      _showSnackBar(message, isError: true);
      return;
    }

    if (_sessionState == _WorkoutSessionState.running ||
        _sessionState == _WorkoutSessionState.paused) {
      _stopTimer();
      _stopAccelerometer();
      setState(() {
        _sessionState = _WorkoutSessionState.stopped;
      });
    }

    setState(() {
      _validationErrorMessage = null;
    });
    FocusScope.of(context).unfocus();

    final noteText = _noteController.text.trim();
    final hadPhoto = _selectedPhotoBytes != null;

    final success = await workoutProvider.addWorkoutLog(
      userId: userId,
      activityType: _selectedActivity,
      durationSeconds: _elapsedSeconds,
      stepsCount: _sessionSteps,
      photoBytes: _selectedPhotoBytes,
      photoFileName: _selectedPhotoName,
      note: noteText.isEmpty ? null : noteText,
    );

    if (!mounted) {
      return;
    }

    if (success) {
      _resetSession();
      _showSnackBar(
        hadPhoto
            ? 'Sesi olahraga dan foto bukti berhasil disimpan!'
            : 'Sesi olahraga berhasil disimpan!',
      );
    } else {
      _showSnackBar(
        workoutProvider.errorMessage ??
            'Gagal menyimpan sesi olahraga. Silakan coba lagi.',
        isError: true,
      );
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Theme.of(context).colorScheme.error
            : AppTheme.activityGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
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

  void _openHistoryScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const WorkoutHistoryDetailScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workoutProvider = context.watch<WorkoutProvider>();
    final isBusy =
        workoutProvider.isSubmitting || workoutProvider.isUploadingPhoto;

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
            key: const Key('workout_history_appbar_button'),
            tooltip: 'Riwayat Olahraga',
            onPressed: isBusy ? null : _openHistoryScreen,
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            tooltip: 'Muat ulang ringkasan olahraga',
            onPressed: workoutProvider.isLoading || isBusy
                ? null
                : _refreshWorkoutData,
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
                onOpenHistory: isBusy ? null : _openHistoryScreen,
              ),
              const SizedBox(height: 16),
            ],
            _ActivitySelectorCard(
              selectedActivity: _selectedActivity,
              isLocked:
                  isBusy ||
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
              isBusy: isBusy,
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
              canAdjustSteps:
                  !isBusy && _sessionState != _WorkoutSessionState.idle,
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
                isBusy: isBusy,
                onReset: _resetSession,
              ),
            ],
            const SizedBox(height: 16),
            _WorkoutPhotoAndSaveCard(
              noteController: _noteController,
              selectedPhotoBytes: _selectedPhotoBytes,
              selectedPhotoName: _selectedPhotoName,
              photoErrorMessage: _photoErrorMessage,
              validationErrorMessage: _validationErrorMessage,
              isPickingPhoto: _isPickingPhoto,
              isUploadingPhoto: workoutProvider.isUploadingPhoto,
              isSubmitting: workoutProvider.isSubmitting,
              onPickCamera: () => _pickPhoto(ImageSource.camera),
              onPickGallery: () => _pickPhoto(ImageSource.gallery),
              onRemovePhoto: _removeSelectedPhoto,
              onSaveSession: _handleSaveSession,
            ),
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
    this.onOpenHistory,
  });

  final int totalDurationSeconds;
  final int totalStepsCount;
  final int dailyStepTarget;
  final int sessionsCount;
  final double stepProgress;
  final int stepPercentage;
  final VoidCallback? onOpenHistory;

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
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${AppFormatters.formatNumber(totalStepsCount)} / ${AppFormatters.formatNumber(dailyStepTarget)} langkah harian',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('workout_open_history_button'),
                  onPressed: onOpenHistory,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.activityGreen,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.history_rounded, size: 16),
                  label: const Text('Riwayat'),
                ),
              ],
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
    required this.isBusy,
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
  final bool isBusy;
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
                onPressed: isBusy ? null : onStart,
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
                      onPressed: isBusy ? null : onPause,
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
                      onPressed: isBusy ? null : onStop,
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
                      onPressed: isBusy ? null : onResume,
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
                      onPressed: isBusy ? null : onStop,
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
                onPressed: isBusy ? null : onReset,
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
    required this.isBusy,
    required this.onReset,
  });

  final String activityType;
  final int elapsedSeconds;
  final int sessionSteps;
  final bool isBusy;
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
              'Lengkapi foto bukti (opsional) dan catatan di bawah, lalu tekan Simpan Sesi Olahraga.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: isBusy ? null : onReset,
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

class _WorkoutPhotoAndSaveCard extends StatelessWidget {
  const _WorkoutPhotoAndSaveCard({
    required this.noteController,
    required this.selectedPhotoBytes,
    required this.selectedPhotoName,
    required this.photoErrorMessage,
    required this.validationErrorMessage,
    required this.isPickingPhoto,
    required this.isUploadingPhoto,
    required this.isSubmitting,
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onRemovePhoto,
    required this.onSaveSession,
  });

  final TextEditingController noteController;
  final Uint8List? selectedPhotoBytes;
  final String? selectedPhotoName;
  final String? photoErrorMessage;
  final String? validationErrorMessage;
  final bool isPickingPhoto;
  final bool isUploadingPhoto;
  final bool isSubmitting;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onRemovePhoto;
  final VoidCallback onSaveSession;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isBusy = isSubmitting || isUploadingPhoto;

    return Card(
      key: const Key('workout_photo_save_card'),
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
                    Icons.camera_alt_rounded,
                    color: AppTheme.activityGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bukti Foto & Simpan Sesi',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Ambil foto dari Kamera atau Galeri, isi catatan, lalu simpan ke akun Anda.',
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
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('workout_pick_camera_button'),
                    onPressed: isPickingPhoto || isBusy ? null : onPickCamera,
                    icon: const Icon(Icons.photo_camera_rounded, size: 18),
                    label: const Text('Kamera'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('workout_pick_gallery_button'),
                    onPressed: isPickingPhoto || isBusy ? null : onPickGallery,
                    icon: const Icon(Icons.photo_library_rounded, size: 18),
                    label: const Text('Galeri'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (isPickingPhoto) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Memuat foto dari perangkat...',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
            if (photoErrorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('workout_photo_error_message'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 18,
                      color: colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        photoErrorMessage!,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (selectedPhotoBytes != null)
              Container(
                key: const Key('workout_photo_preview'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.activityGreen.withValues(alpha: 0.35),
                  ),
                  color: colorScheme.surfaceContainerLow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(13),
                      ),
                      child: Image.memory(
                        selectedPhotoBytes!,
                        width: double.infinity,
                        height: 200,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            width: double.infinity,
                            height: 160,
                            color: colorScheme.surfaceContainerHighest,
                            alignment: Alignment.center,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.image_outlined,
                                  size: 36,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Preview foto siap diunggah',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: AppTheme.activityGreen,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              selectedPhotoName ?? 'foto_olahraga.jpg',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            key: const Key('workout_remove_photo_button'),
                            onPressed: isBusy ? null : onRemovePhoto,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: colorScheme.error,
                            ),
                            label: Text(
                              'Hapus',
                              style: TextStyle(color: colorScheme.error),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                key: const Key('workout_photo_empty_preview'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colorScheme.outlineVariant,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 34,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada foto bukti dipilih',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pilih foto dari Kamera atau Galeri untuk melihat preview sebelum menyimpan.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('workout_note_input'),
              controller: noteController,
              enabled: !isBusy,
              minLines: 2,
              maxLines: 3,
              maxLength: 250,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Catatan Olahraga (Opsional)',
                hintText: 'Contoh: Lari pagi 3 putaran di taman, badan terasa bugar',
                prefixIcon: Icon(Icons.notes_rounded),
                alignLabelWithHint: true,
              ),
            ),
            if (validationErrorMessage != null) ...[
              const SizedBox(height: 8),
              Container(
                key: const Key('workout_duration_validation_error'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        validationErrorMessage!,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (isBusy) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('workout_upload_loading_indicator'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.activityGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppTheme.activityGreen,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isUploadingPhoto
                            ? 'Mengunggah foto bukti olahraga ke server...'
                            : 'Menyimpan sesi olahraga ke Supabase...',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppTheme.activityGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const Key('workout_save_session_button'),
              onPressed: isBusy ? null : onSaveSession,
              icon: isBusy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_upload_rounded),
              label: Text(
                isUploadingPhoto
                    ? 'Mengunggah Foto...'
                    : (isSubmitting
                          ? 'Menyimpan Sesi...'
                          : 'Simpan Sesi Olahraga'),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.activityGreen,
                foregroundColor: Colors.white,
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
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
                ],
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
