import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/palette.dart';

/// A fixed-base virtual joystick with a deadzone and rescaling so small thumb
/// wobbles do not drift the character. Reports normalized (-1..1) vectors.
class JoystickControl extends StatefulWidget {
  const JoystickControl({
    super.key,
    required this.size,
    required this.opacity,
    required this.accent,
    this.label,
    required this.onChanged,
    required this.onReleased,
  });

  final double size;
  final double opacity;
  final Color accent;
  final String? label;
  final ValueChanged<Offset> onChanged;
  final VoidCallback onReleased;

  @override
  State<JoystickControl> createState() => _JoystickControlState();
}

class _JoystickControlState extends State<JoystickControl> {
  int? _pointer;
  Offset _knob = Offset.zero;
  bool _active = false;

  double get _maxRadius => widget.size * 0.30;
  static const double _deadzone = 0.14;

  void _update(Offset localPosition) {
    final center = Offset(widget.size / 2, widget.size / 2);
    var delta = localPosition - center;
    final maxR = _maxRadius;
    if (delta.distance > maxR) {
      delta = delta / delta.distance * maxR;
    }
    setState(() {
      _knob = delta;
      _active = true;
    });
    var norm = delta / maxR;
    final mag = norm.distance;
    if (mag < _deadzone) {
      widget.onChanged(Offset.zero);
      return;
    }
    final eff = ((mag - _deadzone) / (1.0 - _deadzone)).clamp(0.0, 1.0).toDouble();
    norm = norm / mag * eff;
    widget.onChanged(Offset(norm.dx.clamp(-1.0, 1.0).toDouble(), norm.dy.clamp(-1.0, 1.0).toDouble()));
  }

  void _release() {
    if (_pointer == null) return;
    _pointer = null;
    if (mounted) {
      setState(() {
        _knob = Offset.zero;
        _active = false;
      });
    }
    widget.onReleased();
  }

  @override
  Widget build(BuildContext context) {
    final knobDiameter = widget.size * 0.40;
    return Opacity(
      opacity: widget.opacity,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            if (_pointer != null) return;
            _pointer = event.pointer;
            _update(event.localPosition);
          },
          onPointerMove: (event) {
            if (event.pointer != _pointer) return;
            _update(event.localPosition);
          },
          onPointerUp: (event) {
            if (event.pointer == _pointer) _release();
          },
          onPointerCancel: (event) {
            if (event.pointer == _pointer) _release();
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      K2Palette.panelHigh.withValues(alpha: 0.55),
                      K2Palette.panel.withValues(alpha: 0.35),
                    ],
                  ),
                  border: Border.all(
                    color: _active ? widget.accent : Colors.white.withValues(alpha: 0.35),
                    width: _active ? 2.5 : 1.5,
                  ),
                ),
                child: widget.label == null || _active
                    ? null
                    : Center(
                        child: Text(
                          widget.label!,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.5),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                          ),
                        ),
                      ),
              ),
              Container(
                width: widget.size * 0.56,
                height: widget.size * 0.56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.10), width: 1),
                ),
              ),
              Transform.translate(
                offset: _knob,
                child: Container(
                  width: knobDiameter,
                  height: knobDiameter,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        widget.accent.withValues(alpha: _active ? 0.98 : 0.62),
                        widget.accent.withValues(alpha: _active ? 0.72 : 0.4),
                      ],
                    ),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: _active ? widget.accent.withValues(alpha: 0.45) : Colors.black45,
                        blurRadius: _active ? 18 : 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Container(
                      width: knobDiameter * 0.28,
                      height: knobDiameter * 0.28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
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

/// Round press-and-hold touch button with a clear pressed state and glow.
class TouchButton extends StatefulWidget {
  const TouchButton({
    super.key,
    required this.size,
    required this.opacity,
    required this.color,
    required this.label,
    this.icon,
    this.onChanged,
    this.onTap,
  });

  final double size;
  final double opacity;
  final Color color;
  final String label;
  final IconData? icon;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onTap;

  @override
  State<TouchButton> createState() => _TouchButtonState();
}

class _TouchButtonState extends State<TouchButton> {
  int? _pointer;
  bool _pressed = false;

  void _down(int pointer) {
    if (_pointer != null) return;
    _pointer = pointer;
    setState(() => _pressed = true);
    widget.onChanged?.call(true);
  }

  void _up(int pointer) {
    if (_pointer != pointer) return;
    _pointer = null;
    if (mounted) setState(() => _pressed = false);
    widget.onChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final fontSize = math.min(15.0, math.max(9.0, widget.size * 0.16));
    return Opacity(
      opacity: widget.opacity,
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 70),
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) {
              _down(event.pointer);
              if (widget.onTap != null) widget.onTap!();
            },
            onPointerUp: (event) => _up(event.pointer),
            onPointerCancel: (event) => _up(event.pointer),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 70),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: _pressed
                      ? [widget.color, widget.color.withValues(alpha: 0.75)]
                      : [
                          widget.color.withValues(alpha: 0.45),
                          widget.color.withValues(alpha: 0.22),
                        ],
                ),
                border: Border.all(
                  color: widget.color.withValues(alpha: _pressed ? 1.0 : 0.85),
                  width: _pressed ? 3 : 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _pressed ? widget.color.withValues(alpha: 0.55) : Colors.black45,
                    blurRadius: _pressed ? 18 : 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Center(
                child: widget.icon != null
                    ? Icon(
                        widget.icon,
                        color: Colors.white,
                        size: widget.size * 0.44,
                        shadows: const [Shadow(color: Colors.black45, blurRadius: 4)],
                      )
                    : Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: fontSize,
                          letterSpacing: 1.0,
                          shadows: const [Shadow(color: Colors.black54, blurRadius: 4)],
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
