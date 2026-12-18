import 'package:hydrostep/core/utils/app_constants.dart';

class UserProfileModel {
  const UserProfileModel({
    required this.id,
    required this.fullName,
    this.dailyWaterTargetMl = AppConstants.defaultDailyWaterTargetMl,
    this.dailyStepTarget = AppConstants.defaultDailyStepTarget,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final int dailyWaterTargetMl;
  final int dailyStepTarget;
  final DateTime? createdAt;

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    final createdAtRaw = json['created_at'];
    DateTime? parsedCreatedAt;
    if (createdAtRaw is String && createdAtRaw.isNotEmpty) {
      parsedCreatedAt = DateTime.tryParse(createdAtRaw);
    }

    return UserProfileModel(
      id: json['id'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      dailyWaterTargetMl:
          (json['daily_water_target_ml'] as num?)?.toInt() ??
          AppConstants.defaultDailyWaterTargetMl,
      dailyStepTarget:
          (json['daily_step_target'] as num?)?.toInt() ??
          AppConstants.defaultDailyStepTarget,
      createdAt: parsedCreatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'full_name': fullName,
      'daily_water_target_ml': dailyWaterTargetMl,
      'daily_step_target': dailyStepTarget,
    };
  }

  UserProfileModel copyWith({
    String? id,
    String? fullName,
    int? dailyWaterTargetMl,
    int? dailyStepTarget,
    DateTime? createdAt,
  }) {
    return UserProfileModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      dailyWaterTargetMl: dailyWaterTargetMl ?? this.dailyWaterTargetMl,
      dailyStepTarget: dailyStepTarget ?? this.dailyStepTarget,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProfileModel &&
        other.id == id &&
        other.fullName == fullName &&
        other.dailyWaterTargetMl == dailyWaterTargetMl &&
        other.dailyStepTarget == dailyStepTarget &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    fullName,
    dailyWaterTargetMl,
    dailyStepTarget,
    createdAt,
  );
}
