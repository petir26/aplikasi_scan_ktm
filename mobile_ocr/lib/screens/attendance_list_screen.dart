import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/utils/nim_parser.dart';
import '../models/attendance_record_model.dart';
import '../models/presensi_session_model.dart';
import '../repositories/attendance_repository.dart';
import '../services/attendance_sync_service.dart';
import 'student_detail_screen.dart';

class AttendanceListScreen extends StatefulWidget {
  const AttendanceListScreen({super.key, required this.session});
  final PresensiSession session;
  @override
  State<AttendanceListScreen> createState() => _AttendanceListScreenState();
}

class _AttendanceListScreenState extends State<AttendanceListScreen> {
  final _attendance = AttendanceRepository();
  final _syncService = AttendanceSyncService();
  List<AttendanceRecord> _records = [];
  bool _loading = true, _syncing = false;
  int _pendingChanges = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final records = await _attendance.getRecords(widget.session.localId);
      final pendingChanges = await _attendance.pendingMutationCount(
        sessionId: widget.session.localId,
      );
      if (!mounted) return;
      setState(() {
        _records = records;
        _pendingChanges = pendingChanges;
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

  Future<void> _handleSync() async {
    setState(() {
      _syncing = true;
      _error = null;
    });
    try {
      final syncedItems = await _syncService.syncPending();
      await _load();
      if (!mounted) return;
      final message = _pendingChanges > 0
          ? 'Beberapa perubahan belum tersinkron. Periksa data dan coba lagi.'
          : syncedItems > 0
          ? 'Sinkronisasi selesai.'
          : 'Tidak ada perubahan untuk disinkronkan.';
      if (_pendingChanges == 0) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Sinkronisasi belum berhasil. Periksa koneksi ke server dan coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _editRecord(AttendanceRecord record) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _AttendanceEditDialog(
        record: record,
        onSave: (nim, scannedAt) async {
          try {
            await _attendance.updateAttendanceRecord(
              localId: record.localId,
              nim: nim,
              scannedAt: scannedAt,
            );
            await _load();
            return null;
          } on DuplicateAttendanceException {
            return 'NIM sudah tercatat pada sesi ini. Gunakan NIM lain.';
          } catch (_) {
            return 'Perubahan tidak dapat disimpan. Coba lagi.';
          }
        },
      ),
    );
  }

  Future<void> _deleteRecord(AttendanceRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus catatan kehadiran?'),
        content: Text(
          'Catatan NIM ${record.nim} akan dihapus. Jika sudah tersinkron, penghapusan dikirim ke server saat sinkronisasi berikutnya.',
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
      final needsServerDelete = await _attendance.deleteAttendanceRecord(
        record.localId,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            needsServerDelete
                ? 'Catatan dihapus. Perubahan menunggu sinkronisasi.'
                : 'Catatan dihapus.',
          ),
        ),
      );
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
    appBar: AppBar(
      title: const Text('Daftar hadir'),
      actions: [
        IconButton(
          tooltip: 'Sinkronkan catatan',
          onPressed: _syncing ? null : _handleSync,
          icon: _syncing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync),
        ),
        const SizedBox(width: 8),
      ],
    ),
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
                if (_pendingChanges > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    '$_pendingChanges perubahan menunggu sinkronisasi.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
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
                Text(_syncStatusLabel(record.syncStatus)),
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
            if (record.syncStatus == 'rejected' && record.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  record.errorMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      trailing: PopupMenuButton<_RecordAction>(
        tooltip: 'Kelola catatan',
        onSelected: (action) => switch (action) {
          _RecordAction.edit => _editRecord(record),
          _RecordAction.delete => _deleteRecord(record),
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: _RecordAction.edit,
            child: Text('Ubah NIM / waktu'),
          ),
          PopupMenuItem(
            value: _RecordAction.delete,
            child: Text('Hapus catatan'),
          ),
        ],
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

  String _syncStatusLabel(String status) => switch (status) {
    'synced' => 'Tersinkron',
    'rejected' => 'Ditolak',
    'pending_update' => 'Perubahan lokal',
    _ => 'Belum tersinkron',
  };

  String _formatTime(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/'
      '${value.year} · ${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}

enum _RecordAction { edit, delete }

class _AttendanceEditDialog extends StatefulWidget {
  const _AttendanceEditDialog({required this.record, required this.onSave});
  final AttendanceRecord record;
  final Future<String?> Function(String nim, DateTime scannedAt) onSave;

  @override
  State<_AttendanceEditDialog> createState() => _AttendanceEditDialogState();
}

class _AttendanceEditDialogState extends State<_AttendanceEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nimController;
  late DateTime _scannedAt;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nimController = TextEditingController(text: widget.record.nim);
    _scannedAt = DateTime.parse(widget.record.scannedAt).toLocal();
  }

  @override
  void dispose() {
    _nimController.dispose();
    super.dispose();
  }

  Future<void> _chooseDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _scannedAt,
      firstDate: DateTime(2000),
      lastDate: now.isAfter(_scannedAt) ? now : _scannedAt,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scannedAt),
    );
    if (time == null || !mounted) return;
    setState(() {
      _scannedAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave(_nimController.text, _scannedAt);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _error = error;
        _saving = false;
      });
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Ubah catatan hadir'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _nimController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 15,
            textInputAction: TextInputAction.done,
            validator: (value) => NimParser.isValid(value ?? '')
                ? null
                : 'NIM harus berupa 8–15 digit angka.',
            decoration: const InputDecoration(
              labelText: 'NIM',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          Text('Waktu scan', style: Theme.of(context).textTheme.labelLarge),
          TextButton.icon(
            onPressed: _saving ? null : _chooseDateTime,
            icon: const Icon(Icons.schedule),
            label: Text(_formatTime(_scannedAt)),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: _saving ? null : _submit,
        child: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Simpan'),
      ),
    ],
  );

  String _formatTime(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/'
      '${value.year} · ${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}
