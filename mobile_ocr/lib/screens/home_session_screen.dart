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
  bool _loading = true, _syncing = false;
  int _pendingChanges = 0;
  String? _message, _loadError;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    try {
      final sessions = await _attendance.getSessions();
      final pendingChanges = await _attendance.pendingMutationCount();
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _pendingChanges = pendingChanges;
        _loadError = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Sesi belum dapat dimuat: $error';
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
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal membuat sesi: $error')));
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama sesi diperbarui di perangkat.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nama sesi belum dapat diperbarui: $error')),
      );
    }
  }

  Future<void> _deleteSession(PresensiSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus sesi presensi?'),
        content: Text(
          'Sesi “${session.namaKelas}” dan ${session.jumlahHadir} catatan kehadiran di dalamnya akan dihapus dari perangkat. '
          'Jika sesi atau catatannya pernah tersinkron, salinan server tidak ikut terhapus sampai API mendukung penghapusan.',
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
      final needsServerDelete = await _attendance.deleteSession(
        session.localId,
      );
      await _loadSessions();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            needsServerDelete
                ? 'Sesi dihapus dari perangkat. Penghapusan server menunggu dukungan API.'
                : 'Sesi dihapus dari perangkat.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sesi belum dapat dihapus: $error')),
      );
    }
  }

  Future<void> _openScanner(PresensiSession session) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ScannerScreen(session: session)));
    await _loadSessions();
  }

  Future<void> _syncAll() async {
    setState(() {
      _syncing = true;
      _message = null;
    });
    String? cacheError;
    var cachedStudents = 0;
    try {
      cachedStudents = await _sync.refreshStudentCache();
    } catch (error) {
      cacheError = error.toString();
    }
    try {
      final syncedRecords = await _sync.syncPending();
      final pendingChanges = await _attendance.pendingMutationCount();
      if (mounted) {
        setState(() {
          _pendingChanges = pendingChanges;
          _message = [
            '$syncedRecords catatan baru dikonfirmasi server.',
            if (cacheError == null) '$cachedStudents data mahasiswa di cache.',
            if (pendingChanges > 0)
              '$pendingChanges perubahan lokal menunggu dukungan API edit/hapus.',
            if (cacheError != null)
              'Cache mahasiswa belum diperbarui: $cacheError',
            if (syncedRecords == 0 && pendingChanges == 0)
              'Tidak ada catatan pending.',
          ].join(' ');
        });
      }
      await _loadSessions();
    } catch (error) {
      if (mounted) {
        setState(() {
          _message =
              'Sinkronisasi gagal: $error. Data tetap tersimpan di perangkat.';
        });
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Presensi'),
      actions: [
        IconButton(
          tooltip: _pendingChanges == 0
              ? 'Sinkronkan data'
              : 'Sinkronkan data; perubahan edit/hapus menunggu API',
          onPressed: _syncing ? null : _syncAll,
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
            if (_message != null)
              _InfoMessage(message: _message!, warning: _pendingChanges > 0),
            if (_pendingChanges > 0)
              _InfoMessage(
                message:
                    '$_pendingChanges perubahan edit/hapus tersimpan di perangkat dan menunggu dukungan API.',
                warning: true,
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
              _InfoMessage(message: _loadError!, warning: true)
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
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _SessionStatus(
                  label: session.isActive ? 'Aktif' : 'Selesai',
                  active: session.isActive,
                ),
                _SessionStatus(label: _syncLabel(session.syncStatus)),
              ],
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
              _SessionAction.rename => _renameSession(session),
              _SessionAction.delete => _deleteSession(session),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _SessionAction.rename,
                child: Text('Ubah nama'),
              ),
              PopupMenuItem(
                value: _SessionAction.delete,
                child: Text('Hapus sesi'),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  String _syncLabel(String status) => switch (status) {
    'synced' => 'Tersinkron',
    'pending_update' => 'Perubahan lokal',
    'rejected' => 'Perlu ditinjau',
    _ => 'Belum tersinkron',
  };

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

enum _SessionAction { rename, delete }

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

class _InfoMessage extends StatelessWidget {
  const _InfoMessage({required this.message, this.warning = false});
  final String message;
  final bool warning;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      message,
      style: TextStyle(
        color: warning
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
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
