import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../core/database/local_database.dart';
import '../models/attendance_record_model.dart';
import '../models/presensi_session_model.dart';
import '../models/mahasiswa_model.dart';

class AttendanceRepository {
  AttendanceRepository({LocalDatabase? localDatabase})
    : _local = localDatabase ?? LocalDatabase.instance;
  final LocalDatabase _local;

  Future<void> cacheMahasiswa(List<Mahasiswa> students) async {
    final db = await _local.database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final student in students) {
        batch.insert('mahasiswa_cache', {
          'nim': student.nim,
          'nama_lengkap': student.nama,
          'prodi': student.prodi,
          'fakultas': student.fakultas,
          'angkatan': student.angkatan,
          'status': student.status,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.update('attendance_records', {'nama_lengkap': student.nama},
            where: 'nim = ? AND nama_lengkap IS NULL', whereArgs: [student.nim]);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<PresensiSession> createSession(String name) async {
    final db = await _local.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final id = _uuid();
    await db.transaction((txn) async {
      await txn.update('presensi_sessions', {
        'waktu_selesai': now,
      }, where: 'waktu_selesai IS NULL');
      await txn.insert('presensi_sessions', {
        'local_id': id,
        'nama_kelas': name,
        'waktu_mulai': now,
        'sync_status': 'pending',
      });
    });
    return PresensiSession(
      localId: id,
      namaKelas: name,
      waktuMulai: now,
      syncStatus: 'pending',
    );
  }

  Future<List<PresensiSession>> getSessions() async {
    final db = await _local.database;
    final rows = await db.rawQuery(
      '''SELECT s.*, COUNT(a.local_id) AS jumlah_hadir
      FROM presensi_sessions s LEFT JOIN attendance_records a ON a.session_local_id = s.local_id
      GROUP BY s.local_id ORDER BY s.waktu_mulai DESC''',
    );
    return rows.map(PresensiSession.fromMap).toList();
  }

  Future<List<AttendanceRecord>> getRecords(String sessionId) async {
    final db = await _local.database;
    final rows = await db.query(
      'attendance_records',
      where: 'session_local_id = ?',
      whereArgs: [sessionId],
      orderBy: 'scanned_at DESC',
    );
    return rows.map(AttendanceRecord.fromMap).toList();
  }

  Future<ScanResult> recordNim(String sessionId, String nim) async {
    final db = await _local.database;
    return db.transaction((txn) async {
      final existing = await txn.query(
        'attendance_records',
        where: 'session_local_id = ? AND nim = ?',
        whereArgs: [sessionId, nim],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        return ScanResult(
          record: AttendanceRecord.fromMap(existing.first),
          isDuplicate: true,
        );
      }
      final student = await txn.query(
        'mahasiswa_cache',
        columns: ['nama_lengkap'],
        where: 'nim = ?',
        whereArgs: [nim],
        limit: 1,
      );
      final id = _uuid();
      final now = DateTime.now().toUtc().toIso8601String();
      await txn.insert('attendance_records', {
        'local_id': id,
        'session_local_id': sessionId,
        'nim': nim,
        'nama_lengkap': student.isEmpty ? null : student.first['nama_lengkap'],
        'scanned_at': now,
        'sync_status': 'pending',
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      final row = (await txn.query(
        'attendance_records',
        where: 'session_local_id = ? AND nim = ?',
        whereArgs: [sessionId, nim],
        limit: 1,
      )).first;
      return ScanResult(
        record: AttendanceRecord.fromMap(row),
        isDuplicate: row['local_id'] != id,
      );
    });
  }

  Future<void> endSession(String sessionId) async {
    final db = await _local.database;
    await db.update(
      'presensi_sessions',
      {'waktu_selesai': DateTime.now().toUtc().toIso8601String()},
      where: 'local_id = ? AND waktu_selesai IS NULL',
      whereArgs: [sessionId],
    );
  }

  Future<Map<String, dynamic>> pendingPayload() async {
    final db = await _local.database;
    final sessions = await db.rawQuery(
      '''SELECT DISTINCT s.* FROM presensi_sessions s
      LEFT JOIN attendance_records a ON a.session_local_id = s.local_id
      WHERE s.sync_status = 'pending' OR a.sync_status = 'pending'
      ORDER BY s.waktu_mulai''',
    );
    final result = <Map<String, dynamic>>[];
    for (final session in sessions) {
      final records = await db.query(
        'attendance_records',
        where: "session_local_id = ? AND sync_status = 'pending'",
        whereArgs: [session['local_id']],
        orderBy: 'scanned_at',
      );
      result.add({
        'local_id': session['local_id'],
        'nama_kelas': session['nama_kelas'],
        'waktu_mulai': session['waktu_mulai'],
        'waktu_selesai': session['waktu_selesai'],
        'records': records
            .map(
              (record) => {
                'local_id': record['local_id'],
                'nim': record['nim'],
                'waktu_scan': record['scanned_at'],
              },
            )
            .toList(),
      });
    }
    return {'sessions': result};
  }

  Future<void> applySyncResults(Map<String, dynamic> data) async {
    final db = await _local.database;
    await db.transaction((txn) async {
      for (final item in (data['sessions'] as List? ?? const [])) {
        final value = item as Map<String, dynamic>;
        await txn.update(
          'presensi_sessions',
          {'sync_status': value['status'] ?? 'synced'},
          where: 'local_id = ?',
          whereArgs: [value['local_id']],
        );
      }
      for (final item in (data['records'] as List? ?? const [])) {
        final value = item as Map<String, dynamic>;
        await txn.update(
          'attendance_records',
          {
            'sync_status': value['status'] ?? 'synced',
            'error_message': value['message'],
          },
          where: 'local_id = ?',
          whereArgs: [value['local_id']],
        );
      }
    });
  }

  String _uuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
