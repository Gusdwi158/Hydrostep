# Product Requirements Document (PRD) — HydroStep

## 1. Ringkasan Produk
* **Nama Aplikasi:** HydroStep
* **Tagline:** *Catat Langkahmu, Jaga Hidrasimu Setiap Hari.*
* **Platform:** Android (Flutter & Dart)
* **Backend & Database:** Supabase (Authentication, PostgreSQL + Row Level Security, Storage)
* **Tim Pengembang:** 3 Orang (Proyek UAS Pemrograman Mobile)
* **Tujuan:** Menyediakan aplikasi mobile ringan yang membantu pengguna memantau asupan air minum harian dan aktivitas olahraga ringan secara terpadu dalam satu alur kerja yang sederhana.

---

## 2. Permasalahan Nyata & Solusi
* **Permasalahan:** Mahasiswa dan pekerja yang sering beraktivitas di depan layar rentan mengalami gaya hidup kurang gerak (*sedentary*) sekaligus sering lupa minum air putih. Aplikasi kesehatan komersial umumnya terlalu kompleks, berbayar, atau memisahkan pencatatan hidrasi dan olahraga di aplikasi yang berbeda.
* **Solusi Utuh:** **HydroStep** menggabungkan pelacak hidrasi harian (target ml air + tombol catat cepat) dan pelacak olahraga ringan (timer + sensor langkah/gerak + foto bukti selesai olahraga) yang terhubung ke akun pribadi di Supabase. Pengguna dapat memantau progres harian di satu *dashboard*, mengelola riwayat, serta mengevaluasi ketercapaian target dari awal hingga tuntas.

---

## 3. Target Pengguna & Peran
* **Pengguna Sasaran:** Mahasiswa dan pekerja usia produktif (18–35 tahun) yang ingin membangun kebiasaan sehat harian secara praktis.
* **Peran Pengguna (Role):** `Authenticated User` — Setiap pengguna memiliki akun sendiri dan hanya dapat melihat, menambah, mengubah, serta menghapus data hidrasi dan olahraganya sendiri (dilindungi kebijakan *Row Level Security* / RLS di Supabase).

---

## 4. Ruang Lingkup (Scope)

### In-Scope (Wajib Ada)
* Autentikasi pengguna (Register, Login, Logout) dengan Supabase Auth.
* *Dashboard* harian yang menampilkan ringkasan progres hidrasi (ml/target) dan ringkasan olahraga hari ini (total durasi/langkah).
* Modul Hidrasi: atur target air harian (ml), tambah cepat (+200ml, +250ml, +500ml, atau input manual), lihat riwayat, filter tanggal, edit, dan hapus log.
* Modul Olahraga: catat sesi olahraga (Jalan Kaki, Lari Santai, Stretching, Bersepeda), penghitung waktu (*timer*), deteksi gerak/langkah menggunakan sensor perangkat (`sensors_plus`), dan unggah foto bukti olahraga (Kamera/Galeri → Supabase Storage).
* Penanganan *state* lengkap: *loading indicator*, tampilan *empty state*, validasi input *form*, dan pesan *error* ramah pengguna saat koneksi terputus.
* Halaman Profil & **About** (memuat informasi aplikasi serta NIM dan Nama lengkap seluruh anggota kelompok).

### Out-of-Scope (Di Luar Cakupan Versi 1.0)
* Integrasi perangkat *smartwatch* (WearOS/Apple Watch).
* Fitur sosial (pertemanan, *leaderboard*, atau *feed* publik).
* Pembayaran/langganan (*in-app purchase*) dan pemetaan rute GPS *real-time* di peta Google Maps.

---

## 5. User Stories & Acceptance Criteria

| ID | User Story | Kriteria Berhasil (Acceptance Criteria) |
| :--- | :--- | :--- |
| **US-01** | Sebagai pengguna baru, saya ingin mendaftar dan masuk menggunakan email serta password, agar data kesehatan saya tersimpan aman di akun pribadi. | Pengguna dapat register, login, dan logout; validasi format email & panjang password minimal 6 karakter berjalan; error gagal login tampil jelas. |
| **US-02** | Sebagai pengguna, saya ingin melihat ringkasan progres minum air dan olahraga hari ini di halaman utama, agar saya langsung tahu sisa target harian saya. | Dashboard menampilkan persentase/progress bar air hari ini, total durasi/langkah olahraga hari ini, serta menangani kondisi data kosong dan *pull-to-refresh*. |
| **US-03** | Sebagai pengguna, saya ingin mengatur target minum air harian saya (dalam ml), agar target sesuai dengan kebutuhan tubuh saya. | Pengguna dapat mengubah target (misal 1500–4000 ml); validasi angka > 0 berjalan; perubahan langsung tersimpan di Supabase dan memperbarui Dashboard. |
| **US-04** | Sebagai pengguna, saya ingin mencatat asupan air minum dengan tombol cepat atau input manual, agar pencatatan tidak merepotkan saat sibuk. | Tombol cepat (+250ml/+500ml) dan form input manual berfungsi; data langsung masuk ke tabel `water_logs`; progress bar langsung terbarui. |
| **US-05** | Sebagai pengguna, saya ingin melihat, memfilter, mengedit, atau menghapus riwayat minum air, agar saya bisa memperbaiki kesalahan pencatatan. | Daftar riwayat tampil urut terbaru; filter berdasarkan tanggal berfungsi; aksi edit dan hapus memperbarui database dan UI tanpa *crash*. |
| **US-06** | Sebagai pengguna, saya ingin memulai sesi olahraga dengan timer, sensor gerak/langkah, dan mengunggah foto bukti, agar aktivitas fisik saya terdokumentasi nyata. | Timer berjalan akurat; sensor `sensors_plus` mendeteksi aktivitas/estimasi langkah; pengguna dapat mengambil foto dari Kamera/Galeri, mengunggahnya ke Supabase Storage, dan menyimpan sesi ke `workout_logs`. |
| **US-07** | Sebagai pengguna, saya ingin melihat daftar riwayat olahraga, memfilter jenis olahraga, dan melihat detail beserta fotonya, agar saya bisa memantau konsistensi gerak saya. | Daftar olahraga tampil dengan thumbnail/info ringkas; filter jenis olahraga berfungsi; halaman detail menampilkan foto, durasi, langkah, dan tombol hapus. |
| **US-08** | Sebagai pengguna/dosen penguji, saya ingin melihat halaman Profil & About, agar dapat melihat info akun serta identitas (NIM & Nama) tim pengembang. | Halaman menampilkan email/nama pengguna aktif, tombol logout, versi aplikasi, serta daftar NIM & Nama lengkap 3 anggota kelompok. |

---

## 6. Daftar Screen Fungsional (7 Screen Aktif)

| No | Nama Screen | Fungsi Utama & Data yang Diolah | Terkait Story |
| :---: | :--- | :--- | :--- |
| 1 | **Login & Register Screen** | Autentikasi akun pengguna (email, password, nama lengkap) ke Supabase Auth + validasi form. | US-01 |
| 2 | **Dashboard Harian Screen** | Menampilkan ringkasan progres air hari ini (`water_logs`), total durasi & langkah olahraga hari ini (`workout_logs`), serta navigasi cepat. | US-02 |
| 3 | **Hidrasi & Target Screen** | Menampilkan visualisasi gelas/progress air, tombol tambah cepat (+200/250/500ml), input manual, dan dialog ubah target harian (`profiles`). | US-03, US-04 |
| 4 | **Riwayat Hidrasi Screen** | Menampilkan daftar log minum harian, filter tanggal, serta fitur edit/hapus log (`water_logs`). | US-05 |
| 5 | **Mulai / Catat Olahraga Screen** | Memilih jenis olahraga, menjalankan timer & sensor gerak (`sensors_plus`), mengambil/memilih foto bukti (Kamera/Galeri), dan menyimpan sesi (`workout_logs`). | US-06 |
| 6 | **Riwayat & Detail Olahraga Screen** | Menampilkan daftar sesi olahraga dengan filter kategori, membuka detail lengkap (durasi, langkah, catatan, foto bukti), serta hapus sesi. | US-07 |
| 7 | **Profil & About Screen** | Menampilkan data profil pengguna, tombol Logout, serta informasi aplikasi beserta NIM dan Nama lengkap 3 anggota kelompok. | US-08 |

---

## 7. Kebutuhan Teknis & Integrasi Perangkat
1. **Arsitektur Kode:** Wajib memisahkan layer **UI (Screen/Widget) → State Management (Provider) → Data Layer (Repository/Service)** secara konsisten di seluruh modul.
2. **Backend Database (Supabase PostgreSQL):**
   * Tabel `profiles`: menyimpan `id` (FK ke `auth.users`), `full_name`, `daily_water_target_ml` (default `2000`), `daily_step_target` (default `5000`).
   * Tabel `water_logs`: menyimpan `id`, `user_id`, `amount_ml`, `note`, `logged_at`.
   * Tabel `workout_logs`: menyimpan `id`, `user_id`, `activity_type`, `duration_seconds`, `steps_count`, `photo_url`, `note`, `logged_at`.
   * **Keamanan (RLS):** Semua tabel wajib mengaktifkan *Row Level Security* dengan kebijakan `auth.uid() = user_id` (dan `auth.uid() = id` untuk `profiles`).
3. **Integrasi Fitur Perangkat:**
   * **Sensor Perangkat (`sensors_plus`):** Menggunakan *Accelerometer* untuk mendeteksi ayunan/gerakan dan menghitung estimasi langkah saat sesi olahraga berlangsung (disediakan juga fallback input/simulasi aman jika diuji di emulator tanpa sensor fisik).
   * **Kamera/Galeri & Image Upload (`image_picker`):** Mengambil foto bukti selesai olahraga dan mengunggahnya ke *bucket* Supabase Storage (`workout-photos`).
4. **Keamanan Kredensial:** `SUPABASE_URL` dan `SUPABASE_ANON_KEY` wajib disimpan di file `.env` (menggunakan `flutter_dotenv`) dan **wajib masuk `.gitignore`** agar tidak bocor di GitHub.

---

## 8. Kebutuhan Non-Fungsional (NFR)
* **Penanganan State:** Setiap layar yang mengambil data dari Supabase wajib menampilkan *loading state* (spinner/shimmer), *empty state* (pesan informatif jika data kosong), dan *error state* (pesan gagal koneksi + tombol *Coba Lagi*).
* **Validasi Form:** Tidak boleh ada input kosong, angka negatif, atau format email salah yang lolos ke database.
* **Desain UI:** Menggunakan Material 3 dengan palet warna segar dan bersih (aksen biru hidrasi `#0284C7` dan hijau aktivitas `#10B981`) agar konsisten di semua *screen*.
* **Kompatibilitas:** Berjalan lancar pada Android Emulator maupun perangkat Android fisik dalam bentuk file APK rilis (`flutter build apk --release`).

---

## 9. Pembagian Modul untuk 3 Anggota
* **Anggota 1 (Ketua):** Setup proyek, Supabase & `.env`, `Login & Register Screen`, `Dashboard Harian Screen`, dan `Profil & About Screen`.
* **Anggota 2:** Modul Hidrasi penuh (`Hidrasi & Target Screen`, `Riwayat Hidrasi Screen`, `WaterProvider`, `WaterRepository`).
* **Anggota 3:** Modul Olahraga penuh (`Mulai / Catat Olahraga Screen` + `sensors_plus` + `image_picker`, `Riwayat & Detail Olahraga Screen`, `WorkoutProvider`, `WorkoutRepository`).