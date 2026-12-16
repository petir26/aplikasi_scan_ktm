class AttendanceRecord {
  const AttendanceRecord({
    required this.localId,
    required this.sessionLocalId,
    required this.nim,
    this.namaLengkap,
    required this.scannedAt,
    required this.syncStatus,
    this.errorMessage,
    this.source = 'barcode',
    this.attendanceVerified = false,
    this.verifiedAt,
  });
  final String localId;
  final String sessionLocalId;
  final String nim;
  final String? namaLengkap;
  final String scannedAt;
  final String syncStatus;
  final String? errorMessage;
  final String source;
  final bool attendanceVerified;
  final String? verifiedAt;

  factory AttendanceRecord.fromMap(Map<String, Object?> map) =>
      AttendanceRecord(
        localId: map['local_id']! as String,
        sessionLocalId: map['session_local_id']! as String,
        nim: map['nim']! as String,
        namaLengkap: map['nama_lengkap'] as String?,
        scannedAt: map['scanned_at']! as String,
        syncStatus: map['sync_status']! as String,
        errorMessage: map['error_message'] as String?,
        source: map['source'] as String? ?? 'barcode',
        attendanceVerified: (map['is_verified'] as int? ?? 0) == 1,
        verifiedAt: map['verified_at'] as String?,
      );

}

class ScanResult {
  const ScanResult({required this.record, required this.isDuplicate});
  final AttendanceRecord record;
  final bool isDuplicate;
}
