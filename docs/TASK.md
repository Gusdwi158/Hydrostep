# Daftar Tugas (TASKS) — HydroStep

Dokumen ini memecah kebutuhan dari `docs/PRD.md` menjadi task kecil ber-ID (`T01`–`T15`) untuk 3 anggota kelompok. Setiap anggota wajib mengerjakan task sesuai penanggung jawab, melakukan *commit* menggunakan akun GitHub pribadi dengan menyebut ID task (misal: `T04: Tambah fitur log minum air`), dan mencatatnya di `docs/ai-log/<NIM>.md`.

## Daftar Anggota Kelompok
* **Anggota 1 (Ketua):** `[Isi Nama & NIM Anggota 1]` — GitHub: `@[username1]`
* **Anggota 2:** `[Isi Nama & NIM Anggota 2]` — GitHub: `@[username2]`
* **Anggota 3:** `[Isi Nama & NIM Anggota 3]` — GitHub: `@[username3]`

---

## Fase 1: Fondasi Proyek & Autentikasi (Anggota 1 — Ketua)
*(Wajib selesai lebih dulu agar Anggota 2 & 3 dapat melakukan `git pull` dan langsung membangun modul masing-masing)*

| ID | Nama Task | Penanggung Jawab | Kriteria Uji (Acceptance Criteria) | Status |
| :--- | :--- | :--- | :--- | :---: |
| **T01** | **Setup Proyek Flutter, Struktur Folder & Supabase** | Anggota 1 (Ketua) | Proyek Flutter berjalan di emulator/HP; struktur folder (`screens/`, `providers/`, `repositories/`, `models/`) terbuat; `flutter_dotenv` terpasang, `.env` masuk `.gitignore`, koneksi Supabase berhasil; tabel `profiles`, `water_logs`, `workout_logs`, bucket `workout-photos`, dan kebijakan RLS aktif di Supabase. | `[x]` |
| **T02** | **Model, Repository & Provider Autentikasi (`Auth`)** | Anggota 1 (Ketua) | `AuthRepository` dan `AuthProvider` mendukung Register (sekaligus membuat baris di tabel `profiles`), Login, Logout, dan cek sesi aktif; error dari Supabase diubah menjadi pesan ramah pengguna. | `[ ]` |
| **T03** | **Login & Register Screen + Validasi Form** | Anggota 1 (Ketua) | Pengguna bisa daftar & masuk; validasi email, password min. 6 karakter, dan field kosong berjalan; tombol menampilkan *loading indicator* saat proses auth; sukses login langsung mengarah ke Dashboard. | `[ ]` |
| **T04** | **Navigasi Utama (BottomNav) & Dashboard Harian Screen** | Anggota 1 (Ketua) | *Bottom Navigation Bar* menghubungkan Dashboard, Hidrasi, Olahraga, dan Profil; Dashboard menampilkan ringkasan progress air hari ini (ml/target) & total durasi/langkah olahraga hari ini; mendukung *pull-to-refresh*, *loading state*, dan *empty state*. | `[ ]` |
| **T05** | **Profil & About Screen** | Anggota 1 (Ketua) | Menampilkan nama & email pengguna aktif, tombol Logout yang berfungsi, informasi versi aplikasi **HydroStep**, serta daftar **NIM & Nama lengkap seluruh 3 anggota kelompok**. | `[ ]` |

---

## Fase 2: Modul Hidrasi — *MinumYuk* (Anggota 2)

| ID | Nama Task | Penanggung Jawab | Kriteria Uji (Acceptance Criteria) | Status |
| :--- | :--- | :--- | :--- | :---: |
| **T06** | **Model, Repository & Provider Hidrasi (`Water`)** | Anggota 2 | `WaterLogModel`, `WaterRepository`, dan `WaterProvider` mampu melakukan CRUD ke tabel `water_logs` serta membaca/memperbarui `daily_water_target_ml` di tabel `profiles` sesuai `user_id` aktif. | `[ ]` |
| **T07** | **Hidrasi & Target Screen (Tambah Cepat & Target)** | Anggota 2 | Menampilkan progress bar/visualisasi air hari ini; tombol cepat (+200ml, +250ml, +500ml) dan input manual berfungsi dengan validasi angka > 0; dialog ubah target harian tersimpan ke Supabase dan langsung memperbarui UI. | `[ ]` |
| **T08** | **Riwayat Hidrasi Screen (Filter, Edit & Hapus)** | Anggota 2 | Menampilkan daftar `water_logs` urut terbaru; fitur filter berdasarkan tanggal berjalan; pengguna bisa mengedit jumlah/catatan dan menghapus log dengan konfirmasi dialog; tersedia *loading*, *empty*, dan *error state*. | `[ ]` |
| **T09** | **Integrasi Sinkronisasi Hidrasi ke Dashboard** | Anggota 2 | Setiap penambahan, edit, atau penghapusan log minum air langsung memperbarui angka ringkasan hidrasi di Dashboard tanpa perlu *restart* aplikasi. | `[ ]` |

---

## Fase 3: Modul Olahraga — *GerakYuk* (Anggota 3)

| ID | Nama Task | Penanggung Jawab | Kriteria Uji (Acceptance Criteria) | Status |
| :--- | :--- | :--- | :--- | :---: |
| **T10** | **Model, Repository & Provider Olahraga (`Workout`)** | Anggota 3 | `WorkoutLogModel`, `WorkoutRepository`, dan `WorkoutProvider` mampu melakukan CRUD ke tabel `workout_logs` dan mengunggah gambar ke bucket Supabase Storage `workout-photos` lalu mengembalikan `photo_url`. | `[ ]` |
| **T11** | **Mulai / Catat Olahraga Screen (Timer & Sensor `sensors_plus`)** | Anggota 3 | Pengguna dapat memilih jenis olahraga (Jalan Kaki, Lari Santai, Stretching, Bersepeda), menjalankan/pause/stop timer, dan menghitung estimasi langkah menggunakan *Accelerometer* (`sensors_plus`) lengkap dengan fallback aman untuk emulator. | `[ ]` |
| **T12** | **Fitur Kamera/Galeri & Simpan Sesi Olahraga** | Anggota 3 | Pengguna dapat mengambil foto bukti dari Kamera atau Galeri (`image_picker`), melihat preview foto, mengisi catatan, lalu menyimpan sesi beserta `photo_url` ke Supabase; validasi durasi > 0 berjalan dan *loading state* tampil saat upload. | `[ ]` |
| **T13** | **Riwayat & Detail Olahraga Screen (Filter & Hapus)** | Anggota 3 | Menampilkan daftar sesi olahraga dengan filter jenis olahraga; halaman Detail menampilkan foto bukti, durasi, jumlah langkah, tanggal, catatan, serta tombol hapus; menangani *loading*, *empty*, dan *error state*. | `[ ]` |

---

## Fase 4: Integrasi, Pengujian & Rilis (Bersama)

| ID | Nama Task | Penanggung Jawab | Kriteria Uji (Acceptance Criteria) | Status |
| :--- | :--- | :--- | :--- | :---: |
| **T14** | **Merge Branch, Uji Kasus Negatif & Audit `ai-log`** | Semua Anggota | Semua branch ter-merge rapi ke `main` tanpa konflik; uji kasus negatif (form kosong, email salah, internet mati) ditangani tanpa *crash*; seluruh `docs/ai-log/<NIM>.md` terisi rapi tanpa API key/password. | `[ ]` |
| **T15** | **Build APK Rilis, GitHub Releases & Dokumentasi Akhir** | Anggota 1 (Ketua) + Tim | `flutter build apk --release` berhasil dan APK terpasang lancar di HP Android; APK diunggah ke GitHub Releases; `README.md`, PDF Form 1–6, dan video demo (maks. 5–6 menit) siap dikumpulkan. | `[ ]` |

---

## Aturan Pengerjaan (Alur Worksheet 11b)
1. Kerjakan **1 task per sesi** bersama AI (jangan *one-shot* seluruh modul sekaligus).
2. Setelah kode selesai, **uji langsung di HP/Emulator** dan pastikan paham alur UI → Provider → Repository.
3. Pastikan catatan task sudah ditambahkan ke `docs/ai-log/<NIM>.md` sebelum melakukan `git commit` dan `git push`.