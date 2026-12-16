# Presensi Kuliah dengan Barcode KTM

Aplikasi Android untuk membuat sesi kuliah dan mencatat kehadiran mahasiswa dengan memindai barcode NIM pada KTM. Sistem terdiri dari aplikasi Flutter, Google ML Kit melalui paket `mobile_scanner`, REST API CodeIgniter 4, penyimpanan SQLite di perangkat, dan database MySQL `db_ktm_scanner`.

## Arsitektur sistem

```mermaid
flowchart LR
    D[Dosen] --> A[Android: Flutter]
    A --> S[mobile_scanner + Google ML Kit]
    S --> V[Validasi format NIM]
    V -->|GET mahasiswa/NIM| R[REST API CodeIgniter 4]
    R -->|cari NIM dan profil| M[(MySQL: db_ktm_scanner)]
    M --> R
    R -->|status verifikasi dan profil| A
    A -->|sesi, presensi, perubahan| L[(SQLite lokal)]
    L -->|POST sinkronisasi saat server tersedia| R
    R -->|simpan sesi dan kehadiran| M
```

### Komponen

- **Aplikasi Android (`mobile_ocr`)** mengelola sesi kuliah, pemindaian barcode, input NIM manual, daftar hadir, profil mahasiswa, dan verifikasi kehadiran.
- **Google ML Kit** membaca barcode melalui `mobile_scanner`. Nilai barcode diperlakukan sebagai NIM, lalu divalidasi sebagai 8–15 digit.
- **SQLite lokal** menyimpan sesi, catatan hadir, cache profil, status sinkronisasi, dan antrean perubahan (`sync_mutations`). Data sesi dan daftar hadir tetap dapat dilihat di perangkat.
- **REST API (`api_ocr_scan_ci4`)** menjadi perantara aplikasi dan database. Semua rute `/api` dilindungi header `X-API-KEY`.
- **MySQL (`db_ktm_scanner`)** menyimpan master mahasiswa dan data presensi. Tabel utamanya adalah `mahasiswa`, `presensi_sesi`, `presensi_kehadiran`, `riwayat_scan`, dan `migrations`.

### Alur pemindaian dan sinkronisasi

1. Dosen membuat sesi kuliah. Sesi dicatat di SQLite pada perangkat.
2. Kamera membaca barcode KTM dengan Google ML Kit. Aplikasi menerima isi barcode sebagai NIM dan memeriksa formatnya.
3. Aplikasi meminta `GET /api/mahasiswa/{nim}`. API mencari NIM di tabel `mahasiswa` pada MySQL dan mengembalikan profil. NIM yang tidak terdaftar atau server yang tidak dapat dijangkau tidak dicatat sebagai kehadiran.
4. Jika verifikasi berhasil, aplikasi menyimpan catatan kehadiran di SQLite dan menampilkan konfirmasi. NIM yang sama hanya dicatat sekali dalam satu sesi.
5. Sesi dan catatan yang tertunda dikirim ke `POST /api/presensi/sinkronisasi` saat koneksi tersedia. API menyimpan data ke MySQL dan mengirim status per item; aplikasi menandai perubahan lokal sesuai hasil tersebut.
6. Profil mahasiswa dimuat dari `GET /api/mahasiswa/{nim}`. Daftar sesi dan hadir dibaca dari SQLite agar tetap tersedia di perangkat.

**Catatan mode offline:** sesi dan catatan yang sudah tersimpan tetap dapat dilihat dan perubahan lokal dapat antre untuk sinkronisasi. Pencatatan NIM baru tetap memerlukan koneksi API karena sistem harus memverifikasi keanggotaan mahasiswa di database terlebih dahulu.

## Struktur proyek

```text
mobile_ocr/                         Aplikasi Android Flutter
  lib/core/database/               Skema dan akses SQLite lokal
  lib/models/                      Model data mahasiswa, sesi, dan kehadiran
  lib/repositories/                Operasi data lokal dan verifikasi mahasiswa
  lib/screens/                     UI sesi, scanner, daftar hadir, dan profil
  lib/services/                    Klien REST API dan sinkronisasi
api_ocr_scan_ci4/                   REST API CodeIgniter 4
  app/Controllers/Api/             Endpoint mahasiswa dan presensi
  app/Database/Migrations/         Skema tabel MySQL
  app/Database/Seeds/              Data contoh untuk pengembangan
```

## Endpoint REST API

Semua endpoint berikut memerlukan header `X-API-KEY`.

| Method | Endpoint | Kegunaan |
|---|---|---|
| `GET` | `/api/mahasiswa` | Mengambil daftar mahasiswa. |
| `GET` | `/api/mahasiswa/{nim}` | Memverifikasi NIM dan mengambil profil mahasiswa. |
| `GET` | `/api/log-scan` | Membaca riwayat scan. |
| `POST` | `/api/log-scan` | Mencatat log scan. |
| `GET` | `/api/presensi?session_id={uuid}` | Membaca sesi dan catatan kehadiran dari server. Parameter sesi opsional. |
| `POST` | `/api/presensi/sinkronisasi` | Menyelaraskan sesi, catatan kehadiran, status verifikasi, dan antrean perubahan. |

## Persiapan database dan API

Perlu PHP 8.2+, Composer, dan MySQL/MariaDB. Buat atau pilih database `db_ktm_scanner`, lalu atur koneksi dan `API_KEY` pada `api_ocr_scan_ci4/.env`.

```powershell
cd api_ocr_scan_ci4
composer install
Copy-Item .env.example .env # hanya jika .env belum ada
php spark migrate
php spark db:seed MahasiswaSeeder # opsional, data contoh pengembangan
php spark serve --host 0.0.0.0 --port 8080
```

Jangan jalankan perintah penyalinan `.env.example` jika `.env` sudah berisi kredensial lokal. Dump data mahasiswa tidak disimpan di repository.

## Menjalankan aplikasi Android

Di terminal lain:

```powershell
cd mobile_ocr
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<IP-KOMPUTER>:8080/api --dart-define=API_KEY=<API-KEY>
```

Untuk Android Emulator, alamat komputer biasanya `10.0.2.2`. Untuk HP fisik, gunakan IPv4 komputer yang sedang terhubung ke jaringan Wi-Fi yang sama dengan HP. Jika jaringan berubah, perbarui alamat IP. Izinkan port `8080` pada firewall komputer bila diperlukan. `API-KEY` harus sama dengan nilai `API_KEY` di `.env` backend.

## Pengembangan dan batasan

- Skema MySQL dikelola melalui migration CI4; seeder hanya menyediakan data contoh.
- Penyimpanan SQLite dipakai untuk sesi, daftar hadir, antrean, dan cache lokal.
- Prototipe belum memiliki login dosen atau role management. API key pengembangan dipakai bersama dan belum mengidentifikasi dosen yang melakukan verifikasi.
- Untuk penggunaan publik, tambahkan autentikasi pengguna, HTTPS, kontrol akses, dan audit identitas verifikator.
- Jangan commit `.env`, dump database mahasiswa, spreadsheet mahasiswa, atau screenshot yang memuat data pribadi.
