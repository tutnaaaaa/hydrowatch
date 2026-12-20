import 'package:flutter/material.dart';
import 'screens/dashboard_screen.dart';
import 'screens/welcome_screen.dart';
import 'theme/hydrowatch_theme.dart';
void main() {
  runApp(const HydroWatchApp());
}

class HydroWatchApp extends StatelessWidget {
  const HydroWatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HydroWatch',
      debugShowCheckedModeBanner: false,
      theme: HydroWatchTheme.theme,
      home: const WelcomeScreen(),
    );
  }
}