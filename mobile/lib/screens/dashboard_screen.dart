import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models/pond_models.dart';
import '../services/api_service.dart';
import '../theme/hydrowatch_theme.dart';
import '../widgets/hydro_bottom_nav.dart';
import 'home_screen.dart';
import 'main_shell_screen.dart';

class DashboardScreen extends StatefulWidget {
  final String? initialPondId;
  final bool embedded;

  const DashboardScreen({
    super.key,
    this.initialPondId,
    this.embedded = false,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Pond> _ponds = [];
  String? _selectedPondId;
  DashboardData? _dashboard;
  List<HourlyAvg> _hourlyHistory = [];
  List<SensorReading> _recentLogs = [];
  List<dynamic> _thresholds = [];

  bool _loading = true;
  bool _isFetching = false;
  bool _showDetailView = false; // false = Status Kolam, true = Detail Analisis
  int _selectedHours = 12; // 12 atau 24
  String _selectedParam = 'tds'; // suhu | ph | tds | turbidity
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _initData();
    _timer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _refreshData(silent: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    setState(() => _loading = true);
    try {
      final ponds = await ApiService.getPonds();
      if (!mounted) return;
      final pondId = widget.initialPondId ??
          (ponds.isNotEmpty ? ponds.first.id : null);
      setState(() {
        _ponds = ponds;
        _selectedPondId = pondId;
      });
      if (pondId != null) {
        await _refreshData();
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

Future<void> _refreshData({bool silent = false}) async {
    if (_selectedPondId == null || _isFetching) return;
    _isFetching = true;
    if (!silent && mounted) setState(() => _loading = true);

    try {
      final results = await Future.wait([
        ApiService.getDashboard(_selectedPondId!),
        ApiService.getHistory(_selectedPondId!, hours: _selectedHours),
        ApiService.getPondLogs(_selectedPondId!, limit: 15),
        ApiService.getThresholds(_selectedPondId!),
      ]);

      if (!mounted) return;

      final rawThresholds = results[3];
      final safeThresholds = rawThresholds is List
          ? rawThresholds
              .where((e) => e != null)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : [];

      setState(() {
        _dashboard = results[0] as DashboardData?;
        _hourlyHistory = (results[1] as List<HourlyAvg>?) ?? [];
        _recentLogs = (results[2] as List<SensorReading>?) ?? [];
        _thresholds = safeThresholds;
        _loading = false;
      });
    } catch (e, st) {
      debugPrint('Error _refreshData: $e\n$st');
      if (mounted) setState(() => _loading = false);
    } finally {
      _isFetching = false;
    }
  }

  Pond? get _currentPond {
    if (_selectedPondId == null) return null;
    for (final p in _ponds) {
      if (p.id == _selectedPondId) return p;
    }
    return null;
  }

  String get _overallStatus {
    final alerts = _dashboard?.activeAlerts ?? [];
    if (alerts.any((a) => a.level.toLowerCase() == 'bahaya')) return 'BAHAYA';
    if (alerts.isNotEmpty) return 'WASPADA';
    return 'AMAN';
  }

  double get _riskScore {
    final alerts = _dashboard?.activeAlerts ?? [];
    if (alerts.any((a) => a.level.toLowerCase() == 'bahaya')) return 84.5;
    if (alerts.isNotEmpty) return 42.0;
    return 1.2;
  }

  Color _paramStatusColor(String paramKey) {
    final alerts = _dashboard?.activeAlerts ?? [];
    for (final a in alerts) {
      if (a.parameter.toLowerCase().contains(paramKey)) {
        return a.level.toLowerCase() == 'bahaya'
            ? Colors.redAccent
            : HydroColors.warnYellow;
      }
    }
    return HydroColors.safeGreen;
  }

  String _formatHourBucket(dynamic rawBucket) {
    if (rawBucket == null) return '';
    if (rawBucket is DateTime) {
      return DateFormat('HH:mm').format(rawBucket.toLocal());
    }
    final parsed = DateTime.tryParse(rawBucket.toString());
    if (parsed != null) {
      return DateFormat('HH:mm').format(parsed.toLocal());
    }
    final str = rawBucket.toString();
    return str.length >= 5 ? str.substring(0, 5) : str;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HydroColors.bgSoft,
      extendBody: true,
      body: Column(
        children: [
          _showDetailView ? _buildDetailHeader() : _buildOverviewHeader(),
          Expanded(
            child: _loading && _dashboard == null
                ? const Center(child: CircularProgressIndicator())
                : _selectedPondId == null
                    ? const Center(
                        child: Text(
                          'Belum ada kolam terdaftar.',
                          style: TextStyle(
                            color: HydroColors.ultraDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => _refreshData(),
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 680),
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 16, 20, 115),
                                child: _showDetailView
                                    ? _buildDetailBody()
                                    : _buildOverviewBody(),
                              ),
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
      bottomNavigationBar: widget.embedded
          ? null
          : HydroBottomNav(
              currentIndex: 1,
              onTap: (index) {
                if (index == 0) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const HomeScreen()),
                  );
                }
              },
            ),
    );
  }

  // =========================================================================
  // HEADER 1: STATUS KOLAM (OVERVIEW)
  // =========================================================================
  Widget _buildOverviewHeader() {
    final pondName = (_currentPond?.namaKolam ?? 'KOLAM 1').toUpperCase();
    final status = _overallStatus;
    final badgeColor = status == 'BAHAYA'
        ? Colors.redAccent
        : (status == 'WASPADA'
            ? HydroColors.warnYellow
            : HydroColors.safeGreen);
    final badgeTextColor =
        status == 'BAHAYA' ? Colors.white : HydroColors.ultraDark;
    final subtitle = status == 'AMAN'
        ? 'kondisi kolam anda saat ini sudah optimal.'
        : (status == 'WASPADA'
            ? 'terdeteksi parameter mendekati batas ambang.'
            : 'peringatan kritis! segera lakukan tindakan.');

    return CurvedHeader(
      height: 215,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: const [
                    HydroDropLogo(size: 30),
                    SizedBox(width: 8),
                    Text(
                      'Hydro Watch',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (_ponds.length > 1 && _selectedPondId != null)
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: HydroColors.ultraDark.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: HydroColors.iceBlue.withValues(alpha: 0.4),
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedPondId,
                        dropdownColor: HydroColors.ultraDark,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        iconEnabledColor: Colors.white,
                        items: _ponds
                            .map((p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text(p.namaKolam),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedPondId = val);
                            _refreshData();
                          }
                        },
                      ),
                    ),
                  ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: Colors.white, size: 24),
                  onPressed: () {
                    final shell =
                        context.findAncestorStateOfType<MainShellScreenState>();
                    if (shell != null) {
                      shell.switchTab(0);
                    } else if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                ),
                Flexible(
                  child: Text(
                    'STATUS $pondName',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: badgeTextColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              'Skor Risiko : ${_riskScore.toStringAsFixed(1)}%',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // BODY 1: 4 KARTU SENSOR + GRAFIK AREA + TOMBOL LIHAT DETAIL ANALISIS
  // =========================================================================
  Widget _buildOverviewBody() {
    final r = _dashboard?.latestReading;
    final suhuVal =
        r?.temperature != null ? '${r!.temperature!.toStringAsFixed(2)}° C' : '--° C';
    final phVal = r?.ph != null ? r!.ph!.toStringAsFixed(1) : '--';
    final tdsVal =
        r?.tds != null ? '${r!.tds!.toStringAsFixed(0)} PPM' : '-- PPM';
    final turbVal = r?.turbidity != null
        ? '${r!.turbidity!.toStringAsFixed(0)} NTU'
        : '-- NTU';

    // Ambil data murni dari _hourlyHistory saja
    final areaPoints = _hourlyHistory
        .map((h) => h.avgTds ?? h.avgTemperature ?? h.avgPh ?? h.avgTurbidity)
        .whereType<double>()
        .toList();

    return Column(
      children: [
        // BARIS 1: SUHU & pH
        Row(
          children: [
            Expanded(
              child: _SensorMetricCard(
                label: 'Suhu',
                value: suhuVal,
                dotColor: _paramStatusColor('temp'),
                iconWidget: const Icon(Icons.thermostat_rounded,
                    color: HydroColors.ultraDark, size: 30),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SensorMetricCard(
                label: 'pH',
                value: phVal,
                dotColor: _paramStatusColor('ph'),
                iconWidget: const Text(
                  'pH',
                  style: TextStyle(
                    color: HydroColors.ultraDark,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // BARIS 2: TDS & TURBIDITAS
        Row(
          children: [
            Expanded(
              child: _SensorMetricCard(
                label: 'TDS',
                value: tdsVal,
                dotColor: _paramStatusColor('tds'),
                iconWidget: const Text(
                  'TDS',
                  style: TextStyle(
                    color: HydroColors.ultraDark,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SensorMetricCard(
                label: 'Turbiditas',
                value: turbVal,
                dotColor: _paramStatusColor('turb'),
                iconWidget: const Icon(Icons.water_drop_outlined,
                    color: HydroColors.ultraDark, size: 28),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // KARTU TREN PARAMETER (AREA CHART 12 JAM TERAKHIR)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: HydroColors.ultraDark,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tren Parameter',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Text(
                '(12 Jam Terakhir)',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 14),
            SizedBox(
                height: 120,
                width: double.infinity,
                child: areaPoints.length < 2
                    ? const Center(
                        child: Text(
                          'Data tren per jam belum tersedia.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      )
                    : CustomPaint(
                        painter: _AreaTrendPainter(values: areaPoints),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // TOMBOL LIHAT DETAIL ANALISIS
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: () {
              setState(() => _showDetailView = true);
              _refreshData(silent: true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: HydroColors.ultraDark,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'LIHAT DETAIL ANALISIS',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // HEADER 2: DETAIL ANALISIS KOLAM ANDA (12 JAM / 24 JAM)
  // =========================================================================
  Widget _buildDetailHeader() {
    return CurvedHeader(
      height: 185,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: const [
                HydroDropLogo(size: 30),
                SizedBox(width: 8),
                Text(
                  'Hydro Watch',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: Colors.white, size: 26),
                  onPressed: () => setState(() => _showDetailView = false),
                ),
                const Expanded(
                  child: Text(
                    'Detail Analisis Kolam Anda',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            // PILL SWITCHER: 12 JAM | 24 JAM
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [12, 24].map((hrs) {
                final active = _selectedHours == hrs;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _selectedHours = hrs);
                      _refreshData();
                    },
                    child: Container(
                      width: 118,
                      height: 34,
                      decoration: BoxDecoration(
                        color: HydroColors.ultraDark,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: active ? Colors.white : Colors.transparent,
                          width: 1.8,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$hrs Jam',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // BODY 2: FILTER PARAMETER + LINE CHART + MAX/MIN/AVG + PREDIKSI AI + LOG
  // =========================================================================
  Widget _buildDetailBody() {
    final paramChips = const [
      (key: 'suhu', label: 'Suhu', unit: '°C'),
      (key: 'ph', label: 'pH', unit: ''),
      (key: 'tds', label: 'TDS', unit: 'ppm'),
      (key: 'turbidity', label: 'Turbiditas', unit: 'NTU'),
    ];

    final currentMeta =
        paramChips.firstWhere((e) => e.key == _selectedParam);

   // Ambil rangkaian nilai & label jam dari _hourlyHistory
    final series = <({double val, String jam})>[];
    for (int i = 0; i < _hourlyHistory.length; i++) {
      final h = _hourlyHistory[i];
      double? v;
      if (_selectedParam == 'suhu') v = h.avgTemperature;
      if (_selectedParam == 'ph') v = h.avgPh;
      if (_selectedParam == 'tds') v = h.avgTds;
      if (_selectedParam == 'turbidity') v = h.avgTurbidity;
      if (v != null) {
        // Menggunakan nomor urut jam jika nama field waktu di HourlyAvg berbeda
        final jam = '${(i + 1).toString().padLeft(2, '0')}:00';
        series.add((val: v, jam: jam));
      }
    }

    // Hitung Max, Min, Avg
    double maxVal = 0, minVal = 0, avgVal = 0;
    String maxJam = '--:--', minJam = '--:--';
    if (series.isNotEmpty) {
      var maxItem = series.first;
      var minItem = series.first;
      double sum = 0;
      for (final item in series) {
        sum += item.val;
        if (item.val > maxItem.val) maxItem = item;
        if (item.val < minItem.val) minItem = item;
      }
      maxVal = maxItem.val;
      maxJam = maxItem.jam;
      minVal = minItem.val;
      minJam = minItem.jam;
      avgVal = sum / series.length;
    }

    // Ambil garis batas Minimal & Maksimal dari thresholds database
    double? thresholdMin;
    double? thresholdMax;
    for (final t in _thresholds) {
      final p = t['parameter'].toString().toLowerCase();
      if ((_selectedParam == 'suhu' && p.contains('temp')) ||
          p.contains(_selectedParam)) {
        thresholdMin = (t['waspada_min'] as num?)?.toDouble();
        thresholdMax = (t['waspada_max'] as num?)?.toDouble();
        break;
      }
    }

    String fmtVal(double v) {
      final numStr = _selectedParam == 'tds'
          ? v.toStringAsFixed(0)
          : v.toStringAsFixed(1);
      return currentMeta.unit.isEmpty ? numStr : '$numStr ${currentMeta.unit}';
    }

    String aiText =
        'Parameter ${currentMeta.label} berada dalam tren stabil dalam $_selectedHours jam terakhir. Pertahankan jadwal aerasi dan pemberian pakan.';
    if (series.length >= 2) {
      final diff = series.last.val - series.first.val;
      if (diff > 0 && thresholdMax != null && series.last.val > thresholdMax * 0.9) {
        aiText =
            'Mendeteksi tren kenaikan ${currentMeta.label} (+${diff.toStringAsFixed(1)} ${currentMeta.unit}). Disarankan mengaktifkan aerator atau sirkulasi air lebih awal.';
      } else if (diff < 0 && thresholdMin != null && series.last.val < thresholdMin * 1.1) {
        aiText =
            'Mendeteksi tren penurunan ${currentMeta.label} (${diff.toStringAsFixed(1)} ${currentMeta.unit}). Disarankan memeriksa kualitas air dan aerator sekunder.';
      }
    }

    return Column(
      children: [
        // 4 FILTER PILL: SUHU | pH | TDS | TURBIDITAS
        Row(
          children: paramChips.map((chip) {
            final selected = _selectedParam == chip.key;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: GestureDetector(
                  onTap: () => setState(() => _selectedParam = chip.key),
                  child: Container(
                    height: 32,
                    decoration: BoxDecoration(
                      color: HydroColors.ultraDark,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected
                            ? HydroColors.safeGreen
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      chip.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),

        // GRAFIK GARIS TREN PARAMETER DENGAN GARIS MINIMAL & MAKSIMAL
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: HydroColors.ultraDark,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tren Parameter',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '($_selectedHours Jam Terakhir)',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 165,
                width: double.infinity,
                child: CustomPaint(
                  painter: _DetailLineChartPainter(
                    points: series,
                    unit: currentMeta.unit,
                    maxThreshold: thresholdMax,
                    minThreshold: thresholdMin,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3 KARTU STATISTIK: MAX | MIN | AVG
        Row(
          children: [
            Expanded(
              child: _StatSummaryBox(
                title: 'Max:',
                value: series.isEmpty ? '--' : fmtVal(maxVal),
                sub: maxJam,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatSummaryBox(
                title: 'Min:',
                value: series.isEmpty ? '--' : fmtVal(minVal),
                sub: minJam,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatSummaryBox(
                title: 'Avg:',
                value: series.isEmpty ? '--' : fmtVal(avgVal),
                sub: '',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // KARTU PREDIKSI AI
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: HydroColors.ultraDark,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.8),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'AI',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Prediksi AI',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      aiText,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // TABEL LOG RIWAYAT DATA SENSOR
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: HydroColors.ultraDark,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Log Riwayat Data Sensor',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: HydroColors.ultramarine,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    Expanded(
                        flex: 2,
                        child: Text('Jam',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12))),
                    Expanded(
                        flex: 2,
                        child: Text('Suhu',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12))),
                    Expanded(
                        flex: 2,
                        child: Text('pH',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12))),
                    Expanded(
                        flex: 2,
                        child: Text('TDS',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12))),
                    Expanded(
                        flex: 2,
                        child: Text('Status',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12))),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              if (_recentLogs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                    child: Text(
                      'Belum ada riwayat pembacaan sensor.',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                )
              else
                ..._recentLogs.take(6).map((log) {
                  final jam = log.recordAt != null
                      ? DateFormat('HH:mm').format(log.recordAt!.toLocal())
                      : '--:--';
                  return Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                            flex: 2,
                            child: Text(jam,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12))),
                        Expanded(
                            flex: 2,
                            child: Text(
                                '${log.temperature?.toStringAsFixed(1) ?? '-'}°C',
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12))),
                        Expanded(
                            flex: 2,
                            child: Text(log.ph?.toStringAsFixed(1) ?? '-',
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12))),
                        Expanded(
                            flex: 2,
                            child: Text(
                                '${log.tds?.toStringAsFixed(0) ?? '-'} ppm',
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12))),
                        Expanded(
                            flex: 2,
                            child: Text(
                              _overallStatus == 'AMAN' ? 'Aman' : _overallStatus,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 12),
                            )),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}

// ===========================================================================
// WIDGET & PAINTER PENDUKUNG
// ===========================================================================

class _SensorMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final Color dotColor;
  final Widget iconWidget;

  const _SensorMetricCard({
    required this.label,
    required this.value,
    required this.dotColor,
    required this.iconWidget,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HydroColors.ultraDark,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: HydroColors.fieldFill,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: iconWidget,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatSummaryBox extends StatelessWidget {
  final String title;
  final String value;
  final String sub;

  const _StatSummaryBox({
    required this.title,
    required this.value,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 82,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: HydroColors.ultraDark,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              sub,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}

class _AreaTrendPainter extends CustomPainter {
  final List<double> values;
  _AreaTrendPainter({required this.values});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV) == 0 ? 1.0 : (maxV - minV);

    final linePath = Path();
    final fillPath = Path();

    for (int i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = (values[i] - minV) / range;
      final y = size.height - (norm * (size.height * 0.78) + size.height * 0.12);

      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xCC2146B8), Color(0x55162E82)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final linePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(linePath, linePaint);
  }

  @override
  bool shouldRepaint(covariant _AreaTrendPainter oldDelegate) =>
      oldDelegate.values != values;
}

class _DetailLineChartPainter extends CustomPainter {
  final List<({double val, String jam})> points;
  final String unit;
  final double? maxThreshold;
  final double? minThreshold;

  _DetailLineChartPainter({
    required this.points,
    required this.unit,
    this.maxThreshold,
    this.minThreshold,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 34.0;
    const bottomPad = 20.0;
    const topPad = 14.0;
    final chartW = size.width - leftPad - 16;
    final chartH = size.height - topPad - bottomPad;

    final axisPaint = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1;

    canvas.drawLine(
        Offset(leftPad, topPad), Offset(leftPad, topPad + chartH), axisPaint);
    canvas.drawLine(Offset(leftPad, topPad + chartH),
        Offset(leftPad + chartW, topPad + chartH), axisPaint);

    final allVals = <double>[
      ...points.map((e) => e.val),
      if (maxThreshold != null) maxThreshold!,
      if (minThreshold != null) minThreshold!,
    ];
    if (allVals.isEmpty) return;

    final minV = math.min(0.0, allVals.reduce(math.min));
    final maxV = allVals.reduce(math.max) * 1.1;
    final span = (maxV - minV) == 0 ? 1.0 : (maxV - minV);

    double toY(double v) => topPad + chartH - ((v - minV) / span) * chartH;

    for (int i = 0; i <= 3; i++) {
      final val = minV + (span * i / 3);
      final y = toY(val);
      final tp = TextPainter(
        text: TextSpan(
          text: val.toStringAsFixed(0),
          style: const TextStyle(color: Colors.white70, fontSize: 9.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 5, y - tp.height / 2));
    }

    if (maxThreshold != null) {
      final yMax = toY(maxThreshold!);
      canvas.drawLine(
        Offset(leftPad, yMax),
        Offset(leftPad + chartW, yMax),
        Paint()
          ..color = Colors.redAccent
          ..strokeWidth = 1.4,
      );
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Maksimal',
          style: TextStyle(color: Colors.redAccent, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad + 4, yMax + 2));
    }

    if (minThreshold != null) {
      final yMin = toY(minThreshold!);
      canvas.drawLine(
        Offset(leftPad, yMin),
        Offset(leftPad + chartW, yMin),
        Paint()
          ..color = HydroColors.safeGreen
          ..strokeWidth = 1.4,
      );
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Minimal',
          style: TextStyle(color: HydroColors.safeGreen, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad + 4, yMin + 2));
    }

    if (points.isEmpty) return;

    final path = Path();
    final dotPaint = Paint()..color = Colors.white;
    final linePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? leftPad + chartW / 2
          : leftPad + (i / (points.length - 1)) * chartW;
      final y = toY(points[i].val);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 3.2, dotPaint);

      if (i == 0 || i == points.length - 1 || i == points.length ~/ 2) {
        final tp = TextPainter(
          text: TextSpan(
            text: points[i].jam,
            style: const TextStyle(color: Colors.white70, fontSize: 9),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, topPad + chartH + 4));
      }
    }

    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _DetailLineChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.maxThreshold != maxThreshold ||
      oldDelegate.minThreshold != minThreshold;
}