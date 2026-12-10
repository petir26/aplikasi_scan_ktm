# KTM Scan (Flutter)

Prototipe presensi kuliah offline. Dosen membuat sesi, memindai barcode KTM yang berisi NIM, dan hasil hadir disimpan di SQLite pada perangkat. Data master mahasiswa dan presensi dapat disinkronkan ke API CI4 saat jaringan tersedia.

## Menjalankan

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api --dart-define=API_KEY=dev-ktm-scanner-key
```

`10.0.2.2` adalah alamat host dari Android Emulator. Untuk perangkat fisik, ganti dengan alamat IP komputer pada jaringan lokal, misalnya `http://192.168.1.10:8080/api`. Pastikan perangkat dan komputer tersambung ke jaringan yang sama.

Prototipe mengizinkan HTTP lokal untuk development. Gunakan HTTPS sebelum aplikasi dipakai pada jaringan publik.

Alur: buat sesi → arahkan kamera ke barcode KTM → NIM dan waktu scan langsung tersimpan offline → lihat daftar hadir → sinkronkan saat online. Tombol input NIM manual tersedia sebagai cadangan.
