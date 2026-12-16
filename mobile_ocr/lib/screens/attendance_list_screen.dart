import 'package:flutter/material.dart';

import '../models/attendance_record_model.dart';
import '../models/presensi_session_model.dart';
import '../repositories/attendance_repository.dart';
import 'student_detail_screen.dart';

class AttendanceListScreen extends StatefulWidget {
  const AttendanceListScreen({super.key, required this.session});
  final PresensiSession session;
  @override
  State<AttendanceListScreen> createState() => _AttendanceListScreenState();
}

class _AttendanceListScreenState extends State<AttendanceListScreen> {
  final _attendance = AttendanceRepository();
  List<AttendanceRecord> _records = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final records = await _attendance.getRecords(widget.session.localId);
      if (!mounted) return;
      setState(() {
        _records = records;
        _error = null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Daftar hadir tidak dapat dimuat. Tarik untuk mencoba lagi.';
        _loading = false;
      });
    }
  }

  Future<void> _deleteRecord(AttendanceRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus catatan kehadiran?'),
        content: Text(
          'Catatan NIM ${record.nim} akan dihapus dari daftar hadir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus catatan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _attendance.deleteAttendanceRecord(record.localId);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Catatan dihapus.')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Catatan tidak dapat dihapus. Coba lagi.'),
        ),
      );
    }
  }

  Future<void> _openStudentDetail(String nim) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => StudentDetailScreen(nim: nim)));
  }

  Future<void> _toggleAttendanceVerification(AttendanceRecord record) async {
    final nextValue = !record.attendanceVerified;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          nextValue ? 'Verifikasi kehadiran?' : 'Batalkan verifikasi?',
        ),
        content: Text(
          nextValue
              ? 'Konfirmasi bahwa mahasiswa dengan NIM ${record.nim} benar hadir di kelas.'
              : 'Status verifikasi kehadiran NIM ${record.nim} akan dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(nextValue ? 'Verifikasi hadir' : 'Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _attendance.setAttendanceVerified(record.localId, nextValue);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextValue ? 'Kehadiran diverifikasi.' : 'Verifikasi dibatalkan.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Status verifikasi tidak dapat disimpan. Coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Daftar hadir')),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.session.namaKelas,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hadir: ${_records.length}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _records.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 100),
                              Center(
                                child: Text('Belum ada catatan kehadiran.'),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                            itemCount: _records.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final record = _records[index];
                              return _recordTile(record, index);
                            },
                          ),
                  ),
          ),
        ],
      ),
    ),
  );

  Widget _recordTile(AttendanceRecord record, int index) {
    final localTime = DateTime.parse(record.scannedAt).toLocal();
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      leading: SizedBox(
        width: 36,
        child: Text(
          '${index + 1}'.padLeft(2, '0'),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      title: Text(
        record.namaLengkap ?? 'NIM ${record.nim}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      onTap: () => _openStudentDetail(record.nim),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${record.nim} · ${_formatTime(localTime)}'),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(_sourceLabel(record.source)),
                Text(_verificationLabel(record)),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _toggleAttendanceVerification(record),
                icon: Icon(
                  record.attendanceVerified
                      ? Icons.verified
                      : Icons.fact_check_outlined,
                ),
                label: Text(
                  record.attendanceVerified
                      ? 'Terverifikasi · ubah'
                      : 'Verifikasi kehadiran',
                ),
              ),
            ),
          ],
        ),
      ),
      trailing: IconButton(
        tooltip: 'Hapus catatan',
        onPressed: () => _deleteRecord(record),
        icon: const Icon(Icons.delete_outline),
      ),
    );
  }

  String _sourceLabel(String source) =>
      source == 'manual' ? 'Input manual' : 'Barcode KTM';

  String _verificationLabel(AttendanceRecord record) {
    if (!record.attendanceVerified) return 'Belum diverifikasi dosen';
    final verifiedAt = record.verifiedAt;
    if (verifiedAt == null) return 'Hadir terverifikasi dosen';
    return 'Diverifikasi ${_formatTime(DateTime.parse(verifiedAt).toLocal())}';
  }

  String _formatTime(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/'
      '${value.year} · ${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}
