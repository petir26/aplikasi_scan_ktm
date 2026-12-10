Presensi Kuliah Offline via Barcode KTM

Aplikasi mobile berbasis Flutter untuk membantu dosen membuat sesi presensi perkuliahan dan mencatat kehadiran mahasiswa melalui pemindaian barcode NIM pada Kartu Tanda Mahasiswa (KTM). Seluruh pencatatan dirancang offline-first menggunakan penyimpanan lokal SQLite dan dapat disinkronkan secara bertahap ke REST API CodeIgniter 4 saat perangkat terhubung ke internet.

Fitur yang Sudah Tersedia

1. Manajemen Sesi Presensi

Pembuatan Sesi Offline: Dosen dapat membuat sesi kuliah dengan mengisi nama mata kuliah/kelas dan waktu mulai otomatis dari perangkat tanpa membutuhkan koneksi internet.
Batasan Satu Sesi Aktif: Hanya satu sesi yang dapat berstatus aktif pada satu waktu agar pencatatan tidak tertukar.
Edit & Hapus Sesi: Mendukung pengubahan nama mata kuliah/kelas serta penghapusan sesi beserta catatan kehadiran di dalamnya dengan dialog konfirmasi yang jelas.
Akhiri & Tinjau Riwayat Sesi: Sesi yang telah diakhiri dikunci dari pemindaian baru, namun daftar kehadirannya tetap dapat dilihat kapan saja.
2. Pemindaian Barcode & Input Manual

Pemindaian Barcode Real-time: Membaca barcode NIM pada KTM menggunakan kamera perangkat (tanpa OCR) disertai kontrol flash.
Validasi NIM Ketat & Pencegahan Duplikat: Menerima input berupa digit angka sepanjang 8–15 karakter dan menolak pencatatan ganda untuk NIM yang sama dalam satu sesi.
Input Manual Cadangan: Menyediakan layar input manual dengan aturan validasi yang sama apabila barcode pada KTM rusak atau sulit terbaca kamera.
Penghitung Kehadiran Langsung: Menampilkan jumlah mahasiswa hadir secara real-time setiap kali catatan berhasil disimpan atau diperbarui.
3. Pengelolaan Daftar Hadir

Edit & Hapus Catatan Kehadiran: Dosen dapat memperbarui NIM maupun waktu scan pada catatan yang sudah tersimpan (termasuk hasil input manual), serta menghapus catatan tertentu dengan konfirmasi.
Informasi Status Lengkap: Menampilkan NIM, nama mahasiswa (jika tersedia di cache lokal), waktu scan sesuai zona waktu perangkat, indikator sumber (scan atau manual), serta status sinkronisasi (pending, synced, atau rejected beserta alasan penolakan server).
4. Penyimpanan Lokal & Sinkronisasi

Database Lokal SQLite: Menyimpan seluruh sesi, catatan kehadiran, dan cache data master mahasiswa secara transaksional sehingga data tetap aman meski aplikasi ditutup atau perangkat dimulai ulang.
Cache Master Mahasiswa: Mengunduh pembaruan data mahasiswa saat online untuk menampilkan nama secara otomatis ketika barcode dipindai dalam kondisi offline.
Sinkronisasi Idempoten ke Server: Mengirimkan data tertunda ke endpoint REST API menggunakan local_id berbasis UUID sehingga pengiriman ulang tidak menimbulkan duplikasi data di server.
Fitur yang Belum Tersedia (Rencana Pengembangan)

Detail Profil Mahasiswa: Halaman rincian profil lengkap mahasiswa (program studi, fakultas, angkatan, dan status akademik) saat item pada daftar hadir dipilih. Saat ini pencatatan berfokus pada konfirmasi kehadiran (NIM dan nama) di dalam sesi aktif.
Struktur Proyek

lib/
├── core/
│   ├── constants/
│   │   └── api_constants.dart
│   ├── database/
│   │   └── local_database.dart
│   └── utils/
│       └── nim_parser.dart
├── models/
│   ├── attendance_record_model.dart
│   ├── mahasiswa_model.dart
│   └── presensi_session_model.dart
├── repositories/
│   └── attendance_repository.dart
├── screens/
│   ├── attendance_list_screen.dart
│   ├── home_session_screen.dart
│   ├── manual_nim_screen.dart
│   └── scanner_screen.dart
├── services/
│   ├── api_service.dart
│   └── attendance_sync_service.dart
└── main.dart
Konfigurasi & Menjalankan Aplikasi

Prasyarat

Flutter SDK (sesuai konfigurasi pada pubspec.yaml)
Perangkat fisik Android/iOS (disarankan untuk menguji pemindaian barcode kamera)
Backend REST API CodeIgniter 4 + MySQL (opsional saat pengujian alur offline)
Langkah Instalasi

Unduh dependensi Flutter

flutter pub get
Sesuaikan alamat API dan API Key Buka file lib/core/constants/api_constants.dart dan atur baseUrl serta header autentikasi X-API-KEY sesuai konfigurasi server lokal atau staging Anda:

static const String baseUrl = 'http://<HOST_IP>:8080/api';
static const String apiKey = '<YOUR_SECRET_API_KEY>';
Jalankan aplikasi

flutter run
Kontrak Endpoint Backend

Aplikasi terhubung ke backend CodeIgniter 4 menggunakan header X-API-KEY pada rute berikut:

GET /api/mahasiswa?updated_since=<ISO-8601-UTC> — Mengunduh data master mahasiswa terbaru ke cache lokal SQLite.
POST /api/presensi/sinkronisasi — Mengirimkan batch sesi dan catatan kehadiran lokal secara idempoten beserta status validasi per catatan (synced / rejected).
GET /api/presensi?sesi_id=<local_id> — Mengambil riwayat sesi dan daftar kehadiran yang telah tersinkron di server.
