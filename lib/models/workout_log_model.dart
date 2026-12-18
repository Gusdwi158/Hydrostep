class WorkoutActivityTypes {
  WorkoutActivityTypes._();

  static const String walking = 'Jalan Kaki';
  static const String running = 'Lari Santai';
  static const String stretching = 'Stretching';
  static const String cycling = 'Bersepeda';

  static const List<String> all = <String>[
    walking,
    running,
    stretching,
    cycling,
  ];
}

class WorkoutLogModel {
  const WorkoutLogModel({
    required this.id,
    required this.userId,
    required this.activityType,
    required this.durationSeconds,
    this.stepsCount = 0,
    this.photoUrl,
    this.note,
    required this.loggedAt,
  });

  final String id;
  final String userId;
  final String activityType;
  final int durationSeconds;
  final int stepsCount;
  final String? photoUrl;
  final String? note;
  final DateTime loggedAt;

  factory WorkoutLogModel.fromJson(Map<String, dynamic> json) {
    final loggedAtRaw = json['logged_at'];
    DateTime parsedLoggedAt = DateTime.now();
    if (loggedAtRaw is String && loggedAtRaw.isNotEmpty) {
      parsedLoggedAt =
          DateTime.tryParse(loggedAtRaw)?.toLocal() ?? parsedLoggedAt;
    } else if (loggedAtRaw is DateTime) {
      parsedLoggedAt = loggedAtRaw.toLocal();
    }

    return WorkoutLogModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      activityType: _normalizeText(json['activity_type'] as String?) ?? '',
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      stepsCount: (json['steps_count'] as num?)?.toInt() ?? 0,
      photoUrl: _normalizeText(json['photo_url'] as String?),
      note: _normalizeText(json['note'] as String?),
      loggedAt: parsedLoggedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (id.isNotEmpty) 'id': id,
      'user_id': userId,
      'activity_type': activityType,
      'duration_seconds': durationSeconds,
      'steps_count': stepsCount,
      'photo_url': photoUrl,
      'note': note,
      'logged_at': loggedAt.toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> toInsertJson() {
    return <String, dynamic>{
      'user_id': userId,
      'activity_type': activityType,
      'duration_seconds': durationSeconds,
      'steps_count': stepsCount,
      'photo_url': photoUrl,
      'note': note,
      'logged_at': loggedAt.toUtc().toIso8601String(),
    };
  }

  WorkoutLogModel copyWith({
    String? id,
    String? userId,
    String? activityType,
    int? durationSeconds,
    int? stepsCount,
    String? photoUrl,
    bool clearPhotoUrl = false,
    String? note,
    bool clearNote = false,
    DateTime? loggedAt,
  }) {
    return WorkoutLogModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      activityType: activityType ?? this.activityType,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      stepsCount: stepsCount ?? this.stepsCount,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      note: clearNote ? null : (note ?? this.note),
      loggedAt: loggedAt ?? this.loggedAt,
    );
  }

  static String? _normalizeText(String? value) {
    if (value == null) {
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WorkoutLogModel &&
        other.id == id &&
        other.userId == userId &&
        other.activityType == activityType &&
        other.durationSeconds == durationSeconds &&
        other.stepsCount == stepsCount &&
        other.photoUrl == photoUrl &&
        other.note == note &&
        other.loggedAt == loggedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    activityType,
    durationSeconds,
    stepsCount,
    photoUrl,
    note,
    loggedAt,
  );
}
