import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/palette.dart';

/// Flat square-ish virtual stick with a deadzone and rescaling so small thumb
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
              // Flat base with a hard bone border.
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: K2Palette.ink.withValues(alpha: 0.55),
                  border: Border.all(
                    color: _active ? widget.accent : K2Palette.bone,
                    width: 3,
                  ),
                ),
                child: widget.label == null || _active
                    ? null
                    : Center(
                        child: Text(
                          widget.label!,
                          style: TextStyle(
                            color: K2Palette.bone.withValues(alpha: 0.75),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
              ),
              // Inner ring mark.
              Container(
                width: widget.size * 0.54,
                height: widget.size * 0.54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: K2Palette.bone.withValues(alpha: 0.22), width: 1.5),
                ),
              ),
              // Square knob: flat fill and ink border, nudged 2 px when active.
              Transform.translate(
                offset: _knob + (_active ? const Offset(2, 2) : Offset.zero),
                child: Container(
                  width: widget.size * 0.36,
                  height: widget.size * 0.36,
                  decoration: BoxDecoration(
                    color: _active ? widget.accent : K2Palette.bone,
                    border: Border.all(color: K2Palette.ink, width: 3),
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

/// Flat touch button: solid colour, 3 px ink border, press offset and a text label.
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
    final fontSize = math.min(15.0, math.max(9.0, widget.size * 0.17));
    final offset = _pressed ? 3.0 : 0.0;
    return Opacity(
      opacity: widget.opacity,
      child: Transform.translate(
        offset: Offset(offset, offset),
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
            child: Container(
              decoration: BoxDecoration(
                color: _pressed ? widget.color : K2Palette.ink.withValues(alpha: 0.72),
                border: Border.all(color: _pressed ? K2Palette.ink : widget.color, width: 3),
                boxShadow: _pressed
                    ? null
                    : const [
                        BoxShadow(color: K2Palette.boneGhost, offset: Offset(3, 3), blurRadius: 0),
                      ],
              ),
              child: Center(
                child: widget.icon != null
                    ? Icon(
                        widget.icon,
                        color: _pressed ? K2Palette.ink : K2Palette.bone,
                        size: widget.size * 0.42,
                      )
                    : Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _pressed ? K2Palette.ink : K2Palette.bone,
                          fontWeight: FontWeight.w700,
                          fontSize: fontSize,
                          height: 1.0,
                          letterSpacing: 0.5,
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
