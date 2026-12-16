# REST API Presensi KTM

Backend CodeIgniter 4 untuk data mahasiswa dan sinkronisasi presensi dari aplikasi Flutter. API mengembalikan JSON dan dapat digunakan oleh klien lain yang memiliki API key.

## Persiapan lokal

Perlu PHP 8.2+, Composer, dan MySQL/MariaDB.

```powershell
composer install
```

Jika belum ada `.env`, salin konfigurasi contoh dengan `Copy-Item .env.example .env`. Isi kredensial database dan `API_KEY`, lalu buat database `db_ktm_scanner`. Untuk database baru, jalankan:

```powershell
php spark migrate
php spark db:seed MahasiswaSeeder
php spark serve --host 0.0.0.0 --port 8080
```

Seeder menambahkan dua data contoh. Untuk data mahasiswa kelompok, impor file roster yang dibagikan secara privat, lalu jalankan migration. Dump roster dan spreadsheet tidak disimpan di repository.

## Autentikasi

Kirim API key pada setiap permintaan:

```http
X-API-KEY: <API_KEY>
```

## Endpoint

| Method | Endpoint | Keterangan |
|---|---|---|
| GET | `/api/mahasiswa` | Mengambil daftar mahasiswa; menerima `updated_since` untuk pembaruan data. |
| GET | `/api/mahasiswa/{nim}` | Mengambil profil mahasiswa berdasarkan NIM. |
| GET | `/api/presensi` | Mengambil seluruh sesi presensi dan catatan server. Bisa difilter dengan `session_id={uuid}`. |
| POST | `/api/presensi/sinkronisasi` | Membuat sesi/catatan, memperbarui data/verifikasi, dan memproses operasi hapus. Hasil dikembalikan per item. |

Operasi perubahan memakai `operation_id` UUID agar permintaan hapus yang diulang aman. NIM diverifikasi terhadap tabel `mahasiswa`; NIM yang tidak terdaftar mendapat status `rejected`. Pasangan `(session_local_id, nim)` harus unik.

Migration ada di `app/Database/Migrations`. Migration terbaru menambahkan kolom profil dan verifikasi yang belum tersedia tanpa menambah ulang kolom yang sudah ada.

## Batasan prototipe

API memakai satu API key bersama. Belum ada akun atau role dosen, sehingga data verifikasi belum mencatat identitas verifikator. Gunakan autentikasi pengguna dan HTTPS sebelum API dibuka ke jaringan publik.
