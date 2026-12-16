import 'package:flutter/material.dart';

import '../models/presensi_session_model.dart';
import '../repositories/attendance_repository.dart';
import '../services/attendance_sync_service.dart';
import 'attendance_list_screen.dart';
import 'scanner_screen.dart';

class HomeSessionScreen extends StatefulWidget {
  const HomeSessionScreen({super.key});
  @override
  State<HomeSessionScreen> createState() => _HomeSessionScreenState();
}

class _HomeSessionScreenState extends State<HomeSessionScreen> {
  final _attendance = AttendanceRepository();
  final _sync = AttendanceSyncService();
  List<PresensiSession> _sessions = [];
  bool _loading = true, _backgroundSyncRunning = false;
  bool _syncRequestedWhileRunning = false;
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
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _loadError = null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Daftar sesi tidak dapat dimuat. Tarik untuk mencoba lagi.';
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus sesi presensi?'),
        content: Text(
          'Sesi “${session.namaKelas}” dan ${session.jumlahHadir} catatan kehadiran di dalamnya akan dihapus. '
          'Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus sesi'),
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

  Future<void> _openScanner(PresensiSession session) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ScannerScreen(session: session)));
    await _syncPendingInBackground();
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Presensi tidak dapat diakhiri. Coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Presensi')),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadSessions,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              'Sesi kuliah',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -.4),
            ),
            const SizedBox(height: 6),
            Text(
              'Buat sesi, lalu catat kehadiran dengan memindai barcode KTM.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _createSession,
              icon: const Icon(Icons.add),
              label: const Text('Buat sesi presensi'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Riwayat sesi',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Muat ulang',
                  onPressed: _loadSessions,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_loadError != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  _loadError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              )
            else if (_sessions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text('Belum ada sesi presensi.')),
              )
            else
              ..._sessions.map(_sessionTile),
          ],
        ),
      ),
    ),
  );

  Widget _sessionTile(PresensiSession session) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      title: Text(
        session.namaKelas,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_formatDate(session.waktuMulai)} · ${session.jumlahHadir} hadir',
            ),
            const SizedBox(height: 6),
            _SessionStatus(
              label: session.isActive ? 'Aktif' : 'Selesai',
              active: session.isActive,
            ),
          ],
        ),
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AttendanceListScreen(session: session),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (session.isActive)
            IconButton(
              tooltip: 'Lanjutkan scan',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _openScanner(session),
            ),
          PopupMenuButton<_SessionAction>(
            tooltip: 'Kelola sesi',
            onSelected: (action) => switch (action) {
              _SessionAction.end => _endSession(session),
              _SessionAction.rename => _renameSession(session),
              _SessionAction.delete => _deleteSession(session),
            },
            itemBuilder: (_) => [
              if (session.isActive)
                const PopupMenuItem(
                  value: _SessionAction.end,
                  child: Text('Akhiri presensi'),
                ),
              const PopupMenuItem(
                value: _SessionAction.rename,
                child: Text('Ubah nama'),
              ),
              const PopupMenuItem(
                value: _SessionAction.delete,
                child: Text('Hapus sesi'),
              ),
            ],
          ),
        ],
      ),
    ),
  );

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
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.initialName == null ? 'Sesi baru' : 'Ubah nama sesi'),
    content: Form(
      key: _formKey,
      child: TextFormField(
        controller: _controller,
        autofocus: true,
        maxLength: 100,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) => _submit(),
        validator: (value) {
          if ((value ?? '').trim().isEmpty) {
            return 'Nama mata kuliah atau kelas wajib diisi.';
          }
          return null;
        },
        decoration: const InputDecoration(
          labelText: 'Mata kuliah / kelas',
          hintText: 'Contoh: Pemrograman Mobile A',
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: _submit,
        child: Text(widget.initialName == null ? 'Buat sesi' : 'Simpan'),
      ),
    ],
  );

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, _controller.text.trim());
  }
}

class _SessionStatus extends StatelessWidget {
  const _SessionStatus({required this.label, this.active = false});
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: TextStyle(
      color: active
          ? Theme.of(context).colorScheme.primary
          : Theme.of(context).colorScheme.onSurfaceVariant,
      fontSize: 12,
      fontWeight: active ? FontWeight.w600 : FontWeight.normal,
    ),
  );
}
