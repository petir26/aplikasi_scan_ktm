import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/presensi_session_model.dart';
import '../repositories/attendance_repository.dart';
import '../services/attendance_sync_service.dart';
import 'attendance_list_screen.dart';
import 'scanner_screen.dart';

const _iosBackground = Color(0xFFF2F2F7);
const _iosCard = Color(0xFFFFFFFF);
const _iosSeparator = Color(0xFFC6C6C8);
const _iosAccent = Color(0xFF007AFF);
const _iosSecondaryLabel = Color(0xFF8E8E93);
const _iosDestructive = Color(0xFFFF3B30);

class HomeSessionScreen extends StatefulWidget {
  const HomeSessionScreen({super.key});
  @override
  State<HomeSessionScreen> createState() => _HomeSessionScreenState();
}

class _HomeSessionScreenState extends State<HomeSessionScreen> {
  final _attendance = AttendanceRepository();
  final _sync = AttendanceSyncService();
  List<PresensiSession> _sessions = [];
  bool _loading = true, _backgroundSyncRunning = false, _syncing = false;
  bool _syncRequestedWhileRunning = false;
  int _pendingChanges = 0;
  String? _message;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadSessions();
    _syncPendingInBackground();
  }

  Future<void> _loadSessions() async {
    try {
      final sessions = await _attendance.getSessions();
      final pendingChanges = await _attendance.pendingChangeCount();
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _pendingChanges = pendingChanges;
        _loadError = null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Daftar sesi tidak dapat dimuat. Tarik ke bawah untuk mencoba lagi.';
        _loading = false;
      });
    }
  }

  Future<void> _createSession() async {
    final name = await _showSessionNameDialog();
    if (name == null || !mounted) return;
    try {
      final session = await _attendance.createSession(name);
      if (!mounted) return;
      await _openScanner(session);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sesi tidak dapat dibuat. Coba lagi.')),
      );
    }
  }

  Future<String?> _showSessionNameDialog({String? initialName}) async {
    return showDialog<String>(
      context: context,
      builder: (_) => _SessionNameDialog(initialName: initialName),
    );
  }

  Future<void> _renameSession(PresensiSession session) async {
    final name = await _showSessionNameDialog(initialName: session.namaKelas);
    if (name == null || !mounted) return;
    try {
      await _attendance.updateSessionName(session.localId, name);
      await _loadSessions();
      _syncPendingInBackground();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Nama sesi diperbarui.')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama sesi tidak dapat diperbarui. Coba lagi.'),
        ),
      );
    }
  }

  Future<void> _deleteSession(PresensiSession session) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Hapus Sesi Presensi?'),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Sesi “${session.namaKelas}” dan ${session.jumlahHadir} catatan kehadiran di dalamnya akan dihapus. '
            'Jika sudah tersinkron, penghapusan akan dikirim ke server saat sinkronisasi berikutnya.',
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
            child: const Text('Hapus Sesi'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _attendance.deleteSession(session.localId);
      await _loadSessions();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Sesi dihapus.')));
      _syncPendingInBackground();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sesi tidak dapat dihapus. Coba lagi.')),
      );
    }
  }

  Future<void> _showSessionActions(PresensiSession session) async {
    final action = await showCupertinoModalPopup<_SessionAction>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text(session.namaKelas),
        actions: [
          if (session.isActive)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(sheetContext, _SessionAction.end),
              child: const Text('Akhiri Presensi'),
            ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(sheetContext, _SessionAction.rename),
            child: const Text('Ubah Nama'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(sheetContext, _SessionAction.delete),
            child: const Text('Hapus Sesi'),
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
      case _SessionAction.end:
        await _endSession(session);
      case _SessionAction.rename:
        await _renameSession(session);
      case _SessionAction.delete:
        await _deleteSession(session);
    }
  }

  Future<void> _openScanner(PresensiSession session) async {
    await Navigator.of(
      context,
    ).push(CupertinoPageRoute(builder: (_) => ScannerScreen(session: session)));
    await _loadSessions();
  }

  Future<void> _syncPendingInBackground() async {
    if (_backgroundSyncRunning) {
      _syncRequestedWhileRunning = true;
      return;
    }
    _backgroundSyncRunning = true;
    try {
      do {
        _syncRequestedWhileRunning = false;
        try {
          await _sync.syncPending();
        } catch (_) {
          // Perubahan tetap tersimpan lokal jika server belum dapat dijangkau.
        }
      } while (_syncRequestedWhileRunning);
    } finally {
      _backgroundSyncRunning = false;
      if (mounted) await _loadSessions();
    }
  }

  Future<void> _syncAll() async {
    setState(() {
      _syncing = true;
      _message = null;
    });
    try {
      try {
        await _sync.refreshStudentCache();
      } catch (_) {
        // Kehadiran tetap disinkronkan walau cache mahasiswa gagal diperbarui.
      }
      final synced = await _sync.syncPending();
      await _loadSessions();
      if (!mounted) return;
      final pending = await _attendance.pendingChangeCount();
      if (!mounted) return;
      setState(() {
        _pendingChanges = pending;
        _message = pending > 0
            ? 'Sebagian perubahan belum tersinkron. Periksa koneksi lalu coba lagi.'
            : synced > 0
            ? 'Sinkronisasi selesai.'
            : 'Tidak ada perubahan untuk disinkronkan.';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Sinkronisasi belum berhasil. Periksa koneksi ke server.';
        });
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _endSession(PresensiSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Akhiri presensi?'),
        content: Text(
          'Sesi “${session.namaKelas}” akan ditutup. Pemindaian baru tidak dapat ditambahkan setelah ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Akhiri presensi'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _attendance.endSession(session.localId);
      await _loadSessions();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Presensi diakhiri.')));
      _syncPendingInBackground();
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Presensi tidak dapat diakhiri. Coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _iosBackground,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text(
              'Presensi',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            backgroundColor: _iosBackground.withValues(alpha: 0.92),
            border: const Border(
              bottom: BorderSide(color: _iosSeparator, width: 0.5),
            ),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(32, 32),
              onPressed: _syncing ? null : _syncAll,
              child: _syncing
                  ? const CupertinoActivityIndicator(radius: 10)
                  : const Icon(
                      CupertinoIcons.arrow_2_circlepath,
                      size: 22,
                      color: _iosAccent,
                    ),
            ),
          ),
          CupertinoSliverRefreshControl(onRefresh: _loadSessions),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Buat sesi kuliah, lalu catat kehadiran dengan memindai barcode KTM.',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF6C6C70),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: _createSession,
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
                          Icon(CupertinoIcons.plus, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Buat Sesi Presensi',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_message != null)
                    _InfoBanner(
                      message: _message!,
                      warning: _pendingChanges > 0,
                    ),
                  if (_pendingChanges > 0)
                    _InfoBanner(
                      message:
                          '$_pendingChanges perubahan menunggu sinkronisasi.',
                      warning: true,
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 28, 16, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'RIWAYAT SESI',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF6C6C70),
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(28, 24),
                    onPressed: _loadSessions,
                    child: const Icon(
                      CupertinoIcons.refresh,
                      size: 17,
                      color: _iosAccent,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
              child: _buildSessionsSection(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionsSection() {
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

    if (_loadError != null) {
      return Container(
        decoration: BoxDecoration(
          color: _iosCard,
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const Icon(
              CupertinoIcons.exclamationmark_circle,
              color: _iosDestructive,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _loadError!,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: _iosDestructive,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_sessions.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: _iosCard,
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
        child: const Column(
          children: [
            Icon(
              CupertinoIcons.calendar_today,
              size: 32,
              color: _iosSecondaryLabel,
            ),
            SizedBox(height: 10),
            Text(
              'Belum ada sesi presensi.',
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
          for (var i = 0; i < _sessions.length; i++) ...[
            _sessionRow(_sessions[i]),
            if (i < _sessions.length - 1)
              const Padding(
                padding: EdgeInsets.only(left: 16),
                child: Divider(height: 0.5, thickness: 0.5, color: _iosSeparator),
              ),
          ],
        ],
      ),
    );
  }

  Widget _sessionRow(PresensiSession session) {
    final isRejected = session.syncStatus == 'rejected';
    return Material(
      color: _iosCard,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          CupertinoPageRoute(
            builder: (_) => AttendanceListScreen(session: session),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.namaKelas,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_formatDate(session.waktuMulai)} · ${session.jumlahHadir} hadir',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: _iosSecondaryLabel,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          session.isActive ? 'Aktif' : 'Selesai',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: session.isActive
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: session.isActive
                                ? _iosAccent
                                : _iosSecondaryLabel,
                          ),
                        ),
                        const Text(
                          ' · ',
                          style: TextStyle(
                            fontSize: 13,
                            color: _iosSecondaryLabel,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            _syncLabel(session.syncStatus),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: isRejected
                                  ? _iosDestructive
                                  : _iosSecondaryLabel,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (session.isActive)
                CupertinoButton(
                  padding: const EdgeInsets.all(6),
                  minimumSize: const Size(34, 34),
                  onPressed: () => _openScanner(session),
                  child: const Icon(
                    CupertinoIcons.qrcode_viewfinder,
                    size: 22,
                    color: _iosAccent,
                  ),
                ),
              CupertinoButton(
                padding: const EdgeInsets.all(6),
                minimumSize: const Size(32, 32),
                onPressed: () => _showSessionActions(session),
                child: const Icon(
                  CupertinoIcons.ellipsis,
                  size: 20,
                  color: _iosSecondaryLabel,
                ),
              ),
              const Icon(
                CupertinoIcons.chevron_right,
                size: 16,
                color: _iosSeparator,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String value) {
    final date = DateTime.parse(value).toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year} · '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  String _syncLabel(String status) => switch (status) {
    'synced' => 'Tersinkron',
    'rejected' => 'Perlu ditinjau',
    'pending_update' => 'Perubahan lokal',
    _ => 'Belum tersinkron',
  };
}

enum _SessionAction { end, rename, delete }

class _SessionNameDialog extends StatefulWidget {
  const _SessionNameDialog({this.initialName});
  final String? initialName;

  @override
  State<_SessionNameDialog> createState() => _SessionNameDialogState();
}

class _SessionNameDialogState extends State<_SessionNameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.initialName == null;
    return AlertDialog(
      backgroundColor: _iosCard,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      scrollable: true,
      title: Text(
        isNew ? 'Sesi Baru' : 'Ubah Nama Sesi',
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: Colors.black,
        ),
      ),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          maxLength: 100,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submit(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w400),
          validator: (value) {
            if ((value ?? '').trim().isEmpty) {
              return 'Nama mata kuliah atau kelas wajib diisi.';
            }
            return null;
          },
          decoration: const InputDecoration(
            labelText: 'Mata kuliah / kelas',
            hintText: 'Contoh: Pemrograman Mobile A',
            counterText: '',
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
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
          onPressed: _submit,
          child: Text(
            isNew ? 'Buat Sesi' : 'Simpan',
            style: const TextStyle(
              color: _iosAccent,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, _controller.text.trim());
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.message, this.warning = false});
  final String message;
  final bool warning;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: _iosCard,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(
          warning
              ? CupertinoIcons.exclamationmark_circle
              : CupertinoIcons.info_circle,
          size: 18,
          color: warning ? _iosDestructive : _iosAccent,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: warning ? _iosDestructive : const Color(0xFF3C3C43),
            ),
          ),
        ),
      ],
    ),
  );
}
