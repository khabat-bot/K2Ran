import 'package:flutter/material.dart';

import 'palette.dart';

/// Flat, hard-edged button. No gradients or soft shadows: a solid fill, a bone
/// border, and a 3 px press offset. This is the only button style in the game.
enum PixelTone { primary, secondary, ghost, danger }

class PixelButton extends StatefulWidget {
  const PixelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = PixelTone.primary,
    this.width,
    this.height = 48,
    this.fontSize = 14,
  });

  final String label;
  final VoidCallback? onPressed;
  final PixelTone tone;
  final double? width;
  final double height;
  final double fontSize;

  @override
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _down = false;

  void _setDown(bool value) {
    if (_down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    var bg = K2Palette.ink2;
    var fg = K2Palette.bone;
    var border = K2Palette.bone;
    switch (widget.tone) {
      case PixelTone.primary:
        bg = K2Palette.vermilion;
        fg = K2Palette.bone;
        border = K2Palette.ink;
      case PixelTone.secondary:
        bg = K2Palette.bone;
        fg = K2Palette.ink;
        border = K2Palette.ink;
      case PixelTone.ghost:
        bg = K2Palette.ink2;
        fg = K2Palette.bone;
        border = K2Palette.bone;
      case PixelTone.danger:
        bg = K2Palette.ink2;
        fg = K2Palette.vermilion;
        border = K2Palette.vermilion;
    }
    final offset = (_down && enabled) ? 3.0 : 0.0;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _setDown(true) : null,
        onTapUp: enabled ? (_) => _setDown(false) : null,
        onTapCancel: enabled ? () => _setDown(false) : null,
        onTap: widget.onPressed,
        child: Transform.translate(
          offset: Offset(offset, offset),
          child: Opacity(
            opacity: enabled ? 1.0 : 0.45,
            child: Container(
              width: widget.width,
              height: widget.height,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: _down && enabled ? border : bg,
                border: Border.all(color: _down && enabled ? bg : border, width: 3),
                boxShadow: (_down || !enabled)
                    ? null
                    : const [
                        BoxShadow(color: K2Palette.boneGhost, offset: Offset(3, 3), blurRadius: 0),
                      ],
              ),
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _down && enabled ? bg : fg,
                  fontWeight: FontWeight.w700,
                  fontSize: widget.fontSize,
                  height: 1.0,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Flat panel with the same 3 px border as buttons, for overlays and cards.
class PixelPanel extends StatelessWidget {
  const PixelPanel({
    super.key,
    required this.child,
    this.borderColor = K2Palette.bone,
    this.fill = K2Palette.ink2,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final Color borderColor;
  final Color fill;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: borderColor, width: 3),
        boxShadow: const [
          BoxShadow(color: K2Palette.inkSoft, offset: Offset(5, 5), blurRadius: 0),
        ],
      ),
      child: child,
    );
  }
}

/// Flat rectangular slider: square bone thumb, solid track segments, no glow.
class PixelSliderTheme extends StatelessWidget {
  const PixelSliderTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 8,
        activeTrackColor: K2Palette.vermilion,
        inactiveTrackColor: K2Palette.ink3,
        disabledActiveTrackColor: K2Palette.ink4,
        disabledInactiveTrackColor: K2Palette.ink3,
        thumbColor: K2Palette.bone,
        overlayColor: Colors.transparent,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8, disabledThumbRadius: 8),
        trackShape: const RectangularSliderTrackShape(),
        showValueIndicator: ShowValueIndicator.never,
      ),
      child: child,
    );
  }
}
