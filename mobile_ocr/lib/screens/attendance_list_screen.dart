import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/utils/nim_parser.dart';
import '../models/attendance_record_model.dart';
import '../models/presensi_session_model.dart';
import '../repositories/attendance_repository.dart';
import '../services/attendance_sync_service.dart';
import 'student_detail_screen.dart';

const _iosBackground = Color(0xFFF2F2F7);
const _iosCard = Color(0xFFFFFFFF);
const _iosSeparator = Color(0xFFC6C6C8);
const _iosAccent = Color(0xFF007AFF);
const _iosSecondaryLabel = Color(0xFF8E8E93);
const _iosDestructive = Color(0xFFFF3B30);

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
        _error =
            'Daftar hadir tidak dapat dimuat. Tarik ke bawah untuk mencoba lagi.';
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
          () => _error =
              'Sinkronisasi belum berhasil. Periksa koneksi ke server dan coba lagi.',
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
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Hapus Catatan Kehadiran?'),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Catatan NIM ${record.nim} akan dihapus. Jika sudah tersinkron, penghapusan dikirim ke server saat sinkronisasi berikutnya.',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus Catatan'),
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

  Future<void> _showRecordActions(AttendanceRecord record) async {
    final action = await showCupertinoModalPopup<_RecordAction>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text(record.namaLengkap ?? 'NIM ${record.nim}'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(sheetContext, _RecordAction.edit),
            child: const Text('Ubah NIM / Waktu'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(sheetContext, _RecordAction.delete),
            child: const Text('Hapus Catatan'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(sheetContext),
          child: const Text('Batal'),
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _RecordAction.edit:
        await _editRecord(record);
      case _RecordAction.delete:
        await _deleteRecord(record);
    }
  }

  Future<void> _openStudentDetail(String nim) async {
    await Navigator.of(context).push(
      CupertinoPageRoute(builder: (_) => StudentDetailScreen(nim: nim)),
    );
  }

  Future<void> _toggleAttendanceVerification(AttendanceRecord record) async {
    final nextValue = !record.attendanceVerified;
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text(
          nextValue ? 'Verifikasi Kehadiran?' : 'Batalkan Verifikasi?',
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            nextValue
                ? 'Konfirmasi bahwa mahasiswa dengan NIM ${record.nim} benar hadir di kelas.'
                : 'Status verifikasi kehadiran NIM ${record.nim} akan dibatalkan.',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          CupertinoDialogAction(
            isDefaultAction: nextValue,
            isDestructiveAction: !nextValue,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(nextValue ? 'Verifikasi Hadir' : 'Batalkan'),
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
    backgroundColor: _iosBackground,
    body: CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        CupertinoSliverNavigationBar(
          largeTitle: const Text(
            'Daftar Hadir',
            style: TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          previousPageTitle: 'Presensi',
          backgroundColor: _iosBackground.withValues(alpha: 0.92),
          border: const Border(
            bottom: BorderSide(color: _iosSeparator, width: 0.5),
          ),
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(32, 32),
            onPressed: _syncing ? null : _handleSync,
            child: _syncing
                ? const CupertinoActivityIndicator(radius: 10)
                : const Icon(
                    CupertinoIcons.arrow_2_circlepath,
                    size: 22,
                    color: _iosAccent,
                  ),
          ),
        ),
        CupertinoSliverRefreshControl(onRefresh: _load),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Container(
              decoration: BoxDecoration(
                color: _iosCard,
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.session.namaKelas,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hadir: ${_records.length} mahasiswa',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: _iosSecondaryLabel,
                    ),
                  ),
                  if (_pendingChanges > 0) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(
                        height: 0.5,
                        thickness: 0.5,
                        color: _iosSeparator,
                      ),
                    ),
                    Text(
                      '$_pendingChanges perubahan menunggu sinkronisasi.',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: _iosDestructive,
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(
                        height: 0.5,
                        thickness: 0.5,
                        color: _iosSeparator,
                      ),
                    ),
                    Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: _iosDestructive,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(32, 24, 16, 8),
            child: Text(
              'MAHASISWA TERCATAT',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: Color(0xFF6C6C70),
                letterSpacing: 0.3,
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
            child: _buildRecordsList(),
          ),
        ),
      ],
    ),
  );

  Widget _buildRecordsList() {
    if (_loading) {
      return Container(
        decoration: BoxDecoration(
          color: _iosCard,
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: const Center(child: CupertinoActivityIndicator(radius: 12)),
      );
    }

    if (_records.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: _iosCard,
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
        child: const Column(
          children: [
            Icon(
              CupertinoIcons.person_2,
              size: 32,
              color: _iosSecondaryLabel,
            ),
            SizedBox(height: 10),
            Text(
              'Belum ada catatan kehadiran.',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: _iosSecondaryLabel,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: _iosCard,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < _records.length; i++) ...[
            _recordRow(_records[i], i),
            if (i < _records.length - 1)
              const Padding(
                padding: EdgeInsets.only(left: 52),
                child: Divider(height: 0.5, thickness: 0.5, color: _iosSeparator),
              ),
          ],
        ],
      ),
    );
  }

  Widget _recordRow(AttendanceRecord record, int index) {
    final localTime = DateTime.parse(record.scannedAt).toLocal();
    final isRejected = record.syncStatus == 'rejected';
    return Material(
      color: _iosCard,
      child: InkWell(
        onTap: () => _openStudentDetail(record.nim),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 28,
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '${index + 1}'.padLeft(2, '0'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: _iosSecondaryLabel,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.namaLengkap ?? 'NIM ${record.nim}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${record.nim} · ${_formatTime(localTime)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: _iosSecondaryLabel,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_sourceLabel(record.source)} · ${_syncStatusLabel(record.syncStatus)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: isRejected
                            ? _iosDestructive
                            : _iosSecondaryLabel,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      minimumSize: Size.zero,
                      color: record.attendanceVerified
                          ? _iosAccent.withValues(alpha: 0.1)
                          : _iosBackground,
                      borderRadius: BorderRadius.circular(8),
                      onPressed: () => _toggleAttendanceVerification(record),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            record.attendanceVerified
                                ? CupertinoIcons.checkmark_seal_fill
                                : CupertinoIcons.circle,
                            size: 15,
                            color: record.attendanceVerified
                                ? _iosAccent
                                : _iosSecondaryLabel,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              record.attendanceVerified
                                  ? '${_verificationLabel(record)} · Ubah'
                                  : 'Verifikasi kehadiran',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: record.attendanceVerified
                                    ? _iosAccent
                                    : const Color(0xFF3C3C43),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isRejected && record.errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          record.errorMessage!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: _iosDestructive,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              CupertinoButton(
                padding: const EdgeInsets.all(6),
                minimumSize: const Size(32, 32),
                onPressed: () => _showRecordActions(record),
                child: const Icon(
                  CupertinoIcons.ellipsis,
                  size: 20,
                  color: _iosSecondaryLabel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _sourceLabel(String source) =>
      source == 'manual' ? 'Input manual' : 'Barcode KTM';

  String _verificationLabel(AttendanceRecord record) {
    if (!record.attendanceVerified) return 'Belum diverifikasi';
    final verifiedAt = record.verifiedAt;
    if (verifiedAt == null) return 'Terverifikasi';
    return 'Terverifikasi ${_formatTime(DateTime.parse(verifiedAt).toLocal())}';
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
    backgroundColor: _iosCard,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    scrollable: true,
    title: const Text(
      'Ubah Catatan Hadir',
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: Colors.black,
      ),
    ),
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
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w400),
            validator: (value) => NimParser.isValid(value ?? '')
                ? null
                : 'NIM harus berupa 8–15 digit angka.',
            decoration: const InputDecoration(
              labelText: 'NIM',
              counterText: '',
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Waktu scan',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _iosSecondaryLabel,
            ),
          ),
          const SizedBox(height: 6),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            color: _iosBackground,
            borderRadius: BorderRadius.circular(10),
            onPressed: _saving ? null : _chooseDateTime,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.clock,
                  size: 17,
                  color: _iosAccent,
                ),
                const SizedBox(width: 8),
                Text(
                  _formatTime(_scannedAt),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: _iosAccent,
                  ),
                ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _error!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: _iosDestructive,
                ),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text(
          'Batal',
          style: TextStyle(
            color: _iosAccent,
            fontSize: 16,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
      TextButton(
        onPressed: _saving ? null : _submit,
        child: _saving
            ? const CupertinoActivityIndicator(radius: 9)
            : const Text(
                'Simpan',
                style: TextStyle(
                  color: _iosAccent,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    ],
  );

  String _formatTime(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/'
      '${value.year} · ${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}
