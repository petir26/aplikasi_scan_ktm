import 'package:flutter/material.dart';

import '../models/attendance_record_model.dart';
import '../models/presensi_session_model.dart';
import '../repositories/attendance_repository.dart';
import '../services/api_service.dart';

class AttendanceListScreen extends StatefulWidget {
  const AttendanceListScreen({super.key, required this.session});
  final PresensiSession session;
  @override
  State<AttendanceListScreen> createState() => _AttendanceListScreenState();
}

class _AttendanceListScreenState extends State<AttendanceListScreen> {
  final _attendance = AttendanceRepository();
  final _api = ApiService();
  List<AttendanceRecord> _records = [];
  bool _loading = true, _syncing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await _attendance.getRecords(widget.session.localId);
    if (mounted) {
      setState(() {
        _records = records;
        _loading = false;
      });
    }
  }

  Future<void> _sync() async {
    setState(() {
      _syncing = true;
      _error = null;
    });
    try {
      final payload = await _attendance.pendingPayload();
      if ((payload['sessions'] as List).isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Semua presensi sudah tersinkron.')),
          );
        }
        return;
      }
      final result = await _api.syncAttendance(payload);
      await _attendance.applySyncResults(result);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Sinkronisasi selesai.')));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Presensi tetap tersimpan offline. $error');
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Daftar hadir'),
      actions: [
        IconButton(
          tooltip: 'Sinkronkan',
          onPressed: _syncing ? null : _sync,
          icon: _syncing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync),
        ),
      ],
    ),
    body: Column(
      children: [
        ListTile(
          title: Text(
            widget.session.namaKelas,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text('Hadir: ${_records.length}'),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.deepOrange),
            ),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _records.isEmpty
              ? const Center(child: Text('Belum ada mahasiswa yang dipindai.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: _records.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final record = _records[index];
                      final title = record.namaLengkap ?? 'NIM ${record.nim}';
                      final localTime = DateTime.parse(record.scannedAt)
                          .toLocal();
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(child: Text('${index + 1}')),
                          title: Text(title),
                          subtitle: Text(
                            '${record.nim} · ${_formatTime(localTime)}',
                          ),
                          trailing: _status(record),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    ),
  );

  Widget _status(AttendanceRecord record) {
    final color = switch (record.syncStatus) {
      'synced' => Colors.green,
      'rejected' => Colors.red,
      _ => Colors.orange,
    };
    final label = switch (record.syncStatus) {
      'synced' => 'Tersinkron',
      'rejected' => 'Ditolak',
      _ => 'Offline',
    };
    return Tooltip(
      message: record.errorMessage ?? label,
      child: Chip(
        label: Text(label, style: const TextStyle(fontSize: 11)),
        side: BorderSide.none,
        backgroundColor: color.withValues(alpha: .12),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  String _formatTime(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}
