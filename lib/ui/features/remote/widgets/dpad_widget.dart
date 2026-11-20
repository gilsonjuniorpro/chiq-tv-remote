import 'package:flutter/material.dart';

import '../../../../domain/models/tv_remote_key.dart';
import '../../../core/theme/chiq_theme.dart';
import 'remote_button.dart';

/// Circular D-pad navigation ring with the signature brushed-silver OK center
/// button from the physical CHiQ L32G5NW remote.
class ChiqDpadWidget extends StatelessWidget {
  const ChiqDpadWidget({
    super.key,
    required this.onKeyPressed,
  });

  final ValueChanged<TvRemoteKey> onKeyPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 214,
      height: 214,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer matte navigation ring
          Container(
            width: 210,
            height: 210,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ChiqTheme.dpadRingBg,
              border: Border.all(color: ChiqTheme.keyBorder, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
          ),

          // UP
          Positioned(
            top: 8,
            child: RemoteButton(
              key: const Key('remote_dpad_up'),
              onPressed: () => onKeyPressed(TvRemoteKey.dpadUp),
              semanticLabel: 'Up',
              width: 66,
              height: 52,
              borderRadius: 24,
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              repeatable: true,
              icon: Icons.keyboard_arrow_up_rounded,
              iconSize: 30,
            ),
          ),

          // DOWN
          Positioned(
            bottom: 8,
            child: RemoteButton(
              key: const Key('remote_dpad_down'),
              onPressed: () => onKeyPressed(TvRemoteKey.dpadDown),
              semanticLabel: 'Down',
              width: 66,
              height: 52,
              borderRadius: 24,
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              repeatable: true,
              icon: Icons.keyboard_arrow_down_rounded,
              iconSize: 30,
            ),
          ),

          // LEFT
          Positioned(
            left: 8,
            child: RemoteButton(
              key: const Key('remote_dpad_left'),
              onPressed: () => onKeyPressed(TvRemoteKey.dpadLeft),
              semanticLabel: 'Left',
              width: 52,
              height: 66,
              borderRadius: 24,
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              repeatable: true,
              icon: Icons.keyboard_arrow_left_rounded,
              iconSize: 30,
            ),
          ),

          // RIGHT
          Positioned(
            right: 8,
            child: RemoteButton(
              key: const Key('remote_dpad_right'),
              onPressed: () => onKeyPressed(TvRemoteKey.dpadRight),
              semanticLabel: 'Right',
              width: 52,
              height: 66,
              borderRadius: 24,
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              repeatable: true,
              icon: Icons.keyboard_arrow_right_rounded,
              iconSize: 30,
            ),
          ),

          // Brushed metallic silver OK button matching the CHiQ photo
          RemoteButton(
            key: const Key('remote_dpad_ok'),
            onPressed: () => onKeyPressed(TvRemoteKey.dpadCenter),
            semanticLabel: 'OK',
            width: 78,
            height: 78,
            isCircle: true,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFE3E7EE),
                Color(0xFFB5BDC9),
                Color(0xFF8C95A4),
              ],
            ),
            pressedColor: const Color(0xFF9EA7B5),
            borderColor: const Color(0xFFD0D6E0),
            child: const Text(
              'OK',
              style: TextStyle(
                color: Color(0xFF1A1E26),
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
