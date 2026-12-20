import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/pond_models.dart';
import 'auth_session.dart';

class ApiService {
  static const Duration _timeout = Duration(seconds: 20);

  static String _extractError(http.Response res, String fallback) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {}
    return '$fallback (${res.statusCode})';
  }

  /// Helper aman agar tidak pernah memanggil .map() pada null / undefined
  static List<dynamic> _parseList(String body) {
    if (body.trim().isEmpty) return [];
    final decoded = jsonDecode(body);
    if (decoded is List) return decoded;
    if (decoded is Map) {
      if (decoded['data'] is List) return decoded['data'] as List;
      if (decoded['items'] is List) return decoded['items'] as List;
    }
    return [];
  }

  static Future<List<Pond>> getPonds() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/ponds');
    try {
      final res = await http
          .get(uri, headers: AuthSession.authHeaders())
          .timeout(_timeout);
      if (res.statusCode != 200) {
        throw Exception(_extractError(res, 'Gagal memuat daftar kolam'));
      }
      final list = _parseList(res.body);
      return list
          .where((item) => item != null)
          .map((item) => Pond.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    } on TimeoutException {
      throw Exception('Koneksi ke server melebihi batas waktu (20 detik).');
    }
  }

  static Future<DashboardData> getDashboard(String pondId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/ponds/$pondId/dashboard');
    try {
      final res = await http
          .get(uri, headers: AuthSession.authHeaders())
          .timeout(_timeout);
      if (res.statusCode != 200) {
        throw Exception(_extractError(res, 'Gagal memuat dashboard kolam'));
      }
      final decoded = jsonDecode(res.body);
      final map = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};
      return DashboardData.fromJson(map);
    } on TimeoutException {
      throw Exception('Koneksi ke server melebihi batas waktu (20 detik).');
    }
  }

  static Future<List<HourlyAvg>> getHistory(String pondId,
      {int hours = 24}) async {
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/api/v1/ponds/$pondId/history?hours=$hours',
    );
    try {
      final res = await http
          .get(uri, headers: AuthSession.authHeaders())
          .timeout(_timeout);
      if (res.statusCode != 200) {
        throw Exception(_extractError(res, 'Gagal memuat riwayat sensor'));
      }
      final list = _parseList(res.body);
      return list
          .where((item) => item != null)
          .map((item) =>
              HourlyAvg.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    } on TimeoutException {
      throw Exception('Koneksi ke server melebihi batas waktu (20 detik).');
    }
  }

  static Future<void> resolveAlert({
    required String alertId,
    required String jenisTindakan,
    String? catatan,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/alerts/$alertId/actions');
    try {
      final res = await http
          .post(
            uri,
            headers: AuthSession.authHeaders(jsonContent: true),
            body: jsonEncode({
              'jenis_tindakan': jenisTindakan,
              'catatan': catatan,
            }),
          )
          .timeout(_timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(_extractError(res, 'Gagal menyimpan tindakan'));
      }
    } on TimeoutException {
      throw Exception('Koneksi ke server melebihi batas waktu (20 detik).');
    }
  }

  static Future<Pond> createPond({
    required String namaKolam,
    String? jenisIkan,
    int? jumlahIkan,
    double? volumeM3,
    String? lokasi,
    String? kodeAlat,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/ponds');
    try {
      final res = await http
          .post(
            uri,
            headers: AuthSession.authHeaders(jsonContent: true),
            body: jsonEncode({
              'nama_kolam': namaKolam,
              'jenis_ikan': jenisIkan,
              'jumlah_ikan': jumlahIkan,
              'volume_m3': volumeM3,
              'lokasi': lokasi,
              'kode_alat': kodeAlat,
            }),
          )
          .timeout(_timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(_extractError(res, 'Gagal menambah kolam'));
      }
      return Pond.fromJson(
          Map<String, dynamic>.from(jsonDecode(res.body) as Map));
    } on TimeoutException {
      throw Exception('Koneksi ke server melebihi batas waktu (20 detik).');
    }
  }

  static Future<Pond> updatePond({
    required String pondId,
    required String namaKolam,
    String? jenisIkan,
    int? jumlahIkan,
    double? volumeM3,
    String? lokasi,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/ponds/$pondId');
    try {
      final res = await http
          .put(
            uri,
            headers: AuthSession.authHeaders(jsonContent: true),
            body: jsonEncode({
              'nama_kolam': namaKolam,
              'jenis_ikan': jenisIkan,
              'jumlah_ikan': jumlahIkan,
              'volume_m3': volumeM3,
              'lokasi': lokasi,
            }),
          )
          .timeout(_timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(_extractError(res, 'Gagal memperbarui kolam'));
      }
      return Pond.fromJson(
          Map<String, dynamic>.from(jsonDecode(res.body) as Map));
    } on TimeoutException {
      throw Exception('Koneksi ke server melebihi batas waktu (20 detik).');
    }
  }

  static Future<void> register({
    required String nama,
    required String email,
    String? noHp,
    required String password,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/auth/register');
    try {
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'nama': nama,
              'email': email,
              'no_hp': noHp,
              'password': password,
            }),
          )
          .timeout(_timeout);

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(_extractError(res, 'Gagal mendaftar'));
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final user = Map<String, dynamic>.from(data['user'] as Map);
      AuthSession.setSession(
        newToken: data['token'].toString(),
        newUserId: user['id'].toString(),
        newNama: user['nama'].toString(),
        newEmail: user['email'].toString(),
      );
    } on TimeoutException {
      throw Exception('Koneksi ke server melebihi batas waktu (20 detik).');
    }
  }

  static Future<void> login({
    required String identifier,
    required String password,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/auth/login');
    try {
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'identifier': identifier,
              'password': password,
            }),
          )
          .timeout(_timeout);

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(_extractError(res, 'Gagal masuk'));
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final user = Map<String, dynamic>.from(data['user'] as Map);
      AuthSession.setSession(
        newToken: data['token'].toString(),
        newUserId: user['id'].toString(),
        newNama: user['nama'].toString(),
        newEmail: user['email'].toString(),
      );
    } on TimeoutException {
      throw Exception('Koneksi ke server melebihi batas waktu (20 detik).');
    }
  }

  static Future<List<SensorReading>> getPondLogs(
    String pondId, {
    String? dateStr,
    int limit = 50,
  }) async {
    final query = <String, String>{'limit': '$limit'};
    if (dateStr != null && dateStr.isNotEmpty) {
      query['date_str'] = dateStr;
    }
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/ponds/$pondId/logs')
        .replace(queryParameters: query);
    final res = await http
        .get(uri, headers: AuthSession.authHeaders())
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Gagal memuat log data sensor'));
    }
    final list = _parseList(res.body);
    return list
        .where((e) => e != null)
        .map((e) => SensorReading.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<List<PondAlert>> getAlertHistory(
    String pondId, {
    String? level,
  }) async {
    final query = <String, String>{};
    if (level != null && level.isNotEmpty) {
      query['level'] = level;
    }
    final uri =
        Uri.parse('${ApiConfig.baseUrl}/api/v1/ponds/$pondId/alerts/history')
            .replace(queryParameters: query.isEmpty ? null : query);
    final res = await http
        .get(uri, headers: AuthSession.authHeaders())
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Gagal memuat riwayat notifikasi'));
    }
    final list = _parseList(res.body);
    return list
        .where((e) => e != null)
        .map((e) => PondAlert.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<List<dynamic>> getThresholds(String pondId) async {
    final uri =
        Uri.parse('${ApiConfig.baseUrl}/api/v1/ponds/$pondId/thresholds');
    final res = await http
        .get(uri, headers: AuthSession.authHeaders())
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Gagal memuat pengaturan threshold'));
    }
    final list = _parseList(res.body);
    return list
        .where((e) => e != null)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  static Future<void> updateThresholds(
    String pondId,
    List<dynamic> items,
  ) async {
    final uri =
        Uri.parse('${ApiConfig.baseUrl}/api/v1/ponds/$pondId/thresholds');
    final res = await http
        .put(
          uri,
          headers: AuthSession.authHeaders(jsonContent: true),
          body: jsonEncode(items),
        )
        .timeout(_timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(_extractError(res, 'Gagal menyimpan threshold'));
    }
  }

  static Future<Map<String, dynamic>> getPondPrediction(String pondId) async {
    final uri =
        Uri.parse('${ApiConfig.baseUrl}/api/v1/ponds/$pondId/predict');
    final res = await http
        .get(uri, headers: AuthSession.authHeaders())
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception(_extractError(res, 'Gagal memuat prediksi AI'));
    }
    final decoded = jsonDecode(res.body);
    return decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{};
  }
}