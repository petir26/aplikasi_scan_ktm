# Product Requirements Document (PRD)

**Nama Proyek:** Presensi Kuliah Offline via Barcode KTM  
**Platform:** Flutter (Android/iOS), CodeIgniter 4 REST API, MySQL  
**Versi:** 2.2
**Status:** Prototipe untuk diuji dan didemonstrasikan

---

## 1. Ringkasan

Aplikasi digunakan dosen untuk membuat sesi presensi perkuliahan dan mencatat mahasiswa yang hadir dengan memindai barcode pada KTM. Isi barcode adalah NIM. Pemindaian dan penyimpanan presensi harus tetap berfungsi tanpa koneksi internet.

Data sesi dan hasil scan disimpan terlebih dahulu pada database lokal di ponsel. Saat jaringan tersedia, data dapat disinkronkan ke API CodeIgniter 4 dan MySQL. Dosen dapat membuka profil mahasiswa dari daftar hadir dan memeriksa status kehadiran secara eksplisit.

## 2. Tujuan dan Batasan

### Tujuan

- Dosen dapat membuat sesi presensi untuk kuliah yang sedang berlangsung.
- Dosen dapat memindai barcode KTM untuk membaca NIM tanpa OCR.
- Setiap mahasiswa yang berhasil dipindai tercatat pada sesi yang aktif.
- Pencatatan berjalan offline dan tersimpan setelah aplikasi ditutup atau perangkat dimulai ulang.
- Data dapat disinkronkan ke server ketika koneksi tersedia.

### Di luar cakupan prototipe

- Desain visual final, animasi, dashboard analitik, dan kustomisasi tema.
- Login, role management, tanda tangan digital, dan pencegahan kecurangan tingkat lanjut.
- Pengiriman presensi ke sistem akademik eksternal.

## 3. Pengguna dan Alur Utama

**Pengguna utama:** dosen yang mengoperasikan ponsel untuk mencatat kehadiran kelas.

1. Dosen membuka aplikasi dan membuat sesi presensi dengan mengisi nama mata kuliah/kelas. Waktu mulai dibuat otomatis dari perangkat.
2. Aplikasi menyimpan sesi ke database lokal dan membuka scanner.
3. Dosen mengarahkan kamera ke barcode KTM mahasiswa.
4. Aplikasi membaca nilai barcode sebagai teks NIM dan memvalidasi bahwa isinya 8–15 digit.
5. Aplikasi menyimpan NIM dan waktu scan ke sesi lokal yang aktif. Jika data mahasiswa tersedia di cache, nama mahasiswa turut ditampilkan.
6. Aplikasi menunjukkan jumlah mahasiswa yang sudah tercatat. Scan NIM yang sama pada sesi yang sama tidak membuat catatan kedua.
7. Dosen mengetuk kartu mahasiswa untuk melihat profil dari database, lalu memilih **Verifikasi kehadiran** setelah memastikan identitas dan kehadirannya.
8. Status verifikasi dan waktunya disimpan lokal. Perubahan dikirim ke server saat sinkronisasi tersedia.
9. Dosen dapat mengakhiri sesi atau membuka kembali daftar hadir.

## 4. Perilaku Offline dan Sinkronisasi

- Pembuatan sesi, pemindaian, validasi format NIM, daftar kehadiran, dan perhitungan jumlah hadir tidak membutuhkan internet.
- Sesi dan scan disimpan pada database lokal SQLite menggunakan transaksi agar tidak hilang ketika aplikasi ditutup.
- Setiap catatan lokal memiliki ID unik, waktu scan, dan status sinkronisasi (`pending`, `synced`, atau `rejected`).
- Setiap catatan juga memiliki status verifikasi dosen (`belum diverifikasi` atau `terverifikasi`) dan waktu verifikasi. Status ini tetap dapat diperbarui offline dan disinkronkan kemudian.
- Sebelum kelas, data master mahasiswa dapat diunduh ke cache lokal saat jaringan tersedia. Cache digunakan untuk menampilkan nama setelah scan.
- Jika NIM belum ada di cache, aplikasi tetap menyimpan NIM sebagai kehadiran lokal dan menandainya belum diverifikasi. Data tidak dibuang karena koneksi atau lookup gagal.
- Saat online, aplikasi mengirim sesi dan catatan yang masih `pending` ke API. Sinkronisasi dapat dimulai dari tombol **Sinkronkan**; pemicu otomatis saat koneksi pulih dapat ditambahkan setelah prototipe.
- API memproses setiap catatan secara idempoten berdasarkan ID unik lokal agar pengiriman ulang tidak membuat kehadiran ganda.
- Server mengembalikan hasil per catatan. Data yang diterima menjadi `synced`; NIM yang tidak terdaftar ditandai `rejected` dengan pesan alasan dan tetap tersimpan di perangkat untuk ditinjau.
- Waktu scan disimpan sebagai timestamp ISO 8601 UTC; tampilan lokal mengikuti zona waktu perangkat.

## 5. Aturan Bisnis

- Hanya satu sesi presensi dapat berstatus aktif pada satu waktu.
- Scanner hanya menerima hasil barcode yang seluruh nilainya berupa digit dengan panjang 8–15 karakter. Tidak ada OCR, koreksi huruf, atau ekstraksi angka dari teks lain.
- Setelah satu barcode valid dibaca, scanner memberi umpan balik dan tidak memproses hasil yang sama berulang kali selama transisi UI.
- NIM unik untuk satu sesi: scan ulang menampilkan pesan **Sudah tercatat**, tanpa menambah jumlah hadir.
- NIM boleh hadir pada sesi kuliah yang berbeda.
- Barcode dengan isi kosong, bukan angka, atau di luar panjang yang ditentukan menampilkan pesan sederhana dan tidak disimpan sebagai kehadiran.
- Kegagalan jaringan/API tidak membatalkan scan lokal dan tidak menghalangi sesi offline.
- Sesi yang sudah diakhiri tetap dapat dilihat; pemindaian baru hanya diperbolehkan pada sesi aktif.

## 6. UI Prototipe Sederhana

### A. Beranda / Sesi

- Input nama mata kuliah atau kelas.
- Tombol **Buat Presensi**.
- Daftar sesi sebelumnya dengan waktu dan status sinkronisasi.
- Tombol untuk melanjutkan atau melihat sesi.

### B. Scanner

- Preview kamera belakang dengan bingkai sederhana untuk barcode.
- Tombol flash.
- Nama sesi aktif dan angka **Hadir: n**.
- Pesan hasil scan: NIM/nama, **Berhasil dicatat**, atau **Sudah tercatat**.
- Tombol **Lihat Daftar Hadir** dan **Akhiri Presensi**.

### C. Daftar Hadir

- Daftar nama jika tersedia, NIM sebagai identitas utama, serta waktu scan.
- Mengetuk kartu membuka detail mahasiswa dari database: NIM, nama, prodi, fakultas, angkatan, status, tempat lahir, dan tanggal lahir jika tersedia.
- Tombol **Verifikasi kehadiran** tersedia pada setiap catatan. Dosen dapat mengonfirmasi atau membatalkan konfirmasi; daftar menampilkan status serta waktu verifikasi.
- Status sinkronisasi dan alasan penolakan server.
- Tombol **Sinkronkan**.

UI menggunakan komponen standar Flutter, tanpa desain final. Profil mahasiswa bukan tujuan utama scan; hasil utama yang dikonfirmasi adalah catatan kehadiran di sesi aktif.

## 7. Arsitektur dan Teknologi

### Aplikasi Flutter (`mobile_ocr/`)

- `mobile_scanner`: pembacaan barcode real-time dari kamera.
- `sqflite` atau SQLite sejenis: penyimpanan sesi, cache mahasiswa, dan catatan kehadiran secara lokal.
- `connectivity_plus` (opsional pada prototipe): mendeteksi ketersediaan jaringan untuk menawarkan sinkronisasi.
- `http`: komunikasi dengan REST API ketika online.
- Scanner menyerahkan NIM valid ke repository lokal. UI tidak menunggu API untuk menyimpan scan.

Struktur yang disarankan:

```text
lib/
├── core/
│   ├── constants/api_constants.dart
│   └── database/local_database.dart
├── models/
│   ├── mahasiswa_model.dart
│   ├── presensi_session_model.dart
│   └── attendance_record_model.dart
├── repositories/
│   ├── attendance_repository.dart
│   └── mahasiswa_repository.dart
├── services/
│   ├── api_service.dart
│   └── barcode_scanner_service.dart
├── screens/
│   ├── home_session_screen.dart
│   ├── scanner_screen.dart
│   └── attendance_list_screen.dart
└── main.dart
```

### Backend CodeIgniter 4 (`api_ocr_scan_ci4/`)

- REST API untuk menyediakan/sinkronisasi data master mahasiswa dan menerima presensi offline.
- Validasi payload, autentikasi API key, dan respons hasil sinkronisasi per catatan.
- Endpoint online tidak menjadi prasyarat untuk mencatat kehadiran saat kelas.

### Database

- MySQL menyimpan master `mahasiswa`, sesi presensi tersinkron, dan catatan kehadiran di server.
- SQLite di ponsel menyimpan sesi dan scan yang menjadi sumber data saat offline.

## 8. Model Data Minimum

### Master mahasiswa (MySQL dan cache lokal)

- `nim` — string digit, primary key.
- `nama_lengkap`, `prodi`, `fakultas`, `angkatan`, `status`.
- `updated_at` untuk menentukan pembaruan cache.

### Sesi presensi (lokal dan server)

- `local_id` — UUID yang dibuat perangkat.
- `nama_kelas` — nama mata kuliah/kelas.
- `waktu_mulai`, `waktu_selesai`.
- `sync_status` — `pending` atau `synced`.

### Catatan kehadiran (lokal dan server)

- `local_id` — UUID unik untuk idempotensi sinkronisasi.
- `session_local_id` — sesi asal.
- `nim` — nilai dari barcode KTM.
- `waktu_scan` — timestamp ISO 8601 UTC.
- `sync_status` — `pending`, `synced`, atau `rejected`.
- `error_message` — opsional, alasan penolakan server.
- `is_verified` — status konfirmasi kehadiran oleh dosen.
- `verified_at` — waktu konfirmasi dalam UTC, opsional.

Buat constraint unik pada pasangan `(session_local_id, nim)` agar satu mahasiswa hanya tercatat sekali per sesi.

## 9. Kontrak REST API

**Base URL:** `http://<HOST_IP>:8080/api`  
**Header:** `X-API-KEY: <YOUR_SECRET_API_KEY>`

### A. Unduh/perbarui data master mahasiswa

`GET /mahasiswa?updated_since=<ISO-8601-UTC>`

Respons memuat daftar data mahasiswa yang baru atau berubah sejak timestamp tersebut. Untuk unduhan awal, `updated_since` boleh tidak dikirim. Endpoint detail `GET /mahasiswa/{nim}` dapat dipertahankan untuk pemeriksaan online, tetapi tidak dipakai sebagai syarat pencatatan scan offline.

### B. Sinkronkan sesi dan kehadiran lokal

`POST /presensi/sinkronisasi`

Contoh request:

```json
{
  "sessions": [
    {
      "local_id": "a7c8d6a0-1a23-4aa7-9b35-52a5e830d330",
      "nama_kelas": "Pemrograman Mobile A",
      "waktu_mulai": "2026-12-10T08:00:00Z",
      "waktu_selesai": null,
      "records": [
        {
          "local_id": "b763dc43-5c4d-43ea-a700-ea8628b20ddd",
          "nim": "2411016210011",
          "waktu_scan": "2026-12-10T08:12:31Z"
        }
      ]
    }
  ]
}
```

API mengembalikan status per catatan (`synced` atau `rejected`) dan bersifat idempoten untuk `local_id` yang pernah diterima.
Setiap catatan dapat menyertakan `is_verified` dan `verified_at`; server menyimpan perubahan tersebut saat sinkronisasi.

`GET /mahasiswa/{nim}` mengembalikan profil mahasiswa untuk halaman detail daftar hadir.

### C. Baca data presensi server

`GET /presensi` mengambil sesi dan catatan yang telah diterima server. Parameter opsional `session_id=<uuid>` membatasi hasil ke satu sesi. Aplikasi tetap membaca daftar utamanya dari SQLite agar sesi lokal dan data offline tersedia.

### D. Perubahan sesi dan catatan

`POST /presensi/sinkronisasi` juga dapat menerima `mutations`, yaitu antrean operasi `update_session`, `delete_session`, dan `delete_attendance`. Setiap operasi membawa `operation_id`, `entity_type`, `entity_local_id`, `session_local_id`, serta `payload`. Respons mengembalikan hasil per `operation_id`; aplikasi menghapus operasi lokal hanya setelah server membalas `synced`. Perubahan NIM/waktu dan verifikasi dikirim sebagai data catatan.

## 10. Kebutuhan Fungsional dan Penerimaan

| ID | Kebutuhan | Kriteria penerimaan | Prioritas |
|---|---|---|---|
| FR-01 | Buat sesi kuliah | Sesi baru dapat dibuat tanpa internet dan langsung menjadi sesi aktif. | Must-have |
| FR-02 | Scan barcode KTM | Barcode berisi NIM digit dibaca melalui kamera; tidak ada OCR. | Must-have |
| FR-03 | Catat hadir lokal | NIM dan waktu scan tersimpan lokal sebelum API dipanggil. | Must-have |
| FR-04 | Cegah duplikat | Scan NIM sama dua kali pada sesi yang sama hanya membuat satu catatan. | Must-have |
| FR-05 | Tampilkan progres | Jumlah hadir dan daftar scan berubah segera setelah scan berhasil. | Must-have |
| FR-06 | Tetap bekerja offline | Mode pesawat aktif tidak menghalangi pembuatan sesi atau pencatatan scan. Data tetap ada setelah aplikasi dimulai ulang. | Must-have |
| FR-07 | Cache nama mahasiswa | Nama ditampilkan dari cache jika tersedia; NIM tetap dicatat bila nama belum tersedia. | Should-have |
| FR-08 | Sinkronisasi tertunda | Tombol sinkronisasi mengirim catatan pending ketika jaringan tersedia dan memperbarui status per catatan. | Must-have |
| FR-09 | Input manual cadangan | Dosen dapat mengetik NIM jika barcode rusak/tidak terbaca. Catatan manual mengikuti validasi dan aturan duplikat yang sama. | Should-have |
| FR-10 | Sederhanakan UI | Tiga layar utama cukup untuk membuat sesi, scan, dan melihat daftar hadir. Detail visual final ditunda. | Must-have |
| FR-11 | Lihat detail mahasiswa | Ketukan pada kartu hadir membuka data profil yang cocok dengan NIM dari database server. | Must-have |
| FR-12 | Verifikasi kehadiran | Dosen dapat mengonfirmasi atau membatalkan status hadir pada setiap catatan; status dan waktu tersimpan lokal serta ikut disinkronkan. | Must-have |

## 11. Penanganan Kesalahan

- Kamera tidak diizinkan/tersedia: tampilkan petunjuk izin kamera dan tombol coba lagi.
- Barcode tidak berisi NIM valid: tampilkan pesan singkat, lanjutkan scanner.
- Scan duplikat: beri informasi tanpa menambah jumlah hadir.
- SQLite gagal menyimpan: tampilkan error dan jangan mengklaim scan berhasil.
- API tidak tersedia: pertahankan status lokal `pending`; tampilkan **Belum tersinkron**, bukan kegagalan scan.
- NIM ditolak server: pertahankan catatan lokal dengan status `rejected` dan alasan agar dapat ditinjau dosen.
- Detail mahasiswa gagal dimuat: tampilkan pesan dan pilihan coba lagi; catatan kehadiran lokal tetap tersedia.

## 12. Pengujian sebelum demonstrasi

Catat hasil uji pada perangkat dan database yang dipakai untuk presentasi. Jangan menandai kriteria lulus sebelum langkahnya benar-benar dijalankan.

| Area | Skenario | Hasil yang diharapkan |
|---|---|---|
| Barcode | Scan KTM dengan NIM valid, lalu scan NIM yang sama lagi. | Catatan pertama tersimpan; scan kedua tidak membuat duplikat. |
| Validasi | Scan atau masukkan nilai kosong, huruf, atau NIM di luar 8–15 digit. | Catatan tidak dibuat dan pesan menjelaskan format yang diterima. |
| Offline | Putus jaringan, buat sesi dan catat NIM. Tutup lalu buka aplikasi. | Data tetap terlihat di daftar hadir dan berstatus belum tersinkron. |
| Profil | Buka detail mahasiswa yang ada dan yang tidak ada di server. | Profil cocok dengan NIM, atau muncul pesan dan tombol coba lagi. |
| Verifikasi | Tandai hadir, sinkronkan, lalu baca data presensi server. | Status dan waktu verifikasi tersimpan pada catatan yang sama. |
| CRUD | Ubah sesi/catatan, hapus catatan/sesi, lalu sinkronkan. | Perubahan lokal diterapkan ke server dan antrean selesai. |
| Kesalahan API | Matikan server saat sinkronisasi, lalu nyalakan kembali dan ulangi. | Data lokal tidak hilang dan dapat dicoba sinkronkan kembali. |

## 13. Batasan prototipe

API memakai satu API key pengembangan yang digunakan bersama. Aplikasi belum memiliki login dosen atau role management; karena itu server menyimpan status dan waktu verifikasi, tetapi belum menyimpan identitas dosen. Untuk penggunaan di luar demo lokal, perlu ditambahkan autentikasi pengguna, HTTPS, dan audit verifikator.
