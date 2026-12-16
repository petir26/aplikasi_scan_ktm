import 'package:flutter/material.dart';

import '../models/mahasiswa_model.dart';
import '../services/api_service.dart';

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
    appBar: AppBar(title: const Text('Data mahasiswa')),
    body: SafeArea(
      child: FutureBuilder<Mahasiswa>(
        future: _student,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 42),
                    const SizedBox(height: 12),
                    Text(
                      'Data mahasiswa belum dapat dimuat. Periksa koneksi ke server lalu coba lagi.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            );
          }
          final student = snapshot.data!;
          final displayName = student.nama.trim();
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 34,
                        child: Text(
                          displayName.isEmpty
                              ? '?'
                              : String.fromCharCode(displayName.runes.first)
                                    .toUpperCase(),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        student.nama,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text('NIM ${student.nim}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Column(
                  children: [
                    _DetailRow(label: 'Program studi', value: student.prodi),
                    _DetailRow(label: 'Fakultas', value: student.fakultas),
                    _DetailRow(
                      label: 'Angkatan',
                      value: student.angkatan == 0
                          ? 'Belum tersedia'
                          : student.angkatan.toString(),
                    ),
                    _DetailRow(label: 'Status', value: student.status),
                    _DetailRow(
                      label: 'Tempat lahir',
                      value: student.tempatLahir,
                    ),
                    _DetailRow(
                      label: 'Tanggal lahir',
                      value: _formatDate(student.tanggalLahir),
                      last: true,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 3),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            value == null || value!.isEmpty ? 'Belum tersedia' : value!,
          ),
        ),
        if (!last) ...[const SizedBox(height: 12), const Divider(height: 1)],
      ],
    ),
  );
}
