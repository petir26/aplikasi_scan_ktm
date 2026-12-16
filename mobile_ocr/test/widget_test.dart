import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:mobile_ocr/core/utils/nim_parser.dart';
import 'package:mobile_ocr/services/api_service.dart';

void main() {
  test('accepts NIM with 8 to 15 digits', () {
    expect(NimParser.isValid('12345678'), isTrue);
    expect(NimParser.isValid('123456789012345'), isTrue);
  });

  test('rejects invalid length and non-digit barcode content', () {
    expect(NimParser.isValid('1234567'), isFalse);
    expect(NimParser.isValid('1234567890123456'), isFalse);
    expect(NimParser.isValid('1234 5678'), isFalse);
    expect(NimParser.isValid('1234A678'), isFalse);
  });

  test('returns student data when the NIM exists on the API', () async {
    final api = ApiService(
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, endsWith('/mahasiswa/2411016210018'));
        return http.Response(
          '{"status":true,"data":{"nim":"2411016210018","nama_lengkap":"Budi","prodi":"Informatika","fakultas":"Teknik","angkatan":2024,"status":"Aktif"}}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final student = await api.fetchMahasiswaDetail('2411016210018');
    expect(student.nim, '2411016210018');
    expect(student.nama, 'Budi');
  });

  test('rejects a NIM missing from the server master data', () async {
    final api = ApiService(
      client: MockClient(
        (_) async => http.Response(
          '{"status":false,"message":"NIM tidak terdaftar dalam database","data":null}',
          404,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );

    await expectLater(
      api.fetchMahasiswaDetail('2411016210999'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'NIM tidak terdaftar dalam database',
        ),
      ),
    );
  });

  test('does not treat an API connection failure as verified', () async {
    final api = ApiService(
      client: MockClient((_) async => throw Exception('connection failed')),
    );

    await expectLater(
      api.fetchMahasiswaDetail('2411016210018'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          contains('NIM belum dapat diverifikasi'),
        ),
      ),
    );
  });
}
