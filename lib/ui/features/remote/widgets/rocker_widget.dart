import 'package:flutter/material.dart';

import '../../../core/theme/chiq_theme.dart';
import 'remote_button.dart';

/// Sculpted vertical pill rocker matching the Volume (+/-) and Channel (P ^/v)
/// paddles on the CHiQ L32G5NW remote.
class RemoteRocker extends StatelessWidget {
  const RemoteRocker({
    super.key,
    required this.onUp,
    required this.onDown,
    required this.upLabel,
    required this.downLabel,
    required this.centerWidget,
    this.upIcon,
    this.downIcon,
    this.upText,
    this.downText,
    this.upButtonKey,
    this.downButtonKey,
  });

  final VoidCallback onUp;
  final VoidCallback onDown;
  final String upLabel;
  final String downLabel;
  final Widget centerWidget;
  final IconData? upIcon;
  final IconData? downIcon;
  final String? upText;
  final String? downText;
  final Key? upButtonKey;
  final Key? downButtonKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      height: 132,
      decoration: BoxDecoration(
        color: ChiqTheme.keyBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ChiqTheme.keyBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            offset: const Offset(0, 3),
            blurRadius: 6,
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: RemoteButton(
              key: upButtonKey,
              onPressed: onUp,
              semanticLabel: upLabel,
              width: double.infinity,
              height: double.infinity,
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              borderRadius: 18,
              repeatable: true,
              icon: upIcon,
              iconSize: 24,
              label: upText,
              fontSize: 22,
            ),
          ),
          centerWidget,
          Expanded(
            child: RemoteButton(
              key: downButtonKey,
              onPressed: onDown,
              semanticLabel: downLabel,
              width: double.infinity,
              height: double.infinity,
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              borderRadius: 18,
              repeatable: true,
              icon: downIcon,
              iconSize: 24,
              label: downText,
              fontSize: 24,
            ),
          ),
        ],
      ),
    );
  }
}
