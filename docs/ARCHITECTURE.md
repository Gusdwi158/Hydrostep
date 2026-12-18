# Arsitektur Sistem (ARCHITECTURE) — HydroStep

Dokumen ini menjelaskan rancangan arsitektur teknis aplikasi **HydroStep** (*Catat Langkahmu, Jaga Hidrasimu Setiap Hari*) berdasarkan kebutuhan pada [PRD.md](./PRD.md) dan pembagian kerja pada [TASK.md](./TASK.md).

---

## 1. Ringkasan Arsitektur & Stack Teknologi

| Komponen | Teknologi / Pendekatan | Keterangan |
| :--- | :--- | :--- |
| **Platform & Framework** | Flutter & Dart (Target: Android) | Mendukung *debug* di Emulator/HP fisik dan rilis APK (`flutter build apk --release`). |
| **Desain UI** | Material 3 | Palet warna utama: Biru Hidrasi (`#0284C7`) dan Hijau Aktivitas (`#10B981`). |
| **State Management** | `provider` (`ChangeNotifier`) | Memisahkan logika state dari UI dan menjaga sinkronisasi data antar *screen* (mis. ke Dashboard). |
| **Backend & Database** | Supabase (Auth, PostgreSQL, Storage) | Autentikasi email/password, penyimpanan data terstruktur dengan *Row Level Security* (RLS), dan penyimpanan foto bukti olahraga. |
| **Sensor Perangkat** | `sensors_plus` (*Accelerometer*) | Deteksi gerakan/ayunan untuk estimasi jumlah langkah saat sesi olahraga, dengan *fallback* aman untuk emulator. |
| **Media & Kamera** | `image_picker` | Mengambil foto dari Kamera atau Galeri perangkat untuk diunggah ke Supabase Storage. |
| **Konfigurasi Rahasia** | `flutter_dotenv` (`.env`) | Menyimpan `SUPABASE_URL` dan `SUPABASE_ANON_KEY`; file `.env` wajib terdaftar di `.gitignore`. |

---

## 2. Pola Arsitektur Berlapis (*Layered Architecture*)

Sesuai ketentuan teknis pada `PRD.md`, seluruh modul aplikasi wajib mengikuti pemisahan layer **UI → State Management → Data Layer** secara konsisten:

```text
+-------------------------------------------------------------------+
|                        UI Layer (Screens & Widgets)               |
|  - Menampilkan data, form input & validasi, loading/empty/error   |
+---------------------------------+---------------------------------+
                                  | memanggil aksi & listen state
                                  v
+-------------------------------------------------------------------+
|                 State Management Layer (Providers)                |
|  - AuthProvider, WaterProvider, WorkoutProvider (ChangeNotifier)  |
|  - Mengelola state (loading, error, data), sinkronisasi Dashboard |
+---------------------------------+---------------------------------+
                                  | memanggil operasi data
                                  v
+-------------------------------------------------------------------+
|                Data Layer (Repositories & Models)                 |
|  - AuthRepository, WaterRepository, WorkoutRepository             |
|  - CRUD Supabase PostgreSQL, Upload Storage, konversi Model JSON  |
+---------------------------------+---------------------------------+
                                  |
          +-----------------------+-----------------------+
          v                                               v
+------------------------+                     +--------------------+
|   Supabase Backend     |                     |  Device Hardware   |
| - Auth                 |                     | - Accelerometer    |
| - PostgreSQL + RLS     |                     |   (sensors_plus)   |
| - Storage (workout-    |                     | - Camera / Gallery |
|   photos)              |                     |   (image_picker)   |
+------------------------+                     +--------------------+
```

### Tanggung Jawab Tiap Layer
1. **Models (`lib/models/`)**: Mendefinisikan struktur data (`UserProfileModel`, `WaterLogModel`, `WorkoutLogModel`) beserta konversi `fromJson` / `toJson`.
2. **Repositories (`lib/repositories/`)**: Berkomunikasi langsung dengan `SupabaseClient` (Auth, query PostgreSQL, upload ke Storage). Layer ini juga bertugas menerjemahkan *exception* teknis dari Supabase/jaringan menjadi pesan *error* yang ramah pengguna.
3. **Providers (`lib/providers/`)**: Menyimpan state aktif di memori (`isLoading`, `errorMessage`, daftar log, ringkasan harian) dan memanggil `notifyListeners()` agar UI otomatis terbarui saat terjadi perubahan data (termasuk pembaruan otomatis ke Dashboard).
4. **Screens & Widgets (`lib/screens/`, `lib/widgets/`)**: Merender tampilan Material 3, menangani validasi form di sisi klien, menampilkan *loading indicator*, *empty state*, *error state* + tombol *Coba Lagi*, serta berinteraksi dengan sensor dan kamera.

---

## 3. Struktur Direktori Proyek (`lib/`)

Struktur folder dirancang modular per fitur agar 3 anggota tim dapat bekerja secara paralel pada *branch* masing-masing dengan risiko konflik minimal:

```text
lib/
├── main.dart                         # Inisialisasi dotenv, Supabase, MultiProvider, & AuthGate
├── core/
│   ├── theme/                        # Konfigurasi Material 3 (#0284C7 & #10B981)
│   └── utils/                        # Helper validasi form, format tanggal/durasi, pesan error
├── models/
│   ├── profile_model.dart            # Model data profil & target harian
│   ├── water_log_model.dart          # Model log asupan air
│   └── workout_log_model.dart        # Model log sesi olahraga
├── repositories/
│   ├── auth_repository.dart          # Register (+ insert profiles), Login, Logout, cek sesi
│   ├── water_repository.dart         # CRUD water_logs & update daily_water_target_ml
│   └── workout_repository.dart       # CRUD workout_logs & upload foto ke bucket workout-photos
├── providers/
│   ├── auth_provider.dart            # State autentikasi & profil pengguna aktif
│   ├── water_provider.dart           # State target air, progress harian, & riwayat hidrasi
│   └── workout_provider.dart         # State sesi olahraga, timer/sensor, & riwayat olahraga
├── screens/
│   ├── auth/
│   │   └── login_register_screen.dart # Screen 1: Login & Register
│   ├── dashboard/
│   │   ├── main_navigation_screen.dart # Bottom Navigation Bar (4 tab utama)
│   │   └── dashboard_screen.dart     # Screen 2: Dashboard Harian
│   ├── water/
│   │   ├── water_target_screen.dart  # Screen 3: Hidrasi & Target
│   │   └── water_history_screen.dart # Screen 4: Riwayat Hidrasi (filter, edit, hapus)
│   ├── workout/
│   │   ├── start_workout_screen.dart # Screen 5: Mulai / Catat Olahraga (timer, sensor, foto)
│   │   └── workout_history_detail_screen.dart # Screen 6: Riwayat & Detail Olahraga
│   └── profile/
│       └── profile_about_screen.dart # Screen 7: Profil & About (info akun & 3 NIM/Nama tim)
└── widgets/                          # Komponen UI reusable (loading, empty, error state, card)
```

---

## 4. Arsitektur Database & Keamanan (Supabase)

### 4.1 Skema Relasi Database (PostgreSQL)

```text
auth.users (Supabase Auth)
  │
  ├── (1:1, id = auth.users.id) ──> profiles
  ├── (1:N, user_id)            ──> water_logs
  └── (1:N, user_id)            ──> workout_logs
```

#### Detail Tabel
1. **`profiles`**
   - `id` (`uuid`, Primary Key, Foreign Key → `auth.users.id`)
   - `full_name` (`text`)
   - `daily_water_target_ml` (`int`, default `2000`)
   - `daily_step_target` (`int`, default `5000`)
   - *Catatan:* Baris `profiles` dibuat saat proses registrasi pengguna baru (`T02`).

2. **`water_logs`**
   - `id` (`uuid` / `int8`, Primary Key)
   - `user_id` (`uuid`, Foreign Key → `auth.users.id`)
   - `amount_ml` (`int`, > 0)
   - `note` (`text`, opsional)
   - `logged_at` (`timestamptz`)

3. **`workout_logs`**
   - `id` (`uuid` / `int8`, Primary Key)
   - `user_id` (`uuid`, Foreign Key → `auth.users.id`)
   - `activity_type` (`text`: Jalan Kaki, Lari Santai, Stretching, Bersepeda)
   - `duration_seconds` (`int`, > 0)
   - `steps_count` (`int`, >= 0)
   - `photo_url` (`text`, URL dari Supabase Storage, opsional/dari bukti foto)
   - `note` (`text`, opsional)
   - `logged_at` (`timestamptz`)

### 4.2 Supabase Storage
- **Bucket:** `workout-photos`
- Digunakan untuk menyimpan file gambar bukti olahraga yang diambil melalui `image_picker`.
- Setelah unggahan berhasil, `WorkoutRepository` mengambil URL gambar (`photo_url`) dan menyimpannya ke kolom `photo_url` pada tabel `workout_logs`.

### 4.3 Keamanan Data (*Row Level Security* / RLS)
- Peran tunggal: `Authenticated User`.
- Seluruh tabel wajib mengaktifkan RLS agar pengguna hanya bisa membaca, menambah, mengubah, dan menghapus datanya sendiri:
  - Tabel `profiles`: `auth.uid() = id`
  - Tabel `water_logs`: `auth.uid() = user_id`
  - Tabel `workout_logs`: `auth.uid() = user_id`
  - Bucket `workout-photos`: akses unggah/baca/hapus dibatasi untuk pengguna terautentikasi sesuai kepemilikan path/objek.

---

## 5. Arsitektur Navigasi & Alur Screen (7 Screen Aktif)

```text
[App Start]
     │
     ▼
[AuthGate] ──(Belum Login)──> [1. Login & Register Screen]
     │                                    │
  (Sudah Login / Sukses Auth) <-----------+
     │
     ▼
[Main Navigation (BottomNavigationBar)]
  ├── Tab 1: [2. Dashboard Harian Screen] (Ringkasan Air & Olahraga Hari Ini)
  ├── Tab 2: [3. Hidrasi & Target Screen] ──> [4. Riwayat Hidrasi Screen]
  ├── Tab 3: [5. Mulai / Catat Olahraga Screen] ──> [6. Riwayat & Detail Olahraga Screen]
  └── Tab 4: [7. Profil & About Screen] (Logout ──> kembali ke Login & Register)
```

### Sinkronisasi Data ke Dashboard
- `DashboardScreen` membaca ringkasan progres harian dari `WaterProvider` (total ml air hari ini vs `daily_water_target_ml`) dan `WorkoutProvider` (total durasi & langkah hari ini).
- Setiap aksi tambah, edit, atau hapus pada modul Hidrasi maupun Olahraga langsung memperbarui state di masing-masing Provider sehingga angka di Dashboard ikut terbarui tanpa perlu *restart* aplikasi (`T09`), serta tetap mendukung *pull-to-refresh*.

---

## 6. Integrasi Perangkat & Penanganan State

### 6.1 Sensor Gerak (`sensors_plus`)
- Saat sesi olahraga dimulai pada `Mulai / Catat Olahraga Screen`, aplikasi berlangganan (*stream*) data **Accelerometer** dari `sensors_plus`.
- Perubahan magnitudo percepatan digunakan untuk mendeteksi ayunan/gerakan dan mengestimasi penambahan langkah secara *real-time* selama timer berjalan (tidak dalam kondisi *pause*/*stop*).
- **Fallback Emulator:** Jika perangkat/emulator tidak memiliki sensor fisik atau aliran sensor tidak menghasilkan gerak saat pengujian, aplikasi menyediakan mekanisme *fallback* aman (misalnya input/simulasi langkah) agar pengujian fungsional tetap berjalan tanpa *crash*.

### 6.2 Kamera/Galeri & Upload (`image_picker` → Supabase Storage)
1. Pengguna memilih sumber foto (Kamera atau Galeri).
2. Aplikasi menampilkan *preview* foto sebelum sesi disimpan.
3. Saat tombol Simpan ditekan (dengan validasi `duration_seconds > 0`), UI menampilkan *loading indicator*, `WorkoutRepository` mengunggah foto ke bucket `workout-photos`, mendapatkan `photo_url`, lalu menyimpan record lengkap ke `workout_logs`.

### 6.3 Standar Penanganan State & Validasi (NFR)
Setiap layar yang berinteraksi dengan Supabase wajib menangani 4 kondisi berikut secara konsisten:
1. **Loading State:** Menampilkan *spinner* atau *shimmer* saat mengambil data, autentikasi, atau mengunggah foto.
2. **Empty State:** Menampilkan pesan informatif jika riwayat hidrasi, riwayat olahraga, atau ringkasan hari ini masih kosong.
3. **Error State:** Menampilkan pesan yang jelas saat koneksi terputus atau permintaan gagal, disertai tombol **Coba Lagi**.
4. **Form Validation:** Memblokir email tidak valid, password < 6 karakter, field wajib kosong, serta angka negatif atau `<= 0` (target air, jumlah minum, durasi olahraga) sebelum dikirim ke database.

---

## 7. Keamanan Kredensial & Alur Kolaborasi Tim

### 7.1 Manajemen Kredensial
- `SUPABASE_URL` dan `SUPABASE_ANON_KEY` disimpan di file `.env` pada root proyek Flutter dan dimuat menggunakan `flutter_dotenv`.
- File `.env` wajib masuk ke `.gitignore` dan **tidak boleh** di-commit ke GitHub maupun dicatat dalam `docs/ai-log/<NIM>.md`.

### 7.2 Pembagian Kepemilikan Modul & Alur Git
1. **Fase 1 — Fondasi & Autentikasi (`T01`–`T05`, Anggota 1 / Ketua):** Menyiapkan proyek, `.env`, skema Supabase + RLS, `AuthRepository`, `AuthProvider`, `Login & Register Screen`, `BottomNavigationBar`, `Dashboard Harian Screen`, dan `Profil & About Screen`. Fase ini diselesaikan terlebih dahulu agar Anggota 2 dan 3 dapat melakukan `git pull` sebagai basis kerja.
2. **Fase 2 — Modul Hidrasi (`T06`–`T09`, Anggota 2):** Mengembangkan `WaterLogModel`, `WaterRepository`, `WaterProvider`, `Hidrasi & Target Screen`, `Riwayat Hidrasi Screen`, dan sinkronisasi ke Dashboard.
3. **Fase 3 — Modul Olahraga (`T10`–`T13`, Anggota 3):** Mengembangkan `WorkoutLogModel`, `WorkoutRepository`, `WorkoutProvider`, `Mulai / Catat Olahraga Screen` (`sensors_plus` + `image_picker`), dan `Riwayat & Detail Olahraga Screen`.
4. **Fase 4 — Integrasi, Uji Negatif & Rilis (`T14`–`T15`, Bersama):** *Merge* seluruh branch ke `main`, pengujian kasus negatif (form kosong, email salah, internet mati), audit `docs/ai-log/<NIM>.md`, dan build APK rilis (`flutter build apk --release`).
