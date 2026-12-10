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
  final _className = TextEditingController();
  List<PresensiSession> _sessions = [];
  bool _loading = true, _syncing = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  @override
  void dispose() {
    _className.dispose();
    super.dispose();
  }

  Future<void> _loadSessions() async {
    final sessions = await _attendance.getSessions();
    if (mounted) {
      setState(() {
        _sessions = sessions;
        _loading = false;
      });
    }
  }

  Future<void> _createSession() async {
    final name = _className.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Isi nama mata kuliah atau kelas dulu.')),
      );
      return;
    }
    try {
      final session = await _attendance.createSession(name);
      _className.clear();
      if (!mounted) return;
      await _openScanner(session);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat presensi lokal: $error')),
        );
      }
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
    try {
      var cached = 0;
      try {
        cached = await _sync.refreshStudentCache();
      } catch (_) {
        /* Offline scanning remains available. */
      }
      final result = await _sync.syncPending();
      if (mounted) {
        setState(
          () => _message = result == 0
              ? 'Cache $cached data mahasiswa diperbarui; tidak ada presensi pending.'
              : '$result presensi disinkronkan; cache $cached mahasiswa diperbarui.',
        );
      }
      await _loadSessions();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message =
              'Belum bisa sinkron. Data tetap tersimpan di perangkat.',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Presensi kuliah'),
      actions: [
        IconButton(
          tooltip: 'Sinkronkan data pending',
          onPressed: _syncing ? null : _syncAll,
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
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadSessions,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Presensi tetap bisa dibuat tanpa internet.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _className,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Mata kuliah / kelas',
                hintText: 'Contoh: Pemrograman Mobile A',
                prefixIcon: Icon(Icons.school_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _createSession,
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Buat presensi & mulai scan'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _message!,
                  style: const TextStyle(color: Colors.black54),
                ),
              ),
            const SizedBox(height: 28),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Sesi sebelumnya',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                ),
                IconButton(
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
            else if (_sessions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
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
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: session.isActive
            ? const Color(0xFFE1F3EF)
            : Colors.black12,
        child: Icon(
          session.isActive ? Icons.sensors : Icons.event_available,
          color: session.isActive ? const Color(0xFF087E8B) : Colors.black54,
        ),
      ),
      title: Text(
        session.namaKelas,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${session.jumlahHadir} hadir · ${session.isActive ? 'Aktif' : 'Selesai'} · ${session.syncStatus == 'synced' ? 'Tersinkron' : 'Belum tersinkron'}',
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AttendanceListScreen(session: session),
        ),
      ),
      trailing: session.isActive
          ? IconButton(
              tooltip: 'Lanjutkan scan',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _openScanner(session),
            )
          : const Icon(Icons.chevron_right),
    ),
  );
}
