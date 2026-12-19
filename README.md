# HydroStep

**Catat Langkahmu, Jaga Hidrasimu Setiap Hari.**

**HydroStep** adalah aplikasi mobile Android berbasis **Flutter & Dart** (Material 3) yang terintegrasi dengan **Supabase** (Authentication, PostgreSQL + *Row Level Security*, dan Storage) untuk membantu mahasiswa dan pekerja memantau asupan air minum harian sekaligus aktivitas olahraga ringan dalam satu aplikasi yang ringkas dan terpadu.

- **Versi Rilis:** `1.0.0+1`
- **Platform Target:** Android (APK Rilis & Emulator)
- **Repositori GitHub:** [github.com/Gusdwi158/Hydrostep](https://github.com/Gusdwi158/Hydrostep)
- **Unduh APK Rilis:** [GitHub Releases — HydroStep](https://github.com/Gusdwi158/Hydrostep/releases/latest)
- **Mata Kuliah:** UAS Pemrograman Mobile

---

## Tim Pengembang

| No | Nama Lengkap | NIM | Peran | Pembagian Modul |
| :-: | :--- | :---: | :--- | :--- |
| 1 | **I Ketut Bagus Brihaspati** | `2415051090` | Anggota 1 (Ketua) | Fondasi proyek, Supabase & `.env`, Autentikasi (`Login & Register`), `BottomNavigationBar`, `Dashboard Harian`, `Profil & About`, Integrasi & Rilis |
| 2 | **I Kadek Agus Dwi Adnyana** | `2415051076` | Anggota 2 | Modul Hidrasi (*MinumYuk*): `WaterLogModel`, `WaterRepository`, `WaterProvider`, `Hidrasi & Target`, `Riwayat Hidrasi` (filter, edit, hapus), & Sinkronisasi ke Dashboard |
| 3 | **I Kadek Dimas Pradana** | `2415051046` | Anggota 3 | Modul Olahraga (*GerakYuk*): `WorkoutLogModel`, `WorkoutRepository`, `WorkoutProvider`, `Mulai / Catat Olahraga` (timer, sensor `sensors_plus`, kamera/galeri `image_picker`), & `Riwayat & Detail Olahraga` |

---

## Fitur Utama (7 Screen Fungsional)

1. **Login & Register Screen**
   - Pendaftaran akun baru (otomatis membuat baris profil pada tabel `profiles`), masuk, cek sesi aktif, dan keluar akun menggunakan **Supabase Auth**.
   - Validasi form sisi klien (field kosong, format email, panjang kata sandi min. 6 karakter, kecocokan konfirmasi kata sandi) beserta *loading indicator* dan pesan error ramah pengguna berbahasa Indonesia.
2. **Dashboard Harian Screen (`BottomNavigationBar`)**
   - Ringkasan progres hidrasi hari ini (`ml` / target harian, persentase, progress bar Biru Hidrasi `#0284C7`, sisa target).
   - Ringkasan aktivitas olahraga hari ini (total durasi, total langkah vs target langkah, progress bar Hijau Aktivitas `#10B981`, jumlah sesi).
   - Tersinkronisasi secara *real-time* dari `WaterProvider` dan `WorkoutProvider`, mendukung *pull-to-refresh*, *loading state*, *empty state*, dan *error state* + tombol **Coba Lagi**.
3. **Hidrasi & Target Screen (*MinumYuk*)**
   - Visualisasi gelas air & progress bar, tombol catat cepat (`+200 ml`, `+250 ml`, `+500 ml`), input manual + catatan opsional, serta dialog ubah target air harian (`daily_water_target_ml`) dengan validasi angka `> 0`.
4. **Riwayat Hidrasi Screen**
   - Daftar catatan minum urut terbaru dengan filter tanggal (**Hari Ini**, **Pilih Tanggal**, **Semua**), fitur edit jumlah/catatan, dan hapus log dengan dialog konfirmasi.
5. **Mulai / Catat Olahraga Screen (*GerakYuk*)**
   - Pilihan jenis olahraga (`Jalan Kaki`, `Lari Santai`, `Stretching`, `Bersepeda`), timer sesi (`Mulai`, `Jeda`, `Lanjutkan`, `Selesai`, `Reset`), dan estimasi langkah menggunakan sensor **Accelerometer** (`sensors_plus`) lengkap dengan **fallback aman untuk emulator** (`+10`, `+50`, & input manual langkah).
   - Unggah foto bukti dari **Kamera** atau **Galeri** (`image_picker`) ke bucket Supabase Storage `workout-photos`, preview foto, catatan opsional, validasi durasi `> 0`, dan indikator *loading* saat unggah.
6. **Riwayat & Detail Olahraga Screen**
   - Daftar sesi olahraga urut terbaru dengan filter jenis olahraga, halaman detail lengkap (foto bukti, durasi, jumlah langkah, tanggal/jam, catatan), serta tombol hapus sesi dengan dialog konfirmasi.
7. **Profil & About Screen**
   - Menampilkan profil pengguna aktif (nama, email, target air & target langkah harian), tombol **Keluar Akun** (mereset seluruh state provider), informasi versi aplikasi **HydroStep**, dan daftar NIM & Nama lengkap 3 anggota kelompok.

---

## Arsitektur Sistem & Tech Stack

### Stack Teknologi
- **Framework:** Flutter & Dart (Material 3 — palet `#0284C7` & `#10B981`)
- **State Management:** `provider` (`ChangeNotifier`) — `AuthProvider`, `DashboardProvider`, `WaterProvider`, `WorkoutProvider`
- **Backend & Database:** `supabase_flutter` (Auth, PostgreSQL + RLS, Storage)
- **Konfigurasi Rahasia:** `flutter_dotenv` (`.env` terdaftar di `.gitignore`)
- **Perangkat Keras & Media:** `sensors_plus` (*Accelerometer*) & `image_picker` (Kamera/Galeri)

### Arsitektur Berlapis (*Layered Architecture*)
Seluruh modul mengikuti pemisahan layer secara ketat tanpa memanggil `Supabase.instance.client` langsung dari layer UI:

```text
UI Layer (Screens & Widgets)
        │  memanggil aksi & listen state
        ▼
State Management Layer (Providers / ChangeNotifier)
        │  memanggil operasi data
        ▼
Data Layer (Repositories & Models)
        │
        ├──> Supabase Backend (Auth, PostgreSQL + RLS, Storage: workout-photos)
        └──> Device Hardware (sensors_plus Accelerometer, image_picker Kamera/Galeri)
```

### Struktur Folder `lib/`

```text
lib/
├── main.dart                                # Inisialisasi dotenv, Supabase, MultiProvider, & AuthGate
├── core/
│   ├── config/supabase_config.dart          # Konfigurasi SupabaseClient dari .env
│   ├── theme/app_theme.dart                 # Tema Material 3 (#0284C7 & #10B981)
│   └── utils/                               # Konstanta, validator form, formatter, & detektor langkah
├── models/                                  # UserProfileModel, WaterLogModel, WorkoutLogModel, DashboardSummaryModel
├── repositories/                            # AuthRepository, DashboardRepository, WaterRepository, WorkoutRepository
├── providers/                               # AuthProvider, DashboardProvider, WaterProvider, WorkoutProvider
├── screens/
│   ├── auth/login_register_screen.dart
│   ├── dashboard/                           # main_navigation_screen.dart & dashboard_screen.dart
│   ├── water/                               # water_target_screen.dart & water_history_screen.dart
│   ├── workout/                             # start_workout_screen.dart & workout_history_detail_screen.dart
│   └── profile/profile_about_screen.dart
└── widgets/state_views.dart                 # Komponen reusable Loading, Empty, & Error State
```

### Skema Database & Keamanan (Supabase)
Skrip SQL lengkap tersedia di [`docs/supabase_schema.sql`](docs/supabase_schema.sql):
- **`profiles`**: `id` (FK → `auth.users.id`), `full_name`, `daily_water_target_ml` (default `2000`), `daily_step_target` (default `5000`), `created_at` — RLS `auth.uid() = id`.
- **`water_logs`**: `id`, `user_id`, `amount_ml` (`> 0`), `note`, `logged_at` — RLS `auth.uid() = user_id`.
- **`workout_logs`**: `id`, `user_id`, `activity_type`, `duration_seconds` (`> 0`), `steps_count` (`>= 0`), `photo_url`, `note`, `logged_at` — RLS `auth.uid() = user_id`.
- **Storage Bucket `workout-photos`**: menyimpan foto bukti olahraga per folder `<user_id>/` dengan kebijakan RLS pengguna terautentikasi.

---

## Cara Instalasi & Konfigurasi Lokal

### Prasyarat
- Flutter SDK (Dart `>= 3.13.0`)
- Android Studio / Android SDK (untuk menjalankan di emulator atau build APK Android)
- Proyek **Supabase** aktif

### 1. Clone Repositori & Pasang Dependensi
```bash
git clone https://github.com/Gusdwi158/Hydrostep.git
cd Hydrostep
flutter pub get
```

### 2. Siapkan Database & Storage Supabase
1. Buka dashboard proyek Supabase Anda → menu **SQL Editor**.
2. Salin dan jalankan seluruh isi skrip [`docs/supabase_schema.sql`](docs/supabase_schema.sql) untuk membuat tabel `profiles`, `water_logs`, `workout_logs`, bucket `workout-photos`, beserta kebijakan *Row Level Security* (RLS).

### 3. Konfigurasi File `.env`
1. Salin file contoh `.env.example` menjadi `.env` pada root proyek:
   ```bash
   cp .env.example .env
   ```
   *(Di Windows PowerShell: `Copy-Item .env.example .env`)*
2. Buka file `.env` dan isi dengan kredensial proyek Supabase Anda:
   ```env
   SUPABASE_URL=https://your-project-id.supabase.co
   SUPABASE_ANON_KEY=your-supabase-anon-key
   ```
> **Keamanan Kredensial:** File `.env` sudah terdaftar di `.gitignore` (`*.env`) agar API key tidak pernah ter-commit ke repositori GitHub. Jangan menuliskan API key atau password di dalam kode maupun dokumentasi.

### 4. Jalankan Aplikasi, Analisis & Pengujian
```bash
# Jalankan analisis statis
flutter analyze

# Jalankan seluruh unit & widget test
flutter test

# Jalankan di emulator/HP Android yang terhubung
flutter run
```

### 5. Build APK Rilis
```bash
flutter build apk --release
```
File APK rilis akan dihasilkan di:
```text
build/app/outputs/flutter-apk/app-release.apk
```

---

## Unduh APK & GitHub Releases

Pengguna dan dosen penguji dapat mengunduh file APK rilis langsung dari halaman **GitHub Releases**:

- **Halaman Rilis Terbaru:** [https://github.com/Gusdwi158/Hydrostep/releases/latest](https://github.com/Gusdwi158/Hydrostep/releases/latest)
- **Daftar Semua Rilis:** [https://github.com/Gusdwi158/Hydrostep/releases](https://github.com/Gusdwi158/Hydrostep/releases)

### Panduan Pemasangan APK di HP Android
1. Buka tautan **GitHub Releases** di atas melalui browser perangkat Android.
2. Pada bagian **Assets** rilis versi terbaru (misal `v1.0.0`), unduh file `app-release.apk` (atau `HydroStep-v1.0.0.apk`).
3. Buka file APK yang telah diunduh. Jika muncul peringatan keamanan, aktifkan izin **Instal aplikasi tidak dikenal** (*Install unknown apps*) untuk browser/file manager Anda.
4. Ketuk **Instal** (*Install*), lalu buka aplikasi **HydroStep** dan daftar/masuk menggunakan email Anda.

### Catatan Pengunggahan Rilis (Untuk Tim Pengembang)
1. Pastikan file `.env` lokal sudah terisi kredensial Supabase proyek aktif sebelum menjalankan `flutter build apk --release`.
2. Buka menu **Releases → Draft a new release** di [github.com/Gusdwi158/Hydrostep/releases](https://github.com/Gusdwi158/Hydrostep/releases).
3. Buat tag versi `v1.0.0` pada branch `main`, isi judul & catatan rilis, unggah file `build/app/outputs/flutter-apk/app-release.apk`, lalu klik **Publish release**.

---

## Dokumentasi Proyek

- [Product Requirements Document (`docs/PRD.md`)](docs/PRD.md)
- [Arsitektur Sistem (`docs/ARCHITECTURE.md`)](docs/ARCHITECTURE.md)
- [Daftar Tugas Tim (`docs/TASK.md`)](docs/TASK.md)
- [Skema Database & RLS Supabase (`docs/supabase_schema.sql`)](docs/supabase_schema.sql)
- Log Pengembangan AI per Anggota:
  - [`docs/ai-log/2415051090.md`](docs/ai-log/2415051090.md) (Anggota 1 — Ketua)
  - [`docs/ai-log/2415051076.md`](docs/ai-log/2415051076.md) (Anggota 2 — Modul Hidrasi)
  - [`docs/ai-log/2415051046.md`](docs/ai-log/2415051046.md) (Anggota 3 — Modul Olahraga)
