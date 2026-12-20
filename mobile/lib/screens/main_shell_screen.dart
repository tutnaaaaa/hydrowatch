import 'package:flutter/material.dart';
import '../theme/hydrowatch_theme.dart';
import '../widgets/hydro_bottom_nav.dart';
import 'dashboard_screen.dart';
import 'home_screen.dart';
import 'report_screen.dart';
import 'settings_screen.dart';
import 'ai_prediction_screen.dart';

class MainShellScreen extends StatefulWidget {
  final int initialIndex;
  final String? selectedPondId;

  const MainShellScreen({
    super.key,
    this.initialIndex = 0,
    this.selectedPondId,
  });

  @override
  State<MainShellScreen> createState() => MainShellScreenState();
}

class MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;
  String? _activePondId;
  // Melacak tab mana saja yang sudah pernah dibuka agar tidak semua menembak API saat login
  final Set<int> _visitedTabs = {0};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _activePondId = widget.selectedPondId;
    _visitedTabs.add(_currentIndex);
  }

  void switchTab(int index, {String? pondId}) {
    setState(() {
      if (pondId != null) {
        _activePondId = pondId;
      }
      _currentIndex = index;
      _visitedTabs.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _visitedTabs.contains(0)
          ? const HomeScreen(embedded: true)
          : const SizedBox.shrink(),
      _visitedTabs.contains(1)
          ? DashboardScreen(
              key: ValueKey(_activePondId ?? 'default-dashboard'),
              initialPondId: _activePondId,
              embedded: true,
            )
          : const SizedBox.shrink(),
      const AiPredictionScreen(embedded: true),
      _visitedTabs.contains(3)
          ? ReportScreen(
              initialPondId: _activePondId,
              embedded: true,
            )
          : const SizedBox.shrink(),
      _visitedTabs.contains(4)
          ? const SettingsScreen(embedded: true)
          : const SizedBox.shrink(),
    ];

    return Scaffold(
      backgroundColor: HydroColors.bgSoft,
      extendBody: true,
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: HydroBottomNav(
        currentIndex: _currentIndex,
        onTap: (index) {
          if (_currentIndex == index) return;
          setState(() {
            _currentIndex = index;
            _visitedTabs.add(index);
          });
        },
      ),
    );
  }
}
