class Mahasiswa {
  const Mahasiswa({
    required this.nim,
    required this.nama,
    required this.prodi,
    required this.fakultas,
    required this.angkatan,
    required this.status,
    this.tempatLahir,
    this.tanggalLahir,
  });
  final String nim, nama, prodi, fakultas, status;
  final int angkatan;
  final String? tempatLahir;
  final String? tanggalLahir;
  factory Mahasiswa.fromJson(Map<String, dynamic> json) => Mahasiswa(
    nim: (json['nim'] ?? '').toString(),
    nama: (json['nama_lengkap'] ?? '').toString(),
    prodi: (json['prodi'] ?? '').toString(),
    fakultas: (json['fakultas'] ?? '').toString(),
    angkatan: int.tryParse((json['angkatan'] ?? '').toString()) ?? 0,
    status: (json['status'] ?? '').toString(),
    tempatLahir: json['tempat_lahir']?.toString(),
    tanggalLahir: json['tanggal_lahir']?.toString(),
  );
}
