import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/pond_models.dart';
import '../services/api_service.dart';
import '../services/auth_session.dart';
import '../theme/hydrowatch_theme.dart';
import '../widgets/hydro_bottom_nav.dart';
import 'auth_screens.dart';
import 'dashboard_screen.dart';
import 'main_shell_screen.dart';
import 'pond_form_screen.dart';

class HomeScreen extends StatefulWidget {
  final bool embedded;
  const HomeScreen({super.key, this.embedded = false});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  List<Pond> _ponds = [];
  Map<String, DashboardData> _dashboards = {};
  bool _loading = true;
  String? _error;
  Timer? _timer;
  int _navIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadAll(silent: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

bool _isFetching = false;

  Future<void> _loadAll({bool silent = false}) async {
    if (_isFetching) return;
    if (!AuthSession.isLoggedIn) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      });
      return;
    }

    _isFetching = true;
    try {
      final ponds = await ApiService.getPonds();
      final entries = await Future.wait(
        ponds.map((p) async {
          try {
            final d = await ApiService.getDashboard(p.id);
            return MapEntry(p.id, d);
          } catch (_) {
            return null;
          }
        }),
      );
      final map = <String, DashboardData>{
        for (final e in entries)
          if (e != null) e.key: e.value,
      };
      if (!mounted) return;
      setState(() {
        _ponds = ponds;
        _dashboards = map;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent) _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      _isFetching = false;
    }
  }

  void _logout() {
    AuthSession.clear();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final twelveHoursAgo = now.subtract(const Duration(hours: 12));

    final allAlerts = <({Pond pond, PondAlert alert})>[];
    for (final p in _ponds) {
      final d = _dashboards[p.id];
      if (d != null) {
        for (final a in d.activeAlerts) {
          if (a.createdAt == null || a.createdAt!.isAfter(twelveHoursAgo)) {
            allAlerts.add((pond: p, alert: a));
          }
        }
      }
    }

    allAlerts.sort((a, b) {
      final tA = a.alert.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final tB = b.alert.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return tB.compareTo(tA);
    });

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: HydroColors.bgSoft,
      extendBody: true,
      endDrawer: _buildSidebarDrawer(),
      body: Column(
        children: [
          // HEADER & LOGO STICKY (TIDAK IKUT TER-SCROLL)
          CurvedHeader(
            height: 155,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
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
                      IconButton(
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                        onPressed: () =>
                            _scaffoldKey.currentState?.openEndDrawer(),
                      ),
                    ],
                  ),
                  const Text(
                    'STATUS KOLAM ANDA',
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

          // KONTEN UTAMA YANG BISA DI-SCROLL
          Expanded(
            child: _loading && _ponds.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _ponds.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () => _loadAll(),
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => _loadAll(),
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 680),
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 18, 20, 110),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'Status Kolam',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: HydroColors.ultraDark,
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () async {
                                            final created =
                                                await Navigator.push<bool>(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    const PondFormScreen(),
                                              ),
                                            );
                                            if (created == true) _loadAll();
                                          },
                                          icon: const Icon(
                                            Icons.add,
                                            color: HydroColors.ultraDark,
                                          ),
                                          tooltip: 'Tambah Kolam',
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    if (_ponds.isEmpty)
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: HydroColors.ultraDark,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Text(
                                          'Belum ada kolam terdaftar. Tekan tombol + di kanan atas untuk menambah kolam.',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                      )
                                    else
                                      ..._ponds.map((pond) {
                                        final dash = _dashboards[pond.id];
                                        final reading = dash?.latestReading;
                                        final hasDanger = dash?.activeAlerts
                                                .any((a) =>
                                                    a.level.toLowerCase() ==
                                                    'bahaya') ??
                                            false;
                                        final hasWarn =
                                            dash?.activeAlerts.isNotEmpty ??
                                                false;
                                        final statusText = hasDanger
                                            ? 'BAHAYA'
                                            : (hasWarn ? 'WASPADA' : 'AMAN');
                                        final dotColor = hasDanger
                                            ? Colors.redAccent
                                            : (hasWarn
                                                ? HydroColors.warnYellow
                                                : HydroColors.safeGreen);

                                        final summary = reading == null
                                            ? 'Menunggu data sensor ($statusText)'
                                            : 'TDS ${reading.tds?.toStringAsFixed(0) ?? '-'} ppm • pH ${reading.ph?.toStringAsFixed(1) ?? '-'} • ${reading.temperature?.toStringAsFixed(1) ?? '-'}°C ($statusText)';

                                        return GestureDetector(
                                          onTap: () {
                                            final shell = context
                                                .findAncestorStateOfType<
                                                    MainShellScreenState>();
                                            if (shell != null) {
                                              shell.switchTab(1,
                                                  pondId: pond.id);
                                            } else {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      DashboardScreen(
                                                    initialPondId: pond.id,
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                          child: Container(
                                            margin: const EdgeInsets.only(
                                                bottom: 12),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 12,
                                            ),
                                            decoration: BoxDecoration(
                                              color: HydroColors.ultraDark,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 48,
                                                  height: 48,
                                                  decoration: BoxDecoration(
                                                    color:
                                                        HydroColors.fieldFill,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: const Icon(
                                                    Icons.water_drop,
                                                    color:
                                                        HydroColors.ultraDark,
                                                    size: 28,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        pond.namaKolam
                                                            .toUpperCase(),
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        summary,
                                                        style: const TextStyle(
                                                          color: Colors.white70,
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Container(
                                                      width: 10,
                                                      height: 10,
                                                      decoration: BoxDecoration(
                                                        color: dotColor,
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 16),
                                                    GestureDetector(
                                                      onTap: () async {
                                                        final updated =
                                                            await Navigator
                                                                .push<bool>(
                                                          context,
                                                          MaterialPageRoute(
                                                            builder: (_) =>
                                                                PondFormScreen(
                                                              pond: pond,
                                                            ),
                                                          ),
                                                        );
                                                        if (updated == true) {
                                                          _loadAll();
                                                        }
                                                      },
                                                      child: const Icon(
                                                        Icons.edit_outlined,
                                                        color: HydroColors
                                                            .periwinkle,
                                                        size: 16,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }),
                                    const SizedBox(height: 14),
                                    const Text(
                                      'Notifikasi',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: HydroColors.ultraDark,
                                      ),
                                    ),
                                    const Text(
                                      '12 Jam Terakhir',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: HydroColors.ultraDark,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    if (allAlerts.isEmpty)
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: HydroColors.ultraDark,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Text(
                                          'Semua kolam dalam kondisi aman. Belum ada peringatan aktif.',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                      )
                                    else
                                      ...allAlerts.take(5).map((item) {
                                        final localTime =
                                            item.alert.createdAt?.toLocal();
                                        final jamStr = localTime != null
                                            ? DateFormat('HH.mm')
                                                .format(localTime)
                                            : '--.--';
                                        final isDanger =
                                            item.alert.level.toLowerCase() ==
                                                'bahaya';
                                        return Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 10),
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: HydroColors.ultraDark,
                                            borderRadius:
                                                BorderRadius.circular(12),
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
                                                          : HydroColors
                                                              .warnYellow,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                    ),
                                                    child: Icon(
                                                      Icons
                                                          .warning_amber_rounded,
                                                      color: isDanger
                                                          ? Colors.white
                                                          : HydroColors
                                                              .ultraDark,
                                                      size: 28,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    jamStr,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      '${item.pond.namaKolam} ${item.alert.level.toUpperCase()}',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      item.alert.message,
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
                                        );
                                      }),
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
          : HydroBottomNav(
              currentIndex: _navIndex,
              onTap: (index) => setState(() => _navIndex = index),
            ),
    );
  }

  Widget _buildSidebarDrawer() {
    return Drawer(
      backgroundColor: HydroColors.ultraDark,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [HydroColors.navyDeep, HydroColors.ultramarine],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HydroDropLogo(size: 48),
                  const SizedBox(height: 12),
                  Text(
                    AuthSession.nama ?? 'Pembudidaya',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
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
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.refresh_rounded, color: Colors.white),
              title: const Text(
                'Muat Ulang Data',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
              onTap: () {
                Navigator.pop(context);
                _loadAll();
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.add_circle_outline,
                color: Colors.white,
              ),
              title: const Text(
                'Tambah Kolam Baru',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
              onTap: () async {
                Navigator.pop(context);
                final created = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const PondFormScreen()),
                );
                if (created == true) _loadAll();
              },
            ),
            const Spacer(),
            const Divider(color: Colors.white24),
            ListTile(
              leading: const Icon(
                Icons.logout_rounded,
                color: Colors.redAccent,
              ),
              title: const Text(
                'Keluar Akun',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              onTap: _logout,
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}