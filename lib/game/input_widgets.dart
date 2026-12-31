import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A fixed-base virtual joystick. Reports normalized (-1..1) vectors.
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

  double get _maxRadius => widget.size * 0.32;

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
    final norm = delta / maxR;
    widget.onChanged(Offset(
      norm.dx.clamp(-1.0, 1.0).toDouble(),
      norm.dy.clamp(-1.0, 1.0).toDouble(),
    ));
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
    final baseRadius = widget.size / 2;
    final knobRadius = widget.size * 0.19;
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
                width: baseRadius * 2,
                height: baseRadius * 2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF101A30).withValues(alpha: 0.55),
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
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
              ),
              Transform.translate(
                offset: _knob,
                child: Container(
                  width: knobRadius * 2,
                  height: knobRadius * 2,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.accent.withValues(alpha: _active ? 0.95 : 0.5),
                    boxShadow: const [
                      BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 2)),
                    ],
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

/// Round press-and-hold touch button.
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
    final fontSize = math.min(16.0, math.max(9.0, widget.size * 0.17));
    return Opacity(
      opacity: widget.opacity,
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
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: _pressed ? 0.9 : 0.45),
              border: Border.all(
                color: widget.color.withValues(alpha: _pressed ? 1.0 : 0.8),
                width: _pressed ? 3 : 2,
              ),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 3))],
            ),
            child: Center(
              child: widget.icon != null
                  ? Icon(widget.icon, color: Colors.white, size: widget.size * 0.42)
                  : Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: fontSize,
                        letterSpacing: 1.0,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
