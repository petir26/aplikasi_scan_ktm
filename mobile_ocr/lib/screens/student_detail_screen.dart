import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/mahasiswa_model.dart';
import '../services/api_service.dart';

const _iosBackground = Color(0xFFF2F2F7);
const _iosCard = Color(0xFFFFFFFF);
const _iosSeparator = Color(0xFFC6C6C8);
const _iosAccent = Color(0xFF007AFF);
const _iosSecondaryLabel = Color(0xFF8E8E93);

class StudentDetailScreen extends StatefulWidget {
  const StudentDetailScreen({super.key, required this.nim});

  final String nim;

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  final _api = ApiService();
  late Future<Mahasiswa> _student;

  @override
  void initState() {
    super.initState();
    _student = _api.fetchMahasiswaDetail(widget.nim);
  }

  void _load() {
    setState(() => _student = _api.fetchMahasiswaDetail(widget.nim));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _iosBackground,
    body: CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        CupertinoSliverNavigationBar(
          largeTitle: const Text(
            'Data Mahasiswa',
            style: TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          previousPageTitle: 'Daftar Hadir',
          backgroundColor: _iosBackground.withValues(alpha: 0.92),
          border: const Border(
            bottom: BorderSide(color: _iosSeparator, width: 0.5),
          ),
        ),
        SliverToBoxAdapter(
          child: FutureBuilder<Mahasiswa>(
            future: _student,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CupertinoActivityIndicator(radius: 13)),
                );
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _iosCard,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          CupertinoIcons.wifi_slash,
                          size: 36,
                          color: _iosSecondaryLabel,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          snapshot.error is ApiException
                              ? (snapshot.error as ApiException).message
                              : 'Data mahasiswa belum dapat dimuat. Periksa koneksi ke server lalu coba lagi.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF3C3C43),
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            onPressed: _load,
                            style: FilledButton.styleFrom(
                              backgroundColor: _iosAccent,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(CupertinoIcons.refresh, size: 18),
                                SizedBox(width: 8),
                                Text(
                                  'Coba Lagi',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final student = snapshot.data!;
              final displayName = student.nama.trim();
              final initial = displayName.isEmpty
                  ? '?'
                  : String.fromCharCode(displayName.runes.first).toUpperCase();

              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: _iosCard,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 24,
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: _iosAccent.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w600,
                                color: _iosAccent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            student.nama,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'NIM ${student.nim}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                              color: _iosSecondaryLabel,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 24, 16, 8),
                      child: Text(
                        'INFORMASI AKADEMIK',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF6C6C70),
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: _iosCard,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          _DetailRow(
                            label: 'Program Studi',
                            value: student.prodi,
                          ),
                          _DetailRow(
                            label: 'Fakultas',
                            value: student.fakultas,
                          ),
                          _DetailRow(
                            label: 'Angkatan',
                            value: student.angkatan == 0
                                ? 'Belum tersedia'
                                : student.angkatan.toString(),
                          ),
                          _DetailRow(label: 'Status', value: student.status),
                          _DetailRow(
                            label: 'Tempat Lahir',
                            value: student.tempatLahir,
                          ),
                          _DetailRow(
                            label: 'Tanggal Lahir',
                            value: _formatDate(student.tanggalLahir),
                            last: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    ),
  );

  String _formatDate(String? value) {
    if (value == null || value.isEmpty) return 'Belum tersedia';
    try {
      final date = DateTime.parse(value);
      return '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/${date.year}';
    } on FormatException {
      return value;
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, this.value, this.last = false});

  final String label;
  final String? value;
  final bool last;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 118,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: Colors.black,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value == null || value!.isEmpty ? 'Belum tersedia' : value!,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: _iosSecondaryLabel,
                ),
              ),
            ),
          ],
        ),
      ),
      if (!last)
        const Padding(
          padding: EdgeInsets.only(left: 16),
          child: Divider(height: 0.5, thickness: 0.5, color: _iosSeparator),
        ),
    ],
  );
}
