import 'package:flutter/material.dart';
import 'package:hydrostep/core/theme/app_theme.dart';
import 'package:hydrostep/widgets/state_views.dart';

class WaterHistoryScreen extends StatelessWidget {
  const WaterHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Hidrasi'),
      ),
      body: const Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24),
          child: AppEmptyStateCard(
            icon: Icons.history_rounded,
            title: 'Riwayat Hidrasi Lengkap',
            description:
                'Halaman filter tanggal, edit, dan hapus catatan minum akan tersedia pada tahap berikutnya.',
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).pop(),
        backgroundColor: AppTheme.hydrationBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.arrow_back_rounded),
        label: const Text('Kembali'),
      ),
    );
  }
}
