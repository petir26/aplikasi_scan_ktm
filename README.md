# Presensi Kuliah dengan Barcode KTM

Aplikasi Android untuk membuat sesi kuliah dan mencatat kehadiran dari barcode NIM pada KTM. Scanner Android memakai Google ML Kit melalui `mobile_scanner`. Sebelum catatan dibuat, aplikasi memvalidasi format NIM lalu meminta API memeriksa NIM pada database mahasiswa. NIM yang tidak ditemukan atau tidak dapat diverifikasi tidak disimpan sebagai kehadiran. Catatan yang lolos pemeriksaan disimpan di SQLite, lalu disinkronkan ke REST API CodeIgniter 4.

## Fitur

- Membuat, mengubah, melihat, dan menghapus sesi presensi.
- Memindai barcode KTM atau memasukkan NIM secara manual.
- Menolak NIM yang formatnya salah atau tidak terdaftar di database dan mencegah presensi ganda dalam satu sesi.
- Menampilkan profil mahasiswa dari MySQL melalui API.
- Memverifikasi kehadiran serta menyinkronkan presensi dan perubahan sesi/catatan.
- Menyimpan sesi dan perubahan lokal sampai server dapat dijangkau. Pencatatan NIM baru tetap memerlukan koneksi API untuk pemeriksaan database.

## Menjalankan backend

Perlu PHP 8.2+, Composer, dan MySQL/MariaDB. Buat database `db_ktm_scanner`, lalu dari terminal PowerShell:

```powershell
cd api_ocr_scan_ci4
composer install
Copy-Item .env.example .env # jalankan hanya jika .env belum ada
php spark migrate
php spark db:seed MahasiswaSeeder
php spark serve --host 0.0.0.0 --port 8080
```

Atur kredensial database dan `API_KEY` di `.env` sebelum menjalankan API. Untuk database roster kelompok, gunakan dump lokal yang dibagikan secara privat; file data mahasiswa tidak disimpan dalam repository. Migration menambahkan kolom yang dibutuhkan pada database yang sudah ada.

## Menjalankan aplikasi Android

Di terminal lain:

```powershell
cd mobile_ocr
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api --dart-define=API_KEY=dev-ktm-scanner-key
```

Alamat `10.0.2.2` digunakan Android Emulator. Untuk HP fisik, ganti dengan alamat IPv4 komputer, misalnya `http://192.168.1.10:8080/api`; HP dan komputer harus berada di jaringan yang sama. Jalankan backend dengan `--host 0.0.0.0` dan izinkan port 8080 di firewall komputer.

## REST API

Semua rute memakai header `X-API-KEY`.

| Method | Endpoint | Kegunaan |
|---|---|---|
| GET | `/api/mahasiswa` | Mengambil data mahasiswa untuk cache lokal. |
| GET | `/api/mahasiswa/{nim}` | Mengambil profil mahasiswa. |
| GET | `/api/presensi?session_id={uuid}` | Membaca sesi dan catatan yang sudah tersimpan di server. Parameter sesi bersifat opsional. |
| POST | `/api/presensi/sinkronisasi` | Membuat/menyelaraskan sesi, catatan, verifikasi, dan antrean perubahan. |

Skema MySQL ada di migrations CI4. Seeder hanya berisi contoh untuk pengembangan. Jangan commit `.env`, dump database roster, spreadsheet mahasiswa, atau screenshot diagnostik.

## Batasan prototipe

Aplikasi belum memiliki login dosen atau role management. API memakai satu API key bersama, sehingga catatan verifikasi belum mengidentifikasi dosen yang melakukan verifikasi. Penggunaan di luar jaringan lokal memerlukan autentikasi pengguna dan HTTPS.
