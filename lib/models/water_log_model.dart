class WaterLogModel {
  const WaterLogModel({
    required this.id,
    required this.userId,
    required this.amountMl,
    this.note,
    required this.loggedAt,
  });

  final String id;
  final String userId;
  final int amountMl;
  final String? note;
  final DateTime loggedAt;

  factory WaterLogModel.fromJson(Map<String, dynamic> json) {
    final loggedAtRaw = json['logged_at'];
    DateTime parsedLoggedAt = DateTime.now();
    if (loggedAtRaw is String && loggedAtRaw.isNotEmpty) {
      parsedLoggedAt = DateTime.tryParse(loggedAtRaw)?.toLocal() ?? parsedLoggedAt;
    } else if (loggedAtRaw is DateTime) {
      parsedLoggedAt = loggedAtRaw.toLocal();
    }

    final rawNote = json['note'] as String?;
    final normalizedNote = rawNote != null && rawNote.trim().isNotEmpty
        ? rawNote.trim()
        : null;

    return WaterLogModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      amountMl: (json['amount_ml'] as num?)?.toInt() ?? 0,
      note: normalizedNote,
      loggedAt: parsedLoggedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (id.isNotEmpty) 'id': id,
      'user_id': userId,
      'amount_ml': amountMl,
      'note': note,
      'logged_at': loggedAt.toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> toInsertJson() {
    return <String, dynamic>{
      'user_id': userId,
      'amount_ml': amountMl,
      'note': note,
      'logged_at': loggedAt.toUtc().toIso8601String(),
    };
  }

  WaterLogModel copyWith({
    String? id,
    String? userId,
    int? amountMl,
    String? note,
    bool clearNote = false,
    DateTime? loggedAt,
  }) {
    return WaterLogModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      amountMl: amountMl ?? this.amountMl,
      note: clearNote ? null : (note ?? this.note),
      loggedAt: loggedAt ?? this.loggedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WaterLogModel &&
        other.id == id &&
        other.userId == userId &&
        other.amountMl == amountMl &&
        other.note == note &&
        other.loggedAt == loggedAt;
  }

  @override
  int get hashCode => Object.hash(id, userId, amountMl, note, loggedAt);
}
