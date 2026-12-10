import 'package:sqflite/sqflite.dart';

class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final path = '${await getDatabasesPath()}/presensi_offline.db';
    _database = await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await db.execute('''CREATE TABLE presensi_sessions (
          local_id TEXT PRIMARY KEY,
          nama_kelas TEXT NOT NULL,
          waktu_mulai TEXT NOT NULL,
          waktu_selesai TEXT,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        )''');
        await db.execute('''CREATE TABLE attendance_records (
          local_id TEXT PRIMARY KEY,
          session_local_id TEXT NOT NULL,
          nim TEXT NOT NULL,
          nama_lengkap TEXT,
          scanned_at TEXT NOT NULL,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          error_message TEXT,
          FOREIGN KEY(session_local_id) REFERENCES presensi_sessions(local_id) ON DELETE CASCADE,
          UNIQUE(session_local_id, nim)
        )''');
        await db.execute('''CREATE TABLE mahasiswa_cache (
          nim TEXT PRIMARY KEY,
          nama_lengkap TEXT NOT NULL,
          prodi TEXT,
          fakultas TEXT,
          angkatan INTEGER,
          status TEXT,
          updated_at TEXT
        )''');
      },
    );
    return _database!;
  }
}
