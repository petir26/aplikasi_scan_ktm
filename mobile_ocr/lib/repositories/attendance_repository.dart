import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../core/database/local_database.dart';
import '../core/utils/nim_parser.dart';
import '../models/attendance_record_model.dart';
import '../models/presensi_session_model.dart';
import '../models/mahasiswa_model.dart';
import '../services/api_service.dart';

class AttendanceRepository {
  AttendanceRepository({LocalDatabase? localDatabase, ApiService? apiService})
    : _local = localDatabase ?? LocalDatabase.instance,
      _api = apiService ?? ApiService();
  final LocalDatabase _local;
  final ApiService _api;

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
        await txn.update(
          'attendance_records',
          {'nama_lengkap': student.nama},
          where: 'nim = ? AND nama_lengkap IS NULL',
          whereArgs: [student.nim],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<PresensiSession> createSession(String name) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty || normalizedName.length > 100) {
      throw const FormatException(
        'Nama mata kuliah atau kelas harus diisi (maksimal 100 karakter).',
      );
    }
    final db = await _local.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final id = _uuid();
    await db.transaction((txn) async {
      final activeSessions = await txn.query(
        'presensi_sessions',
        where: 'waktu_selesai IS NULL',
      );
      for (final session in activeSessions) {
        await txn.update(
          'presensi_sessions',
          {
            'waktu_selesai': now,
            'sync_status': session['sync_status'] == 'synced'
                ? 'pending'
                : session['sync_status'],
          },
          where: 'local_id = ?',
          whereArgs: [session['local_id']],
        );
        if (session['sync_status'] == 'pending_update') {
          await _saveMutation(txn, {
            'entity_type': 'session',
            'entity_local_id': session['local_id'],
            'session_local_id': session['local_id'],
            'operation': 'update_session',
            'payload': {
              'local_id': session['local_id'],
              'nama_kelas': session['nama_kelas'],
              'waktu_selesai': now,
            },
          });
        }
      }
      await txn.insert('presensi_sessions', {
        'local_id': id,
        'nama_kelas': normalizedName,
        'waktu_mulai': now,
        'sync_status': 'pending',
      });
    });
    return PresensiSession(
      localId: id,
      namaKelas: normalizedName,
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

  Future<int> pendingChangeCount({String? sessionId}) async {
    final db = await _local.database;
    final args = sessionId == null ? <Object>[] : <Object>[sessionId];
    final sessions = Sqflite.firstIntValue(await db.rawQuery(
      "SELECT COUNT(*) FROM presensi_sessions WHERE sync_status IN ('pending', 'pending_update')${sessionId == null ? '' : ' AND local_id = ?'}",
      args,
    )) ?? 0;
    final records = Sqflite.firstIntValue(await db.rawQuery(
      "SELECT COUNT(*) FROM attendance_records WHERE sync_status IN ('pending', 'pending_update')${sessionId == null ? '' : ' AND session_local_id = ?'}",
      args,
    )) ?? 0;
    final mutations = Sqflite.firstIntValue(await db.rawQuery(
      'SELECT COUNT(*) FROM sync_mutations${sessionId == null ? '' : ' WHERE session_local_id = ?'}',
      args,
    )) ?? 0;
    return sessions + records + mutations;
  }

  Future<void> updateAttendanceRecord({
    required String localId,
    required String nim,
    required DateTime scannedAt,
  }) async {
    if (!NimParser.isValid(nim)) {
      throw const FormatException('NIM harus berupa 8–15 digit angka.');
    }
    final db = await _local.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'attendance_records',
        where: 'local_id = ?',
        whereArgs: [localId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Catatan kehadiran tidak ditemukan.');
      final record = rows.first;
      final sessionId = record['session_local_id']! as String;
      final duplicate = await txn.query(
        'attendance_records',
        columns: ['local_id'],
        where: 'session_local_id = ? AND nim = ? AND local_id != ?',
        whereArgs: [sessionId, nim, localId],
        limit: 1,
      );
      if (duplicate.isNotEmpty) throw const DuplicateAttendanceException();
      final wasSent =
          record['sync_status'] != 'pending' || record['sync_attempted'] == 1;
      await txn.update(
        'attendance_records',
        {
          'nim': nim,
          'scanned_at': scannedAt.toUtc().toIso8601String(),
          'sync_status': wasSent ? 'pending_update' : 'pending',
          'error_message': null,
        },
        where: 'local_id = ?',
        whereArgs: [localId],
      );
    });
  }

  Future<void> setAttendanceVerified(String localId, bool verified) async {
    final db = await _local.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'attendance_records',
        columns: ['sync_status', 'sync_attempted'],
        where: 'local_id = ?',
        whereArgs: [localId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Catatan kehadiran tidak ditemukan.');
      final record = rows.first;
      final alreadySent =
          record['sync_status'] == 'synced' ||
          record['sync_status'] == 'rejected' ||
          record['sync_status'] == 'pending_update' ||
          record['sync_attempted'] == 1;
      await txn.update(
        'attendance_records',
        {
          'is_verified': verified ? 1 : 0,
          'verified_at': verified
              ? DateTime.now().toUtc().toIso8601String()
              : null,
          'sync_status': alreadySent ? 'pending_update' : 'pending',
          'error_message': null,
        },
        where: 'local_id = ?',
        whereArgs: [localId],
      );
    });
  }

  Future<ScanResult> recordNim(
    String sessionId,
    String nim, {
    String source = 'barcode',
  }) async {
    if (!NimParser.isValid(nim)) {
      throw const FormatException('NIM harus berupa 8–15 digit angka.');
    }

    // Pastikan sesi masih terbuka sebelum meminta verifikasi ke server.
    final db = await _local.database;
    final sessionRows = await db.query(
      'presensi_sessions',
      columns: ['waktu_selesai'],
      where: 'local_id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );
    if (sessionRows.isEmpty) throw StateError('Sesi presensi tidak ditemukan.');
    if (sessionRows.first['waktu_selesai'] != null) {
      throw StateError('Sesi sudah berakhir. Scan baru tidak dapat dicatat.');
    }

    // Hanya NIM yang benar-benar ditemukan di master server boleh dicatat.
    // Lookup dilakukan di luar transaksi SQLite agar koneksi jaringan tidak
    // menahan lock database lokal. Jika API gagal, tidak ada catatan baru.
    final student = await _api.fetchMahasiswaDetail(nim);
    if (student.nim != nim || student.nama.trim().isEmpty) {
      throw const ApiException('Data mahasiswa dari server tidak valid.');
    }

    return db.transaction((txn) async {
      final session = await txn.query(
        'presensi_sessions',
        columns: ['waktu_selesai'],
        where: 'local_id = ?',
        whereArgs: [sessionId],
        limit: 1,
      );
      if (session.isEmpty) throw StateError('Sesi presensi tidak ditemukan.');
      if (session.first['waktu_selesai'] != null) {
        throw StateError('Sesi sudah berakhir. Scan baru tidak dapat dicatat.');
      }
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
      final id = _uuid();
      final now = DateTime.now().toUtc().toIso8601String();
      await txn.insert('attendance_records', {
        'local_id': id,
        'session_local_id': sessionId,
        'nim': nim,
        'nama_lengkap': student.nama,
        'scanned_at': now,
        'sync_status': 'pending',
        'source': source,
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

  Future<void> updateSessionName(String sessionId, String name) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty || normalizedName.length > 100) {
      throw const FormatException(
        'Nama mata kuliah atau kelas harus diisi (maksimal 100 karakter).',
      );
    }
    final db = await _local.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'presensi_sessions',
        where: 'local_id = ?',
        whereArgs: [sessionId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Sesi presensi tidak ditemukan.');
      final session = rows.first;
      final records = await txn.query(
        'attendance_records',
        columns: ['sync_status', 'sync_attempted'],
        where: 'session_local_id = ?',
        whereArgs: [sessionId],
      );
      final hasServerData =
          session['sync_status'] != 'pending' ||
          session['sync_attempted'] == 1 ||
          records.any(
            (record) =>
                record['sync_status'] != 'pending' ||
                record['sync_attempted'] == 1,
          );
      final status = hasServerData ? 'pending_update' : 'pending';
      await txn.update(
        'presensi_sessions',
        {'nama_kelas': normalizedName, 'sync_status': status},
        where: 'local_id = ?',
        whereArgs: [sessionId],
      );
      if (hasServerData) {
        await _saveMutation(txn, {
          'entity_type': 'session',
          'entity_local_id': sessionId,
          'session_local_id': sessionId,
          'operation': 'update_session',
          'payload': {
            'local_id': sessionId,
            'nama_kelas': normalizedName,
            'waktu_selesai': session['waktu_selesai'],
          },
        });
      }
    });
  }

  Future<bool> deleteSession(String sessionId) async {
    final db = await _local.database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'presensi_sessions',
        where: 'local_id = ?',
        whereArgs: [sessionId],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final session = rows.first;
      final records = await txn.query(
        'attendance_records',
        where: 'session_local_id = ?',
        whereArgs: [sessionId],
      );
      final hasServerData =
          session['sync_status'] != 'pending' ||
          session['sync_attempted'] == 1 ||
          records.any(
            (record) =>
                record['sync_status'] != 'pending' ||
                record['sync_attempted'] == 1,
          );
      if (hasServerData) {
        await _saveMutation(txn, {
          'entity_type': 'session',
          'entity_local_id': sessionId,
          'session_local_id': sessionId,
          'operation': 'delete_session',
          'payload': {
            'local_id': sessionId,
            'records': records
                .map(
                  (record) => {
                    'local_id': record['local_id'],
                    'nim': record['nim'],
                    'waktu_scan': record['scanned_at'],
                  },
                )
                .toList(),
          },
        });
      }
      await txn.delete(
        'presensi_sessions',
        where: 'local_id = ?',
        whereArgs: [sessionId],
      );
      return hasServerData;
    });
  }

  Future<bool> deleteAttendanceRecord(String localId) async {
    final db = await _local.database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'attendance_records',
        where: 'local_id = ?',
        whereArgs: [localId],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final record = rows.first;
      final sessionId = record['session_local_id']! as String;
      final needsServerDelete =
          record['sync_status'] != 'pending' || record['sync_attempted'] == 1;
      if (needsServerDelete) {
        await _saveMutation(txn, {
          'entity_type': 'attendance',
          'entity_local_id': localId,
          'session_local_id': sessionId,
          'operation': 'delete_attendance',
          'payload': {'local_id': localId, 'session_local_id': sessionId},
        });
      }
      await txn.delete(
        'attendance_records',
        where: 'local_id = ?',
        whereArgs: [localId],
      );
      return needsServerDelete;
    });
  }

  Future<void> endSession(String sessionId) async {
    final db = await _local.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'presensi_sessions',
        where: 'local_id = ? AND waktu_selesai IS NULL',
        whereArgs: [sessionId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final session = rows.first;
      final finishedAt = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        'presensi_sessions',
        {
          'waktu_selesai': finishedAt,
          'sync_status': session['sync_status'] == 'synced'
              ? 'pending'
              : session['sync_status'],
        },
        where: 'local_id = ?',
        whereArgs: [sessionId],
      );
      if (session['sync_status'] == 'pending_update') {
        await _saveMutation(txn, {
          'entity_type': 'session',
          'entity_local_id': sessionId,
          'session_local_id': sessionId,
          'operation': 'update_session',
          'payload': {
            'local_id': sessionId,
            'nama_kelas': session['nama_kelas'],
            'waktu_selesai': finishedAt,
          },
        });
      }
    });
  }

  Future<Map<String, dynamic>> pendingPayload() async {
    final db = await _local.database;
    return db.transaction((txn) async {
      final sessions = await txn.rawQuery(
        '''SELECT DISTINCT s.* FROM presensi_sessions s
        LEFT JOIN attendance_records a ON a.session_local_id = s.local_id
        WHERE s.sync_status IN ('pending', 'pending_update', 'synced')
          AND (s.sync_status IN ('pending', 'pending_update') OR a.sync_status IN ('pending', 'pending_update'))
        ORDER BY s.waktu_mulai''',
      );
      final result = <Map<String, dynamic>>[];
      for (final session in sessions) {
        await txn.update(
          'presensi_sessions',
          {'sync_attempted': 1},
          where: "local_id = ? AND sync_status = 'pending'",
          whereArgs: [session['local_id']],
        );
        final records = await txn.query(
          'attendance_records',
          where: "session_local_id = ? AND sync_status IN ('pending', 'pending_update')",
          whereArgs: [session['local_id']],
          orderBy: 'scanned_at',
        );
        for (final record in records) {
          await txn.update(
            'attendance_records',
            {'sync_attempted': 1},
            where: 'local_id = ?',
            whereArgs: [record['local_id']],
          );
        }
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
                  'is_verified': record['is_verified'] == 1,
                  'verified_at': record['verified_at'],
                },
              )
              .toList(),
        });
      }
      final mutations = await txn.query(
        'sync_mutations',
        orderBy: 'created_at',
      );
      return {
        'sessions': result,
        'mutations': mutations
            .map(
              (mutation) => {
                'operation_id': mutation['operation_id'],
                'entity_type': mutation['entity_type'],
                'entity_local_id': mutation['entity_local_id'],
                'session_local_id': mutation['session_local_id'],
                'operation': mutation['operation'],
                'payload': jsonDecode(mutation['payload']! as String),
              },
            )
            .toList(),
      };
    });
  }

  Future<void> applySyncResults(Map<String, dynamic> data) async {
    final db = await _local.database;
    await db.transaction((txn) async {
      for (final item in (data['sessions'] as List? ?? const [])) {
        final value = item as Map<String, dynamic>;
        final status = _validatedSyncStatus(value['status']);
        await txn.update(
          'presensi_sessions',
          {'sync_status': status},
          where: 'local_id = ?',
          whereArgs: [value['local_id']],
        );
      }
      for (final item in (data['records'] as List? ?? const [])) {
        final value = item as Map<String, dynamic>;
        final status = _validatedSyncStatus(value['status']);
        await txn.update(
          'attendance_records',
          {'sync_status': status, 'error_message': value['message']},
          where: 'local_id = ?',
          whereArgs: [value['local_id']],
        );
        await txn.delete(
          'sync_mutations',
          where: 'entity_type = ? AND entity_local_id = ?',
          whereArgs: ['attendance', value['local_id']],
        );
      }
      for (final item in (data['mutations'] as List? ?? const [])) {
        final value = item as Map<String, dynamic>;
        final status = _validatedSyncStatus(value['status']);
        if (status == 'synced') {
          await txn.delete(
            'sync_mutations',
            where: 'operation_id = ?',
            whereArgs: [value['operation_id']],
          );
          if (value['entity_type'] == 'session' &&
              value['operation'] == 'update_session') {
            await txn.update(
              'presensi_sessions',
              {'sync_status': 'synced'},
              where: 'local_id = ?',
              whereArgs: [value['entity_local_id']],
            );
          }
        }
      }
    });
  }

  Future<void> _saveMutation(
    Transaction txn,
    Map<String, Object?> mutation,
  ) async {
    await txn.insert('sync_mutations', {
      'operation_id': _uuid(),
      'entity_type': mutation['entity_type'],
      'entity_local_id': mutation['entity_local_id'],
      'session_local_id': mutation['session_local_id'],
      'operation': mutation['operation'],
      'payload': jsonEncode(mutation['payload']),
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  String _validatedSyncStatus(Object? status) {
    if (status is String && const {'synced', 'rejected'}.contains(status)) {
      return status;
    }
    throw const FormatException(
      'Respons sinkronisasi tidak memiliki status yang valid.',
    );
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

class DuplicateAttendanceException implements Exception {
  const DuplicateAttendanceException();
}
