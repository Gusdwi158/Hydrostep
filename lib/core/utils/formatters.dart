class AppFormatters {
  AppFormatters._();

  static const List<String> _indonesianDays = <String>[
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> _indonesianMonths = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static String formatNumber(int value) {
    final isNegative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();

    for (var i = 0; i < digits.length; i++) {
      final positionFromRight = digits.length - i;
      buffer.write(digits[i]);
      if (positionFromRight > 1 && positionFromRight % 3 == 1) {
        buffer.write('.');
      }
    }

    return isNegative ? '-${buffer.toString()}' : buffer.toString();
  }

  static String formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) {
      return '0 menit';
    }

    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      if (minutes > 0) {
        return '$hours jam $minutes mnt';
      }
      return '$hours jam';
    }

    if (minutes > 0) {
      if (seconds > 0 && minutes < 10) {
        return '$minutes mnt $seconds dtk';
      }
      return '$minutes menit';
    }

    return '$seconds detik';
  }

  static String formatIndonesianDate(DateTime date) {
    final dayName = _indonesianDays[date.weekday - 1];
    final monthName = _indonesianMonths[date.month - 1];
    return '$dayName, ${date.day} $monthName ${date.year}';
  }
}
