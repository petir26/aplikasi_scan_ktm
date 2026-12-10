class PresensiSession {
  const PresensiSession({
    required this.localId,
    required this.namaKelas,
    required this.waktuMulai,
    this.waktuSelesai,
    required this.syncStatus,
    this.jumlahHadir = 0,
  });
  final String localId;
  final String namaKelas;
  final String waktuMulai;
  final String? waktuSelesai;
  final String syncStatus;
  final int jumlahHadir;
  bool get isActive => waktuSelesai == null;

  factory PresensiSession.fromMap(Map<String, Object?> map) => PresensiSession(
    localId: map['local_id']! as String,
    namaKelas: map['nama_kelas']! as String,
    waktuMulai: map['waktu_mulai']! as String,
    waktuSelesai: map['waktu_selesai'] as String?,
    syncStatus: map['sync_status']! as String,
    jumlahHadir: (map['jumlah_hadir'] as int?) ?? 0,
  );
}
