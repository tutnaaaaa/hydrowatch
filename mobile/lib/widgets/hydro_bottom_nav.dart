import 'package:flutter/material.dart';
import '../theme/hydrowatch_theme.dart';


class HydroBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const HydroBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Tinggi total area stack (termasuk ruang menonjol di atas bar)
    const double totalHeight = 92;
    // Tinggi bar utama berwarna biru gelap (#071039)
    const double barHeight = 64;
    // Diameter lingkaran ikon aktif (termasuk border luar)
    const double circleSize = 58;

    return SizedBox(
      height: totalHeight,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // 1. Latar Belakang Bar Melengkung (CustomPainter)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: barHeight,
            child: CustomPaint(
              painter: _NavBarCurvePainter(color: HydroColors.ultraDark),
            ),
          ),

          // 2. Baris 5 Ikon Navigasi
          Positioned(
            left: 24,
            right: 24,
            bottom: 0,
            height: totalHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(5, (index) {
                final isActive = index == currentIndex;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(index),
                    child: SizedBox(
                      height: totalHeight,
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutBack,
                            // Jika aktif, ikon naik menonjol ke atas; jika tidak, sejajar di tengah bar
                            bottom: isActive ? 26 : 16,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              width: isActive ? circleSize : 36,
                              height: isActive ? circleSize : 36,
                              decoration: isActive
                                  ? BoxDecoration(
                                      color: HydroColors.ultraDark,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: HydroColors.bgSoft, // #E6EDFD (warna latar layar)
                                        width: 4.5,
                                      ),
                                    )
                                  : const BoxDecoration(
                                      color: Colors.transparent,
                                      shape: BoxShape.circle,
                                    ),
                              child: Center(
                                child: _buildNavIcon(index, isActive),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavIcon(int index, bool isActive) {
    const double iconSize = 24;
    switch (index) {
      case 0:
        return const Icon(
          Icons.home_outlined,
          color: Colors.white,
          size: iconSize + 2,
        );
      case 1:
        return const _ChartWindowIcon(size: iconSize);
      case 2:
        return const _AiBadgeIcon(size: iconSize + 2);
      case 3:
        return const Icon(
          Icons.history_rounded,
          color: Colors.white,
          size: iconSize + 2,
        );
      case 4:
      default:
        return const Icon(
          Icons.settings_outlined,
          color: Colors.white,
          size: iconSize + 2,
        );
    }
  }
}

/// Painter untuk bentuk bar melengkung (trapesium dengan flare melengkung di bawah kiri & kanan)
class _NavBarCurvePainter extends CustomPainter {
  final Color color;
  _NavBarCurvePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    final path = Path();
    // Mulai dari sudut kiri bawah paling luar
    path.moveTo(0, h);
    // Lengkungan flare bawah-kiri naik menuju sudut atas-kiri
    path.cubicTo(
      14, h,
      16, 0,
      44, 0,
    );
    // Garis lurus atas
    path.lineTo(w - 44, 0);
    // Lengkungan sudut atas-kanan turun menuju flare bawah-kanan
    path.cubicTo(
      w - 16, 0,
      w - 14, h,
      w, h,
    );
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _NavBarCurvePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Ikon kustom tab ke-2 (kotak dengan grafik batang di pojok kanan bawah)
class _ChartWindowIcon extends StatelessWidget {
  final double size;
  const _ChartWindowIcon({required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Icon(
            Icons.web_asset_outlined,
            color: Colors.white,
            size: size,
          ),
          Positioned(
            right: 0,
            bottom: 1,
            child: Container(
              color: HydroColors.ultraDark,
              padding: const EdgeInsets.only(left: 1, top: 1),
              child: Icon(
                Icons.bar_chart_rounded,
                color: Colors.white,
                size: size * 0.58,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ikon kustom tab ke-3 (badge bergelombang dengan teks "AI" di tengah)
class _AiBadgeIcon extends StatelessWidget {
  final double size;
  const _AiBadgeIcon({required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.verified_outlined,
            color: Colors.white,
            size: size + 2,
          ),
          Container(
            width: size * 0.56,
            height: size * 0.56,
            color: HydroColors.ultraDark,
            alignment: Alignment.center,
            child: const Text(
              'AI',
              style: TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}