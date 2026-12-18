class TeamMemberInfo {
  const TeamMemberInfo({
    required this.fullName,
    required this.nim,
    required this.role,
    required this.moduleScope,
  });

  final String fullName;
  final String nim;
  final String role;
  final String moduleScope;
}

class AppConstants {
  AppConstants._();

  static const String appName = 'HydroStep';
  static const String appTagline = 'Catat Langkahmu, Jaga Hidrasimu Setiap Hari.';
  static const String appVersion = '1.0.0';
  static const String appDescription =
      'Aplikasi mobile ringan untuk membantu memantau asupan air minum harian dan aktivitas olahraga ringan secara terpadu dalam satu alur kerja sederhana.';

  static const String profilesTable = 'profiles';
  static const String waterLogsTable = 'water_logs';
  static const String workoutLogsTable = 'workout_logs';
  static const String workoutPhotosBucket = 'workout-photos';

  static const int defaultDailyWaterTargetMl = 2000;
  static const int defaultDailyStepTarget = 5000;

  static const List<TeamMemberInfo> teamMembers = <TeamMemberInfo>[
    TeamMemberInfo(
      fullName: 'I Ketut Bagus Brihaspati',
      nim: '2415051090',
      role: 'Anggota 1 (Ketua)',
      moduleScope: 'Setup, Autentikasi, Dashboard & Profil',
    ),
    TeamMemberInfo(
      fullName: 'I Kadek Agus Dwi Adnyana',
      nim: '2415051076',
      role: 'Anggota 2',
      moduleScope: 'Modul Hidrasi (MinumYuk)',
    ),
    TeamMemberInfo(
      fullName: 'I Kadek Dimas Pradana',
      nim: '2415051046',
      role: 'Anggota 3',
      moduleScope: 'Modul Olahraga (GerakYuk)',
    ),
  ];
}
