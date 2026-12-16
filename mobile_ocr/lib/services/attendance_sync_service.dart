import '../repositories/attendance_repository.dart';
import 'api_service.dart';

class AttendanceSyncService {
  AttendanceSyncService({AttendanceRepository? attendance, ApiService? api})
    : _attendance = attendance ?? AttendanceRepository(),
      _api = api ?? ApiService();
  final AttendanceRepository _attendance;
  final ApiService _api;

  Future<int> refreshStudentCache() async {
    final students = await _api.fetchMahasiswa();
    await _attendance.cacheMahasiswa(students);
    return students.length;
  }

  Future<int> syncPending() async {
    final payload = await _attendance.pendingPayload();
    if ((payload['sessions'] as List).isEmpty &&
        (payload['mutations'] as List).isEmpty) {
      return 0;
    }
    final data = await _api.syncAttendance(payload);
    await _attendance.applySyncResults(data);
    return [
      data['sessions'] as List? ?? const [],
      data['records'] as List? ?? const [],
      data['mutations'] as List? ?? const [],
    ].fold<int>(
      0,
      (count, results) =>
          count +
          results.where((item) => (item as Map)['status'] == 'synced').length,
    );
  }
}
