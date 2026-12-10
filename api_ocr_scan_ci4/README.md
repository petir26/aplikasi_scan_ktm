# KTM Scanner REST API (CodeIgniter 4)

REST API CodeIgniter 4 untuk menyediakan data master mahasiswa dan menerima sinkronisasi presensi offline dari aplikasi Flutter.

## Persiapan

1. Buat database MySQL `db_ktm_scanner`.
2. Sesuaikan kredensial database dan `API_KEY` di `.env`.
3. Jalankan migration dan data contoh:

```bash
php spark migrate
php spark db:seed MahasiswaSeeder
php spark serve --host 0.0.0.0 --port 8080
```

API memakai header `X-API-KEY`. Nilai awal prototipe: `dev-ktm-scanner-key`; ganti sebelum dipakai di luar pengembangan lokal.

## Endpoint

- `GET /api/mahasiswa` — unduh data mahasiswa untuk cache offline; dapat menerima `?updated_since=<ISO-8601-UTC>`.
- `GET /api/mahasiswa/{nim}` — detail mahasiswa (endpoint pemeriksaan online).
- `POST /api/presensi/sinkronisasi` — kirim sesi dan catatan hadir lokal secara batch; setiap catatan diproses idempoten dan mendapat status tersendiri.
- Endpoint lama `POST /api/log-scan` dan `GET /api/log-scan?sesi=...` tetap tersedia untuk kompatibilitas prototipe sebelumnya.

Semua endpoint membutuhkan `X-API-KEY`. Migration membuat tabel master mahasiswa, riwayat lama, sesi presensi tersinkron, dan catatan kehadiran. Seeder memasukkan dua mahasiswa contoh dari PRD.
