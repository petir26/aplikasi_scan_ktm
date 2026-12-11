import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constants/api_constants.dart';
import '../models/mahasiswa_model.dart';

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ApiService {
  static const _timeout = Duration(seconds: 12);
  Map<String, String> get _headers => {
    'X-API-KEY': ApiConstants.apiKey,
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  Future<List<Mahasiswa>> fetchMahasiswa() async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiConstants.baseUrl}/mahasiswa'),
            headers: _headers,
          )
          .timeout(_timeout);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || body['data'] is! List) {
        throw ApiException(
          body['message']?.toString() ?? 'Data mahasiswa gagal diunduh.',
        );
      }
      return (body['data'] as List)
          .map((item) => Mahasiswa.fromJson(item as Map<String, dynamic>))
          .toList();
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Tidak dapat mengunduh data mahasiswa. Scan offline tetap dapat digunakan.',
      );
    }
  }

  Future<Mahasiswa> verifyMahasiswa(String nim) async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiConstants.baseUrl}/mahasiswa/$nim'),
            headers: _headers,
          )
          .timeout(_timeout);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 ||
          body['status'] != true ||
          body['data'] is! Map<String, dynamic>) {
        throw ApiException(
          body['message']?.toString() ?? 'NIM tidak terdaftar dalam database.',
        );
      }
      return Mahasiswa.fromJson(body['data'] as Map<String, dynamic>);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Tidak dapat memverifikasi NIM ke server. Pastikan API dan jaringan aktif.',
      );
    }
  }

  Future<Map<String, dynamic>> syncAttendance(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConstants.baseUrl}/presensi/sinkronisasi'),
            headers: _headers,
            body: jsonEncode(payload),
          )
          .timeout(_timeout);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || body['data'] is! Map<String, dynamic>) {
        throw ApiException(
          body['message']?.toString() ?? 'Sinkronisasi gagal.',
        );
      }
      return body['data'] as Map<String, dynamic>;
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Belum dapat terhubung ke server. Presensi tetap tersimpan di perangkat.',
      );
    }
  }
}
