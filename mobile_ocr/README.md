# KTM Scan (Flutter)

Prototipe presensi kuliah dengan sesi dan catatan lokal SQLite. Dosen memindai barcode KTM yang berisi NIM. Sebelum kehadiran dicatat, NIM diverifikasi ke database melalui API CI4; karena itu pemindaian memerlukan koneksi server.

## Menjalankan

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api --dart-define=API_KEY=dev-ktm-scanner-key
```

`10.0.2.2` adalah alamat host dari Android Emulator. Untuk perangkat fisik, ganti dengan alamat IPv4 komputer pada jaringan lokal, misalnya `http://192.168.1.10:8080/api`. Pastikan perangkat dan komputer tersambung ke jaringan yang sama. Jalankan API dengan `php spark serve --host 0.0.0.0 --port 8080`, dan gunakan API key yang sama dengan `.env` CI4.

Prototipe mengizinkan HTTP lokal untuk development. Gunakan HTTPS sebelum aplikasi dipakai pada jaringan publik.

Alur: buat sesi → arahkan kamera ke barcode KTM → aplikasi meminta `GET /api/mahasiswa/{nim}` → jika NIM terdaftar, NIM dan waktu scan tersimpan di perangkat → lihat daftar hadir → sinkronkan catatan saat online. NIM yang tidak terdaftar atau kegagalan menghubungi server tidak akan dicatat sebagai hadir. Tombol input NIM manual tersedia sebagai cadangan dan mengikuti verifikasi yang sama.

## Verifikasi mahasiswa

API mengembalikan data mahasiswa untuk NIM terdaftar dan HTTP 404 untuk NIM yang tidak ditemukan. Aplikasi hanya memakai hasil ini sebagai pemeriksaan keanggotaan pada tahap ini; tampilan profil mahasiswa belum dibuat. Jika API atau jaringan tidak tersedia, aplikasi menolak catatan baru dan menampilkan pesan verifikasi gagal.

## Edit dan hapus saat offline

Edit/hapus sesi dan catatan hadir langsung tersimpan di SQLite. Catatan yang belum pernah dicoba sinkron dapat diubah atau dibuang lokal. Jika data sudah tersinkron atau pernah dikirim tetapi belum mendapat jawaban server, perubahan disimpan sebagai antrean lokal dan tidak dikirim lewat endpoint sinkronisasi lama. Statusnya tetap terlihat sebagai perubahan lokal; server belum dianggap berubah.

Endpoint saat ini hanya menerima pembuatan/sinkronisasi sesi dan catatan (`POST /presensi/sinkronisasi`). Agar edit/hapus ikut tersinkron, backend perlu menyediakan endpoint perubahan yang idempoten, misalnya `POST /presensi/perubahan`:

```json
{
  "operations": [
    {
      "operation_id": "uuid-operasi",
      "action": "update_attendance",
      "local_id": "uuid-catatan",
      "session_local_id": "uuid-sesi",
      "nim": "2411016210011",
      "waktu_scan": "2026-12-10T08:12:31Z"
    }
  ]
}
```

`action` yang diperlukan: `update_session`, `delete_session`, `update_attendance`, dan `delete_attendance`. Validasi NIM 8–15 digit serta keunikan `(session_local_id, nim)` harus diterapkan dalam transaksi. Penghapusan sesi harus menghapus catatan server terkait; penghapusan ID yang sudah tidak ada sebaiknya idempoten. Balas per operasi dengan `operation_id`, status `synced` atau `rejected`, dan alasan bila ditolak. Server harus menyimpan `operation_id` yang sudah diproses agar pengiriman ulang aman.

Antrean perubahan sudah disimpan pada tabel SQLite `sync_mutations`, tetapi pengiriman dan penghapusan antrean setelah konfirmasi server belum diaktifkan karena kontrak endpoint tersebut belum tersedia. Setelah endpoint dibuat, klien perlu mengirim antrean itu dan menghapus/menandai operasi hanya setelah menerima hasil per operasi dari server.
