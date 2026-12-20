import 'package:flutter/material.dart';
import '../models/pond_models.dart';
import '../services/api_service.dart';
import '../theme/hydrowatch_theme.dart';
import '../widgets/hydro_bottom_nav.dart';
import 'main_shell_screen.dart';

class AiPredictionScreen extends StatefulWidget {
  final bool embedded;
  const AiPredictionScreen({super.key, this.embedded = false});

  @override
  State<AiPredictionScreen> createState() => _AiPredictionScreenState();
}

class _AiPredictionScreenState extends State<AiPredictionScreen> {
  List<Pond> _ponds = [];
  String? _selectedPondId;
  List<Map<String, dynamic>> _steps = [];
  int _selectedStepIndex = 1; // Default di 4 Jam seperti desain AI AMAN.png
  bool _loading = true;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final ponds = await ApiService.getPonds();
      if (!mounted) return;
      final pondId = ponds.isNotEmpty ? ponds.first.id : null;
      setState(() {
        _ponds = ponds;
        _selectedPondId = pondId;
      });
      if (pondId != null) {
        await _loadPrediction(pondId);
      } else {
        setState(() => _loading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _errorMsg = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _loadPrediction(String pondId) async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final data = await ApiService.getPondPrediction(pondId);
      if (!mounted) return;
      final rawSteps = data['steps'] is List ? data['steps'] as List : [];
      final parsedSteps = rawSteps
          .where((e) => e != null)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      setState(() {
        _steps = parsedSteps;
        if (_selectedStepIndex >= _steps.length) {
          _selectedStepIndex = _steps.isNotEmpty ? 0 : 0;
        }
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _errorMsg = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Color _statusBannerColor(String status) {
    switch (status.toUpperCase()) {
      case 'BAHAYA':
        return Colors.redAccent;
      case 'WASPADA':
        return HydroColors.warnYellow;
      default:
        return const Color(0xFF1E9E63); // Hijau banner sesuai desain AI AMAN
    }
  }

  Color _statusDotColor(String? status) {
    switch ((status ?? 'AMAN').toUpperCase()) {
      case 'BAHAYA':
        return Colors.redAccent;
      case 'WASPADA':
        return HydroColors.warnYellow;
      default:
        return HydroColors.safeGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentStep =
        _steps.isNotEmpty ? _steps[_selectedStepIndex] : <String, dynamic>{};
    final status = (currentStep['status'] ?? 'AMAN').toString().toUpperCase();
    final riskScore = (currentStep['risk_score'] as num?)?.toDouble() ?? 1.2;
    final bannerColor = _statusBannerColor(status);
    final isDarkBannerText = status != 'BAHAYA';

    return Scaffold(
      backgroundColor: HydroColors.bgSoft,
      extendBody: true,
      body: Column(
        children: [
          // HEADER MELENGKUNG
          CurvedHeader(
            height: 155,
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
                                  _loadPrediction(val);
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
                            color: Colors.white, size: 26),
                        onPressed: () {
                          final shell = context
                              .findAncestorStateOfType<MainShellScreenState>();
                          if (shell != null) {
                            shell.switchTab(0);
                          }
                        },
                      ),
                      const Expanded(
                        child: Text(
                          'AI Prediction',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // BODY
          Expanded(
            child: _loading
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
                    : _errorMsg != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _errorMsg!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: HydroColors.ultraDark,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  ElevatedButton(
                                    onPressed: () =>
                                        _loadPrediction(_selectedPondId!),
                                    child: const Text('Coba Lagi'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () => _loadPrediction(_selectedPondId!),
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 680),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        20, 14, 20, 115),
                                    child: Column(
                                      children: [
                                        // 1. KARTU PENILAIAN RISIKO (AMAN / WASPADA / BAHAYA)
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 18, vertical: 16),
                                          decoration: BoxDecoration(
                                            color: bannerColor,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                'PENILAIAN RISIKO (${currentStep['hours_ahead'] ?? 0} JAM)\n($status)',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: isDarkBannerText
                                                      ? HydroColors.ultraDark
                                                      : Colors.white,
                                                  fontSize: 16.5,
                                                  fontWeight: FontWeight.w900,
                                                  height: 1.2,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                'RISK SCORE : ${riskScore.toStringAsFixed(1)}%',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 22,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: 0.4,
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              GestureDetector(
                                                onTap: () => _loadPrediction(
                                                    _selectedPondId!),
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 18,
                                                      vertical: 9),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        HydroColors.ultraDark,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                  ),
                                                  child: const Text(
                                                    'Model AI Kematian Ikan (Aktif)',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 13.5,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 14),

                                        // 2. KARTU SLIDER TIMELINE PER 4 JAM (0..24 JAM)
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.fromLTRB(
                                              14, 14, 14, 12),
                                          decoration: BoxDecoration(
                                            color: HydroColors.ultraDark,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                'probabilitas risiko untuk 24 jam ke depan (${currentStep['time_label'] ?? ''})',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              _FourHourTimelineBar(
                                                steps: _steps,
                                                selectedIndex:
                                                    _selectedStepIndex,
                                                onSelect: (idx) => setState(() =>
                                                    _selectedStepIndex = idx),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 14),

                                        // 3. KARTU PARAMETER 1: SUHU
                                        _PredictionParamCard(
                                          title:
                                              currentStep['temperature_title']
                                                      ?.toString() ??
                                                  'Suhu',
                                          subtitle:
                                              currentStep['temperature_desc']
                                                      ?.toString() ??
                                                  '-',
                                          statusColor: _statusDotColor(
                                              currentStep['temperature_status']
                                                  ?.toString()),
                                          iconWidget: const Icon(
                                            Icons.thermostat_rounded,
                                            color: HydroColors.ultraDark,
                                            size: 32,
                                          ),
                                        ),
                                        const SizedBox(height: 12),

                                        // 4. KARTU PARAMETER 2: pH
                                        _PredictionParamCard(
                                          title: currentStep['ph_title']
                                                  ?.toString() ??
                                              'Panduan AI',
                                          subtitle: currentStep['ph_desc']
                                                  ?.toString() ??
                                              '-',
                                          statusColor: _statusDotColor(
                                              currentStep['ph_status']
                                                  ?.toString()),
                                          iconWidget: const Text(
                                            'pH',
                                            style: TextStyle(
                                              color: HydroColors.ultraDark,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 22,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),

                                        // 5. KARTU PARAMETER 3: TDS
                                        _PredictionParamCard(
                                          title: currentStep['tds_title']
                                                  ?.toString() ??
                                              'TDS',
                                          subtitle: currentStep['tds_desc']
                                                  ?.toString() ??
                                              '-',
                                          statusColor: _statusDotColor(
                                              currentStep['tds_status']
                                                  ?.toString()),
                                          iconWidget: const Text(
                                            'TDS',
                                            style: TextStyle(
                                              color: HydroColors.ultraDark,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 17,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),

                                        // 6. KARTU PARAMETER 4: KEKERUHAN / TURBIDITAS
                                        _PredictionParamCard(
                                          title: currentStep['turbidity_title']
                                                  ?.toString() ??
                                              'Kekeruhan Optimal',
                                          subtitle:
                                              currentStep['turbidity_desc']
                                                      ?.toString() ??
                                                  '-',
                                          statusColor: _statusDotColor(
                                              currentStep['turbidity_status']
                                                  ?.toString()),
                                          iconWidget: const Icon(
                                            Icons.water_drop_outlined,
                                            color: HydroColors.ultraDark,
                                            size: 30,
                                          ),
                                        ),
                                      ],
                                    ),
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
          : HydroBottomNav(currentIndex: 2, onTap: (_) {}),
    );
  }
}

class _FourHourTimelineBar extends StatelessWidget {
  final List<Map<String, dynamic>> steps;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _FourHourTimelineBar({
    required this.steps,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();

    return Row(
      children: List.generate(steps.length, (i) {
        final hrs = steps[i]['hours_ahead'] ?? (i * 4);
        final isSelected = i == selectedIndex;
        return Expanded(
          child: GestureDetector(
            onTap: () => onSelect(i),
            behavior: HitTestBehavior.opaque,
            child: Column(
              children: [
                SizedBox(
                  height: 24,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Garis horizontal penghubung
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 3.5,
                              color: i == 0
                                  ? Colors.transparent
                                  : Colors.white70,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 3.5,
                              color: i == steps.length - 1
                                  ? Colors.transparent
                                  : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                      // Titik / Tick Mark
                      if (isSelected)
                        Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            color: Color(0xFF6B8AFF),
                            shape: BoxShape.circle,
                          ),
                        )
                      else
                        Container(
                          width: 3.5,
                          height: 15,
                          color: Colors.white70,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$hrs Jam',
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.white70,
                    fontSize: 10.5,
                    fontWeight:
                        isSelected ? FontWeight.w900 : FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _PredictionParamCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color statusColor;
  final Widget iconWidget;

  const _PredictionParamCard({
    required this.title,
    required this.subtitle,
    required this.statusColor,
    required this.iconWidget,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HydroColors.ultraDark,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: HydroColors.fieldFill,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: iconWidget,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12.5,
                    height: 1.35,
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