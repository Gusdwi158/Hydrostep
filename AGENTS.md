# AGENTS.md — HydroStep Development Guidelines

Panduan dan aturan kerja wajib bagi AI Agent saat mengembangkan aplikasi **HydroStep** (*Catat Langkahmu, Jaga Hidrasimu Setiap Hari*).

## 1. Sumber Kebenaran (Source of Truth)
Sebelum menulis atau mengubah kode, AI Agent wajib merujuk pada dokumen berikut:
* `docs/PRD.md` — Spesifikasi produk, *user stories* (US-01–US-08), dan kebutuhan non-fungsional.
* `docs/ARCHITECTURE.md` — Arsitektur berlapis, struktur folder, skema database Supabase, dan alur navigasi.
* `docs/TASK.md` — Daftar tugas ber-ID (`T01`–`T15`), penanggung jawab 3 anggota tim, dan kriteria uji.

## 2. Stack Teknologi & Arsitektur Berlapis
* **Platform & Framework:** Flutter & Dart (target utama: Android, mendukung *debug* & `flutter build apk --release`).
* **Desain UI:** Material 3 dengan palet utama Biru Hidrasi (`#0284C7`) dan Hijau Aktivitas (`#10B981`).
* **State Management:** `provider` (`ChangeNotifier`) — `AuthProvider`, `WaterProvider`, `WorkoutProvider`.
* **Backend & Database:** Supabase (Auth email/password, PostgreSQL + RLS, Storage bucket `workout-photos`).
* **Sensor & Media:** `sensors_plus` (*Accelerometer* dengan *fallback* emulator) dan `image_picker` (Kamera/Galeri).
* **Konfigurasi Rahasia:** `flutter_dotenv` (`.env` wajib masuk `.gitignore`).

Patuhi pemisahan layer berikut secara konsisten di `lib/`:
1. `lib/models/` — Struktur data (`UserProfileModel`, `WaterLogModel`, `WorkoutLogModel`) dengan `fromJson` / `toJson`.
2. `lib/repositories/` — Komunikasi ke `SupabaseClient`, upload ke Storage `workout-photos`, dan translasi *exception* menjadi pesan error ramah pengguna.
3. `lib/providers/` — Pengelolaan state (`isLoading`, `errorMessage`, data aktif) dan pemanggilan `notifyListeners()` untuk sinkronisasi real-time antar halaman (termasuk ke Dashboard).
4. `lib/screens/` & `lib/widgets/` — Tampilan UI Material 3, validasi form di sisi klien, dan interaksi sensor/kamera. Dilarang memanggil `Supabase.instance.client` langsung dari layer UI.

## 3. Skema Database & Keamanan (Supabase)
* **Tabel:**
  * `profiles` (`id` FK → `auth.users.id`, `full_name`, `daily_water_target_ml` default `2000`, `daily_step_target` default `5000`)
  * `water_logs` (`id`, `user_id`, `amount_ml`, `note`, `logged_at`)
  * `workout_logs` (`id`, `user_id`, `activity_type`, `duration_seconds`, `steps_count`, `photo_url`, `note`, `logged_at`)
* **Storage Bucket:** `workout-photos` untuk menyimpan foto bukti olahraga dan mengembalikan `photo_url`.
* **Row Level Security (RLS):** Pastikan seluruh query/mutasi mematuhi kebijakan `auth.uid() = id` (untuk `profiles`) dan `auth.uid() = user_id` (untuk `water_logs` dan `workout_logs`).
* **Kredensial:** Dilarang melakukan *hardcode* `SUPABASE_URL`, `SUPABASE_ANON_KEY`, atau API key/password apa pun di dalam kode Dart maupun dokumentasi `docs/ai-log/<NIM>.md`.

## 4. Pedoman UI, State & Validasi (NFR)
* Seluruh teks UI (label, tombol, dialog, *snackbar*, dan pesan error) wajib menggunakan **Bahasa Indonesia** yang jelas.
* Setiap layar yang berinteraksi dengan Supabase wajib menangani 4 kondisi:
  1. **Loading State:** *spinner* / *shimmer* saat memuat data, autentikasi, atau upload foto.
  2. **Empty State:** pesan informatif jika data/riwayat kosong.
  3. **Error State:** pesan ramah pengguna saat koneksi gagal + tombol **Coba Lagi**.
  4. **Form Validation:** blokir field kosong, email tidak valid, password < 6 karakter, dan angka `<= 0` (target air, jumlah minum, durasi olahraga).
* Untuk modul Olahraga (`sensors_plus`), selalu sediakan mekanisme *fallback* aman untuk pengujian di emulator tanpa sensor fisik.

## 5. Aturan Penulisan Kode & Konvensi
* Gunakan *naming convention* Dart: `snake_case` untuk nama file/folder, `PascalCase` untuk class, dan `camelCase` untuk variabel/fungsi.
* Tulis kode yang bersih dan deskriptif (*self-documenting*) tanpa komentar *inline* yang tidak perlu.
* Jangan mengubah arsitektur atau menambah *package* di `pubspec.yaml` di luar cakupan task aktif tanpa persetujuan pengguna.
* Jaga ruang lingkup modifikasi sesuai kepemilikan modul tim (Anggota 1: Auth/Dashboard/Profil; Anggota 2: Modul Hidrasi; Anggota 3: Modul Olahraga) untuk meminimalkan konflik Git.

## 6. Alur Kerja Eksekusi Task (Wajib Dipatuhi)
1. **Satu Task per Sesi:** Kerjakan **hanya satu task** ber-ID sesuai urutan di `docs/TASK.md` (misal: `T01` saja). Jangan melompat ke task berikutnya tanpa konfirmasi pengguna.
2. **Rencana Sebelum Eksekusi:** Jelaskan daftar file yang akan dibuat atau diubah sebelum menulis kode jika diminta.
3. **Verifikasi Mandiri:** Setelah menyelesaikan perubahan kode, jalankan:
   ```bash
   flutter analyze
   ```
   Pastikan tidak ada *error* atau *warning* penting.
4. **Update Status & Format Laporan:** Setelah selesai, perbarui centang status di `docs/TASK.md` dan berikan ringkasan singkat berisi:
   * Kode & nama task yang selesai (misal: `T01`).
   * Daftar file yang dibuat/diubah.
   * Hasil `flutter analyze`.
   * Langkah singkat menguji fitur di HP/Emulator (dan pengingat bagi pengguna untuk mencatatnya di `docs/ai-log/<NIM>.md` sebelum *commit* dengan menyebut ID task).