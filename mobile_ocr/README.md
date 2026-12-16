# Aplikasi Android Presensi KTM

Aplikasi Flutter untuk mencatat kehadiran melalui barcode KTM. Di Android, `mobile_scanner` menggunakan Google ML Kit untuk membaca barcode. Aplikasi memeriksa format NIM dan meminta API memastikan NIM terdaftar di database sebelum menyimpan hasil ke SQLite.

## Menjalankan

Pastikan backend berjalan dan alamat API dapat dijangkau dari perangkat. Dari folder ini:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.121.194.26:8080/api --dart-define=API_KEY=dev-ktm-scanner-key
```

Alamat di atas adalah IPv4 komputer saat ini. Jika jaringan berubah, ganti alamat tersebut dengan IPv4 terbaru komputer; HP dan komputer harus berada di jaringan yang sama. Konfigurasi API key harus sama dengan `API_KEY` pada `.env` backend.

## Alur penggunaan

1. Buat sesi dengan nama mata kuliah atau kelas.
2. Pindai barcode KTM atau masukkan NIM secara manual.
3. Buka daftar hadir untuk melihat catatan, membuka profil mahasiswa, atau memverifikasi kehadiran.
4. Kembali ke beranda untuk memicu pengiriman perubahan yang tertunda saat server tersedia.

Sesi dan catatan yang sudah diterima tetap tersimpan di ponsel saat offline. Pencatatan NIM baru membutuhkan koneksi ke API karena NIM harus ditemukan di database lebih dahulu. Jika NIM tidak terdaftar, atau server tidak dapat dihubungi, aplikasi menampilkan alasannya dan tidak membuat catatan kehadiran. Perubahan yang tertunda dikirim otomatis saat beranda dibuka atau saat kembali dari layar scan; jika server belum tersedia, perubahan tetap tersimpan di ponsel untuk dicoba lagi nanti.

## Perilaku sinkronisasi

Sebelum menyimpan catatan baru, aplikasi memanggil `GET /api/mahasiswa/{nim}`. `POST /api/presensi/sinkronisasi` menerima sesi dan catatan yang sudah lolos pemeriksaan, perubahan data, status verifikasi, serta operasi hapus. Server mengembalikan hasil per catatan dan per perubahan; aplikasi menghapus antrean lokal setelah menerima konfirmasi sukses.

Profil pada layar data mahasiswa dimuat dari `GET /api/mahasiswa/{nim}`. Daftar sesi dan catatan utama dibaca dari SQLite supaya tetap tersedia tanpa koneksi.

## Batasan

Aplikasi belum memiliki akun dosen. API key pengembangan dipakai bersama dan tidak digunakan untuk deployment publik. Untuk penggunaan nyata, tambahkan autentikasi dosen, HTTPS, dan audit identitas verifikator.
