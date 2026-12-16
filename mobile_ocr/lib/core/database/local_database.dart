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
      version: 5,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onOpen: (db) async {
        // Repair databases created by an earlier build where the version was
        // advanced before the verification columns were present.
        await _ensureAttendanceVerificationColumns(db);
      },
      onCreate: (db, version) async {
        await db.execute('''CREATE TABLE presensi_sessions (
          local_id TEXT PRIMARY KEY,
          nama_kelas TEXT NOT NULL,
          waktu_mulai TEXT NOT NULL,
          waktu_selesai TEXT,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          sync_attempted INTEGER NOT NULL DEFAULT 0
        )''');
        await db.execute('''CREATE TABLE attendance_records (
          local_id TEXT PRIMARY KEY,
          session_local_id TEXT NOT NULL,
          nim TEXT NOT NULL,
          nama_lengkap TEXT,
          scanned_at TEXT NOT NULL,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          error_message TEXT,
          source TEXT NOT NULL DEFAULT 'barcode',
          sync_attempted INTEGER NOT NULL DEFAULT 0,
          is_verified INTEGER NOT NULL DEFAULT 0,
          verified_at TEXT,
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
        await _createSyncMutationsTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _ensureColumn(
            db,
            'attendance_records',
            'source',
            "TEXT NOT NULL DEFAULT 'barcode'",
          );
          await _createSyncMutationsTable(db);
        }
        if (oldVersion < 3) {
          await _ensureColumn(
            db,
            'presensi_sessions',
            'sync_attempted',
            'INTEGER NOT NULL DEFAULT 0',
          );
          await _ensureColumn(
            db,
            'attendance_records',
            'sync_attempted',
            'INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 5) {
          await _ensureAttendanceVerificationColumns(db);
        }
      },
    );
    return _database!;
  }

  Future<void> _ensureColumn(
    DatabaseExecutor db,
    String table,
    String column,
    String definition,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    if (columns.any((row) => row['name'] == column)) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  Future<void> _ensureAttendanceVerificationColumns(DatabaseExecutor db) async {
    await _ensureColumn(
      db,
      'attendance_records',
      'is_verified',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(db, 'attendance_records', 'verified_at', 'TEXT');
  }

  Future<void> _createSyncMutationsTable(DatabaseExecutor db) => db.execute('''
    CREATE TABLE IF NOT EXISTS sync_mutations (
      operation_id TEXT PRIMARY KEY,
      entity_type TEXT NOT NULL,
      entity_local_id TEXT NOT NULL,
      session_local_id TEXT NOT NULL,
      operation TEXT NOT NULL,
      payload TEXT NOT NULL,
      created_at TEXT NOT NULL,
      UNIQUE(entity_type, entity_local_id)
    )
  ''');
}
