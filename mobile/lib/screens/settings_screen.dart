import 'package:flutter/material.dart';
import '../models/pond_models.dart';
import '../services/api_service.dart';
import '../services/auth_session.dart';
import '../theme/hydrowatch_theme.dart';
import '../widgets/hydro_bottom_nav.dart';
import 'auth_screens.dart';
import 'dashboard_screen.dart';
import 'home_screen.dart';
import 'report_screen.dart';

class SettingsScreen extends StatefulWidget {
  final bool embedded;
  const SettingsScreen({super.key, this.embedded = false});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<Pond> _ponds = [];
  String? _selectedPondId;
  List _thresholds = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final ponds = await ApiService.getPonds();
      if (!mounted) return;
      final pondId = ponds.isNotEmpty ? ponds.first.id : null;
      setState(() {
        _ponds = ponds;
        _selectedPondId = pondId;
      });
      if (pondId != null) {
        await _loadThresholds(pondId);
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  double? _toDouble(dynamic val) {
    if (val == null) return null;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString().trim().replaceAll(',', '.'));
  }
  Future<void> _loadThresholds(String pondId) async {
    setState(() => _loading = true);
    try {
      final rows = await ApiService.getThresholds(pondId);
      if (!mounted) return;
      setState(() {
        _thresholds = rows.map((item) {
          final m = Map<String, dynamic>.from(item as Map);
          return <String, dynamic>{
            ...m,
            'waspada_min': _toDouble(m['waspada_min']),
            'waspada_max': _toDouble(m['waspada_max']),
            'bahaya_min': _toDouble(m['bahaya_min']),
            'bahaya_max': _toDouble(m['bahaya_max']),
          };
        }).toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveThresholds() async {
    if (_selectedPondId == null) return;
    setState(() => _saving = true);
    try {
      await ApiService.updateThresholds(_selectedPondId!, _thresholds);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ambang batas berhasil diperbarui.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HydroColors.bgSoft,
      extendBody: true,
      body: Column(
        children: [
          CurvedHeader(
            height: 145,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      HydroDropLogo(size: 32),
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
                  const Text(
                    'PENGATURAN',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // KARTU PROFIL AKUN
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: HydroColors.ultraDark,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    const CircleAvatar(
                                      radius: 26,
                                      backgroundColor: HydroColors.ultramarine,
                                      child: Icon(Icons.person_rounded,
                                          color: Colors.white, size: 28),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AuthSession.nama ?? 'Pembudidaya',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            AuthSession.email ?? '-',
                                            style: const TextStyle(
                                              color: HydroColors.iceBlue,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),

                              // AMBANG BATAS SENSOR PER KOLAM
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Ambang Batas Peringatan',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: HydroColors.ultraDark,
                                    ),
                                  ),
                                  if (_ponds.isNotEmpty)
                                    DropdownButton<String>(
                                      value: _selectedPondId,
                                      dropdownColor: HydroColors.bgSoft,
                                      style: const TextStyle(
                                        color: HydroColors.ultraDark,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                      items: _ponds
                                          .map((p) => DropdownMenuItem(
                                                value: p.id,
                                                child: Text(p.namaKolam),
                                              ))
                                          .toList(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          setState(() => _selectedPondId = val);
                                          _loadThresholds(val);
                                        }
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              if (_thresholds.isEmpty)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: HydroColors.ultraDark,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'Belum ada konfigurasi threshold untuk kolam ini.',
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 13),
                                  ),
                                )
                              else
                                ..._thresholds.map((row) {
                                  final param =
                                      row['parameter'].toString().toUpperCase();
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: HydroColors.ultraDark,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          param,
                                          style: const TextStyle(
                                            color: HydroColors.cyanDrop,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: _ThresholdField(
                                                label: 'Waspada Min',
                                                initialValue:
                                                    row['waspada_min']
                                                        ?.toString(),
                                                onChanged: (v) =>
                                                    row['waspada_min'] =
                                                        double.tryParse(v),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: _ThresholdField(
                                                label: 'Waspada Max',
                                                initialValue:
                                                    row['waspada_max']
                                                        ?.toString(),
                                                onChanged: (v) =>
                                                    row['waspada_max'] =
                                                        double.tryParse(v),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: _ThresholdField(
                                                label: 'Bahaya Min',
                                                initialValue: row['bahaya_min']
                                                    ?.toString(),
                                                onChanged: (v) =>
                                                    row['bahaya_min'] =
                                                        double.tryParse(v),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: _ThresholdField(
                                                label: 'Bahaya Max',
                                                initialValue: row['bahaya_max']
                                                    ?.toString(),
                                                onChanged: (v) =>
                                                    row['bahaya_max'] =
                                                        double.tryParse(v),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                }),

                              if (_thresholds.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  height: 46,
                                  child: ElevatedButton(
                                    onPressed: _saving ? null : _saveThresholds,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: HydroColors.ultramarine,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    child: Text(
                                      _saving
                                          ? 'Menyimpan...'
                                          : 'Simpan Ambang Batas',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ),
                              ],

                              const SizedBox(height: 24),
                              SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    AuthSession.clear();
                                    Navigator.pushAndRemoveUntil(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => const LoginScreen()),
                                      (_) => false,
                                    );
                                  },
                                  icon: const Icon(Icons.logout_rounded,
                                      color: Colors.redAccent),
                                  label: const Text(
                                    'Keluar dari Akun',
                                    style: TextStyle(
                                      color: Colors.redAccent,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                        color: Colors.redAccent, width: 1.5),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                            ],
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
        currentIndex: 4,
        onTap: (_) {},
      ),
    );
  }
}

class _ThresholdField extends StatelessWidget {
  final String label;
  final String? initialValue;
  final ValueChanged<String> onChanged;

  const _ThresholdField({
    required this.label,
    required this.initialValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: initialValue ?? '',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: onChanged,
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70, fontSize: 11),
        isDense: true,
        filled: true,
        fillColor: HydroColors.navyDeep,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}