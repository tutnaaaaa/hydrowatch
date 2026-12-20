class Pond {
  final String id;
  final String namaKolam;
  final String? jenisIkan;
  final int? jumlahIkan;
  final double? volumeM3;
  final String? lokasi;

  Pond({
    required this.id,
    required this.namaKolam,
    this.jenisIkan,
    this.jumlahIkan,
    this.volumeM3,
    this.lokasi,
  });

  factory Pond.fromJson(Map<String, dynamic> json) {
    return Pond(
      id: json['id'].toString(),
      namaKolam: (json['nama_kolam'] ?? json['name'] ?? 'Kolam').toString(),
      jenisIkan: (json['jenis_ikan'] ?? json['komoditas'])?.toString(),
      jumlahIkan: json['jumlah_ikan'] != null
          ? int.tryParse(json['jumlah_ikan'].toString())
          : null,
      volumeM3: SensorReading._toDouble(json['volume_m3']),
      lokasi: json['lokasi']?.toString(),
    );
  }
}

class SensorReading {
  final double? temperature;
  final double? tds;
  final double? ph;
  final double? turbidity;
  final DateTime? recordAt;

  SensorReading({
    this.temperature,
    this.tds,
    this.ph,
    this.turbidity,
    this.recordAt,
  });

  static double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  factory SensorReading.fromJson(Map<String, dynamic> json) {
    return SensorReading(
      temperature: _toDouble(json['temperature']),
      tds: _toDouble(json['tds']),
      ph: _toDouble(json['ph']),
      turbidity: _toDouble(json['turbidity']),
      recordAt: json['record_at'] != null
          ? DateTime.tryParse(json['record_at'].toString())?.toLocal()
          : null,
    );
  }
}

class PondAlert {
  final String id;
  final String parameter;
  final String level;
  final String message;
  final String status;
  final DateTime? createdAt;

  PondAlert({
    required this.id,
    required this.parameter,
    required this.level,
    required this.message,
    required this.status,
    this.createdAt,
  });

  factory PondAlert.fromJson(Map<String, dynamic> json) {
    return PondAlert(
      id: json['id'].toString(),
      parameter: (json['parameter'] ?? '').toString(),
      level: (json['level'] ?? 'Waspada').toString(),
      message: (json['message'] ?? '').toString(),
      status: (json['status'] ?? 'baru').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }
}

class HourlyAvg {
  final DateTime? jam;
  final double? avgPh;
  final double? avgTemperature;
  final double? avgTds;
  final double? avgTurbidity;
  final int jumlahData;

  HourlyAvg({
    this.jam,
    this.avgPh,
    this.avgTemperature,
    this.avgTds,
    this.avgTurbidity,
    required this.jumlahData,
  });

  factory HourlyAvg.fromJson(Map<String, dynamic> json) {
    return HourlyAvg(
      jam: json['jam'] != null
          ? DateTime.tryParse(json['jam'].toString())?.toLocal()
          : null,
      avgPh: SensorReading._toDouble(json['avg_ph']),
      avgTemperature: SensorReading._toDouble(json['avg_temperature']),
      avgTds: SensorReading._toDouble(json['avg_tds']),
      avgTurbidity: SensorReading._toDouble(json['avg_turbidity']),
      jumlahData: int.tryParse((json['jumlah_data'] ?? 0).toString()) ?? 0,
    );
  }
}

class DashboardData {
  final Pond pond;
  final SensorReading? latestReading;
  final List<PondAlert> activeAlerts;

  DashboardData({
    required this.pond,
    this.latestReading,
    required this.activeAlerts,
  });

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    final alertsRaw = (json['active_alerts'] as List?) ?? [];
    return DashboardData(
      pond: Pond.fromJson(Map<String, dynamic>.from(json['pond'] as Map)),
      latestReading: json['latest_reading'] != null
          ? SensorReading.fromJson(
              Map<String, dynamic>.from(json['latest_reading'] as Map),
            )
          : null,
      activeAlerts: alertsRaw
          .map((e) => PondAlert.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}