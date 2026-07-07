import 'package:flutter/material.dart';

/// Shared colors and text helpers matching the golden Chinese-fantasy art.
class AppColors {
  AppColors._();

  static const Color gold = Color(0xFFF9C24B);
  static const Color deepGold = Color(0xFFE8901F);
  static const Color ember = Color(0xFFE8551F);
  static const Color crimson = Color(0xFF8E1B10);
  static const Color night = Color(0xFF1A0E08);
  static const Color panel = Color(0xE6241309);
}

class AppText {
  AppText._();

  static const String fontFamily = 'sans-serif';

  static TextStyle title(double size, {Color color = AppColors.gold}) {
    return TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      color: color,
      letterSpacing: 1.5,
      shadows: const [
        Shadow(color: Colors.black87, blurRadius: 8, offset: Offset(0, 3)),
      ],
    );
  }

  static TextStyle body(double size,
      {Color color = Colors.white, FontWeight weight = FontWeight.w600}) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      shadows: const [
        Shadow(color: Colors.black87, blurRadius: 6, offset: Offset(0, 2)),
      ],
    );
  }
}

/// A reusable golden-gradient button used across the menus.
class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.width,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.gold, AppColors.deepGold, AppColors.ember],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
            boxShadow: const [
              BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 4)),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, color: AppColors.night, size: 22),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.night,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
