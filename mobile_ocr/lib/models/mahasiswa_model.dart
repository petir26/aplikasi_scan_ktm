class Mahasiswa {
  const Mahasiswa({
    required this.nim,
    required this.nama,
    required this.prodi,
    required this.fakultas,
    required this.angkatan,
    required this.status,
  });
  final String nim, nama, prodi, fakultas, status;
  final int angkatan;
  factory Mahasiswa.fromJson(Map<String, dynamic> json) => Mahasiswa(
    nim: json['nim'].toString(),
    nama: json['nama_lengkap'].toString(),
    prodi: json['prodi'].toString(),
    fakultas: json['fakultas'].toString(),
    angkatan: int.parse(json['angkatan'].toString()),
    status: json['status'].toString(),
  );
}
