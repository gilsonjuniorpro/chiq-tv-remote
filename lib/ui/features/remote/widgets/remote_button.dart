import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/chiq_theme.dart';

/// Tactile remote control button with pressed visual feedback and optional
/// hold-to-repeat behavior (ideal for Volume, Channel, and D-Pad keys).
class RemoteButton extends StatefulWidget {
  const RemoteButton({
    super.key,
    required this.onPressed,
    required this.semanticLabel,
    this.child,
    this.label,
    this.icon,
    this.iconSize = 20,
    this.width,
    this.height = 44,
    this.backgroundColor = ChiqTheme.keyBg,
    this.pressedColor = ChiqTheme.keyPressedBg,
    this.foregroundColor = ChiqTheme.textPrimary,
    this.borderColor = ChiqTheme.keyBorder,
    this.borderRadius = 12,
    this.isCircle = false,
    this.repeatable = false,
    this.fontSize = 14,
    this.fontWeight = FontWeight.w600,
    this.gradient,
  });

  final VoidCallback onPressed;
  final String semanticLabel;
  final Widget? child;
  final String? label;
  final IconData? icon;
  final double iconSize;
  final double? width;
  final double height;
  final Color backgroundColor;
  final Color pressedColor;
  final Color foregroundColor;
  final Color borderColor;
  final double borderRadius;
  final bool isCircle;
  final bool repeatable;
  final double fontSize;
  final FontWeight fontWeight;
  final Gradient? gradient;

  @override
  State<RemoteButton> createState() => _RemoteButtonState();
}

class _RemoteButtonState extends State<RemoteButton> {
  bool _isPressed = false;
  Timer? _initialDelay;
  Timer? _repeatTimer;

  void _startPress() {
    setState(() => _isPressed = true);
    widget.onPressed();
    if (widget.repeatable) {
      _initialDelay?.cancel();
      _repeatTimer?.cancel();
      _initialDelay = Timer(const Duration(milliseconds: 380), () {
        _repeatTimer = Timer.periodic(
          const Duration(milliseconds: 140),
          (_) => widget.onPressed(),
        );
      });
    }
  }

  void _endPress() {
    _initialDelay?.cancel();
    _repeatTimer?.cancel();
    _initialDelay = null;
    _repeatTimer = null;
    if (_isPressed && mounted) {
      setState(() => _isPressed = false);
    }
  }

  @override
  void dispose() {
    _initialDelay?.cancel();
    _repeatTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = widget.child ??
        (widget.icon != null
            ? Icon(
                widget.icon,
                size: widget.iconSize,
                color: widget.foregroundColor,
              )
            : Text(
                widget.label ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: widget.foregroundColor,
                  fontSize: widget.fontSize,
                  fontWeight: widget.fontWeight,
                  letterSpacing: 0.2,
                ),
              ));

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: Tooltip(
        message: widget.semanticLabel,
        waitDuration: const Duration(milliseconds: 700),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _startPress(),
          onTapUp: (_) => _endPress(),
          onTapCancel: _endPress,
          child: AnimatedScale(
            scale: _isPressed ? 0.94 : 1.0,
            duration: const Duration(milliseconds: 80),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              width: widget.width,
              height: widget.height,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: widget.isCircle
                    ? null
                    : BorderRadius.circular(widget.borderRadius),
                gradient: _isPressed ? null : widget.gradient,
                color: _isPressed
                    ? widget.pressedColor
                    : (widget.gradient == null ? widget.backgroundColor : null),
                border: Border.all(
                  color: _isPressed
                      ? ChiqTheme.accentCyan.withValues(alpha: 0.65)
                      : widget.borderColor,
                  width: 1,
                ),
                boxShadow: _isPressed
                    ? const []
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.45),
                          offset: const Offset(0, 2),
                          blurRadius: 4,
                        ),
                      ],
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
