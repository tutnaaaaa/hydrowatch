import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/pond_models.dart';
import '../services/api_service.dart';
import '../theme/hydrowatch_theme.dart';
import '../widgets/hydro_bottom_nav.dart';
import 'dashboard_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

class ReportScreen extends StatefulWidget {
  final String? initialPondId;
  final bool embedded;

  const ReportScreen({
    super.key,
    this.initialPondId,
    this.embedded = false,
  });

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  int _subTab = 0; // 0 = Riwayat, 1 = Notifikasi
  List<Pond> _ponds = [];
  String? _selectedPondId;

  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();

  List<SensorReading> _dailyLogs = [];
  List<PondAlert> _alertHistory = [];
  String _alertFilter = 'SEMUA'; // SEMUA | WASPADA | BAHAYA
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initData();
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
        await _fetchReportData();
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fetchReportData() async {
    if (_selectedPondId == null) return;
    setState(() => _loading = true);
    try {
      final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
      final results = await Future.wait([
        ApiService.getPondLogs(_selectedPondId!, dateStr: dateStr, limit: 50),
        ApiService.getAlertHistory(
          _selectedPondId!,
          level: _alertFilter == 'SEMUA' ? null : _alertFilter,
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _dailyLogs = results[0] as List<SensorReading>;
        _alertHistory = results[1] as List<PondAlert>;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HydroColors.bgSoft,
      extendBody: true,
      body: Column(
        children: [
          // STICKY HEADER DENGAN SWITCHER RIWAYAT / NOTIFIKASI
          CurvedHeader(
            height: 196,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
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
                      if (_ponds.isNotEmpty && _selectedPondId != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: HydroColors.ultraDark.withValues(alpha: 0.6),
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
                                  _fetchReportData();
                                }
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white),
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const HomeScreen()),
                          );
                        },
                      ),
                      const Expanded(
                        child: Text(
                          'Laporan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                  // PILL SWITCHER: RIWAYAT | NOTIFIKASI
                  Container(
                    height: 40,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: HydroColors.ultraDark.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _subTab = 0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: _subTab == 0
                                    ? HydroColors.ultramarine
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'Riwayat',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _subTab = 1),
                            child: Container(
                              decoration: BoxDecoration(
                                color: _subTab == 1
                                    ? HydroColors.ultramarine
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'Notifikasi',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // BODY KONTEN
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                          child: _subTab == 0
                              ? _buildRiwayatTab()
                              : _buildNotifikasiTab(),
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
        currentIndex: 3,
        onTap: (_) {},
      ),
    );
  }

  // ==================== SUB-TAB 1: RIWAYAT DATA ====================
  Widget _buildRiwayatTab() {
    final daysInMonth =
        DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final monthLabel = DateFormat('MMMM yyyy').format(_focusedMonth);
    final rekapDateLabel = DateFormat('d MMMM yyyy').format(_selectedDate);

    // Hitung ringkasan rata-rata harian
    double avgSuhu = 0, avgPh = 0, avgTds = 0, avgTurb = 0;
    if (_dailyLogs.isNotEmpty) {
      avgSuhu = _dailyLogs
              .map((e) => e.temperature ?? 0)
              .reduce((a, b) => a + b) /
          _dailyLogs.length;
      avgPh = _dailyLogs.map((e) => e.ph ?? 0).reduce((a, b) => a + b) /
          _dailyLogs.length;
      avgTds = _dailyLogs.map((e) => e.tds ?? 0).reduce((a, b) => a + b) /
          _dailyLogs.length;
      avgTurb = _dailyLogs
              .map((e) => e.turbidity ?? 0)
              .reduce((a, b) => a + b) /
          _dailyLogs.length;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // KARTU KALENDER GELAP
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: HydroColors.ultraDark,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded,
                        color: Colors.white),
                    onPressed: () {
                      setState(() {
                        _focusedMonth = DateTime(
                            _focusedMonth.year, _focusedMonth.month - 1);
                      });
                    },
                  ),
                  Text(
                    monthLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded,
                        color: Colors.white),
                    onPressed: () {
                      setState(() {
                        _focusedMonth = DateTime(
                            _focusedMonth.year, _focusedMonth.month + 1);
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: daysInMonth,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.05,
                ),
                itemBuilder: (context, i) {
                  final day = i + 1;
                  final date =
                      DateTime(_focusedMonth.year, _focusedMonth.month, day);
                  final isSelected = DateUtils.isSameDay(date, _selectedDate);

                  return GestureDetector(
                    onTap: () {
                      setState(() => _selectedDate = date);
                      _fetchReportData();
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? HydroColors.iceBlue
                            : HydroColors.fieldFill,
                        borderRadius: BorderRadius.circular(6),
                        border: const Border(
                          bottom: BorderSide(
                            color: HydroColors.safeGreen,
                            width: 3,
                          ),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$day',
                        style: const TextStyle(
                          color: HydroColors.ultraDark,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // REKAP TANGGAL
        Text(
          'Rekap $rekapDateLabel',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: HydroColors.ultraDark,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: HydroColors.ultraDark,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: HydroColors.safeGreen,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  _dailyLogs.isEmpty
                      ? 'BELUM ADA DATA TERCATAT'
                      : 'TERCATAT ${_dailyLogs.length} DATA SENSOR',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              if (_dailyLogs.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _MiniStat('Avg Suhu', '${avgSuhu.toStringAsFixed(1)}°C'),
                    _MiniStat('Avg pH', avgPh.toStringAsFixed(2)),
                    _MiniStat('Avg TDS', '${avgTds.toStringAsFixed(0)} ppm'),
                    _MiniStat('Avg Turb', '${avgTurb.toStringAsFixed(1)} NTU'),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        // LOG DATA SENSOR (TABEL)
        const Text(
          'Log Data Sensor',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: HydroColors.ultraDark,
          ),
        ),
        const SizedBox(height: 8),
        Container(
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
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: HydroColors.ultramarine,
                  borderRadius: BorderRadius.circular(8),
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
                        child: Text('Turb',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12))),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              if (_dailyLogs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'Tidak ada log sensor pada tanggal ini.',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                )
              else
                ..._dailyLogs.take(15).map((log) {
                  final jam = log.recordAt != null
                      ? DateFormat('HH:mm').format(log.recordAt!)
                      : '--:--';
                  return Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                                '${log.tds?.toStringAsFixed(0) ?? '-'}',
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12))),
                        Expanded(
                            flex: 2,
                            child: Text(
                                '${log.turbidity?.toStringAsFixed(0) ?? '-'}',
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12))),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // TOMBOL UNDUH LAPORAN
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Menyiapkan ekspor laporan $rekapDateLabel (${_dailyLogs.length} baris)...',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.download_rounded),
            label: const Text(
              'Unduh Laporan Harian (PDF / CSV)',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: HydroColors.cyanDrop,
              foregroundColor: HydroColors.ultraDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==================== SUB-TAB 2: RIWAYAT NOTIFIKASI ====================
  Widget _buildNotifikasiTab() {
    final pondName = _ponds
            .where((p) => p.id == _selectedPondId)
            .map((p) => p.namaKolam)
            .firstOrNull ??
        'Kolam';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // FILTER CHIPS: SEMUA | WASPADA | BAHAYA
        Row(
          children: ['SEMUA', 'WASPADA', 'BAHAYA'].map((f) {
            final selected = _alertFilter == f;
            return Padding(
              padding: const EdgeInsets.only(right: 10),
              child: GestureDetector(
                onTap: () {
                  setState(() => _alertFilter = f);
                  _fetchReportData();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? HydroColors.ultramarine : Colors.grey[600],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    f,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        if (_alertHistory.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: HydroColors.ultraDark,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Belum ada riwayat notifikasi untuk filter ini.',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          )
        else
          ..._alertHistory.map((a) {
            final dt = a.createdAt;
            final dateHeading = dt != null
                ? DateFormat('EEEE, d MMMM yyyy').format(dt)
                : 'Tanggal tidak tercatat';
            final jamStr =
                dt != null ? DateFormat('HH.mm').format(dt) : '--.--';
            final isDanger = a.level.toLowerCase() == 'bahaya';

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(color: Colors.black26),
                Text(
                  dateHeading,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: HydroColors.ultraDark,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: HydroColors.ultraDark,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Column(
                        children: [
                          Container(
                            width: 48,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isDanger
                                  ? Colors.redAccent
                                  : HydroColors.warnYellow,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              isDanger
                                  ? Icons.dangerous_outlined
                                  : Icons.warning_amber_rounded,
                              color: isDanger
                                  ? Colors.white
                                  : HydroColors.ultraDark,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            jamStr,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$pondName ${a.level.toUpperCase()}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              a.message,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  const _MiniStat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13)),
      ],
    );
  }
}