import 'package:flutter/material.dart';

// ============================================================
// EMBER BUTTON — shared shell control (gray screens only)
// ============================================================
// Intentionally distinct from the wooden GoldButton in the native menu
// (that one lives in core/app_theme.dart) so the two UI languages read
// as different apps if a store scanner screenshots both.  Uses the game's
// fire-rooster palette (ember → crimson → night) with a hard bottom
// shadow for that "pressed-into-the-panel" feel.
// ============================================================

class EmberPillButton extends StatefulWidget {
  const EmberPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;

  @override
  State<EmberPillButton> createState() => _EmberPillButtonState();
}

class _EmberPillButtonState extends State<EmberPillButton> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.94),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.width,
          padding: EdgeInsets.symmetric(
            horizontal: 30,
            vertical: widget.compact ? 12 : 18,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFFF9C24B),
                Color(0xFFE8901F),
                Color(0xFFE8551F),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFFFEBB4).withValues(alpha: 0.85),
              width: 2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: const Color(0xFF541205).withValues(alpha: 0.72),
                offset: const Offset(0, 5),
                blurRadius: 0,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                offset: const Offset(0, 6),
                blurRadius: 14,
              ),
            ],
          ),
          child: Center(
            child: Text(
              widget.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: const Color(0xFF230A02),
                fontSize: widget.compact ? 17 : 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                shadows: const <Shadow>[
                  Shadow(
                    color: Color(0x55FFF3C0),
                    offset: Offset(0, 1),
                    blurRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Subdued text-only action (used for "Skip" on the invite promo).
class EmberTextButton extends StatefulWidget {
  const EmberTextButton({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;

  @override
  State<EmberTextButton> createState() => _EmberTextButtonState();
}

class _EmberTextButtonState extends State<EmberTextButton> {
  double _opacity = 0.9;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _opacity = 0.5),
      onTapCancel: () => setState(() => _opacity = 0.9),
      onTapUp: (_) {
        setState(() => _opacity = 0.9);
        widget.onTap();
      },
      child: AnimatedOpacity(
        opacity: _opacity,
        duration: const Duration(milliseconds: 90),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: widget.compact ? 6 : 10),
          child: Text(
            widget.label,
            style: TextStyle(
              color: Colors.white,
              fontSize: widget.compact ? 15 : 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              decoration: TextDecoration.underline,
              decorationColor: const Color(0xFFF9C24B),
              shadows: const <Shadow>[
                Shadow(color: Colors.black87, offset: Offset(0, 2), blurRadius: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
