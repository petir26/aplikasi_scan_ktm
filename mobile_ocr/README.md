# Aplikasi Android Presensi KTM

Aplikasi Flutter untuk mencatat kehadiran melalui barcode KTM. Di Android, `mobile_scanner` menggunakan Google ML Kit untuk membaca barcode. Aplikasi memeriksa format NIM, menyimpan hasil ke SQLite, dan mengirim data ke API saat server tersedia.

## Menjalankan

Pastikan backend berjalan dan alamat API dapat dijangkau dari perangkat. Dari folder ini:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api --dart-define=API_KEY=dev-ktm-scanner-key
```

Untuk HP fisik, ganti `10.0.2.2` dengan alamat IPv4 komputer pada jaringan yang sama. Konfigurasi API key harus sama dengan `API_KEY` pada `.env` backend.

## Alur penggunaan

1. Buat sesi dengan nama mata kuliah atau kelas.
2. Pindai barcode KTM atau masukkan NIM secara manual.
3. Buka daftar hadir untuk melihat catatan, membuka profil mahasiswa, atau memverifikasi kehadiran.
4. Tekan tombol sinkronisasi saat server tersedia.

Sesi dan catatan tetap tersimpan di ponsel saat offline. Data yang belum diterima server akan dicoba lagi pada sinkronisasi berikutnya. NIM yang tidak ditemukan di database ditampilkan sebagai ditolak beserta alasan dari server.

## Perilaku sinkronisasi

`POST /api/presensi/sinkronisasi` menerima sesi dan catatan baru, perubahan data, status verifikasi, serta operasi hapus. Server mengembalikan hasil per catatan dan per perubahan; aplikasi menghapus antrean lokal setelah menerima konfirmasi sukses.

Profil pada layar data mahasiswa dimuat dari `GET /api/mahasiswa/{nim}`. Daftar sesi dan catatan utama dibaca dari SQLite supaya tetap tersedia tanpa koneksi.

## Batasan

Aplikasi belum memiliki akun dosen. API key pengembangan dipakai bersama dan tidak digunakan untuk deployment publik. Untuk penggunaan nyata, tambahkan autentikasi dosen, HTTPS, dan audit identitas verifikator.
