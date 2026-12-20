import 'package:flutter/material.dart';

class HydroColors {
  static const Color ultraDark = Color(0xFF071039);
  static const Color navyDeep = Color(0xFF0F2270);
  static const Color ultramarine = Color(0xFF1A3BB0);
  static const Color royalBlue = Color(0xFF2E5DE6);
  static const Color periwinkle = Color(0xFF6E92F2);
  static const Color iceBlue = Color(0xFFAFC5F8);
  static const Color bgSoft = Color(0xFFE6EDFD);
  static const Color fieldFill = Color(0xFFDCE1E8);
  static const Color cyanDrop = Color(0xFF27B3E0);
  static const Color safeGreen = Color(0xFF00C49A);
  static const Color warnYellow = Color(0xFFFFD60A);
}

class HydroWatchTheme {
  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: HydroColors.bgSoft,
        colorScheme: ColorScheme.fromSeed(
          seedColor: HydroColors.ultramarine,
          primary: HydroColors.ultraDark,
          surface: HydroColors.bgSoft,
        ),
      );
}

class HydroDropLogo extends StatelessWidget {
  final double size;
  const HydroDropLogo({super.key, this.size = 110});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: HydroColors.cyanDrop.withValues(alpha: 0.14),
      ),
      child: Icon(
        Icons.water_drop_rounded,
        size: size * 0.72,
        color: HydroColors.cyanDrop,
      ),
    );
  }
}

class CurvedHeader extends StatelessWidget {
  final double height;
  final Widget child;

  const CurvedHeader({
    super.key,
    required this.height,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            HydroColors.ultraDark,
            HydroColors.navyDeep,
            HydroColors.ultramarine,
          ],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(36),
          bottomRight: Radius.circular(36),
        ),
      ),
      child: SafeArea(bottom: false, child: child),
    );
  }
}