import 'package:flutter/material.dart';

import '../../../../domain/models/tv_remote_key.dart';
import '../../../core/theme/chiq_theme.dart';
import '../widgets/remote_button.dart';

/// Touchpad + Keyboard view for fast navigation and typing on Android TV.
class TouchpadKeyboardView extends StatefulWidget {
  const TouchpadKeyboardView({
    super.key,
    required this.onKeyPressed,
    required this.onSendText,
    required this.onLaunchApp,
    required this.isConnected,
  });

  final ValueChanged<TvRemoteKey> onKeyPressed;
  final ValueChanged<String> onSendText;
  final ValueChanged<TvStreamingApp> onLaunchApp;
  final bool isConnected;

  @override
  State<TouchpadKeyboardView> createState() => _TouchpadKeyboardViewState();
}

class _TouchpadKeyboardViewState extends State<TouchpadKeyboardView> {
  final TextEditingController _textController = TextEditingController();
  Offset _dragAccum = Offset.zero;
  String? _gestureHint;

  static const double _swipeThreshold = 34.0;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    _dragAccum += details.delta;
    if (_dragAccum.dx.abs() >= _swipeThreshold &&
        _dragAccum.dx.abs() > _dragAccum.dy.abs()) {
      final key =
          _dragAccum.dx > 0 ? TvRemoteKey.dpadRight : TvRemoteKey.dpadLeft;
      _dragAccum = Offset.zero;
      _triggerGesture(key);
    } else if (_dragAccum.dy.abs() >= _swipeThreshold &&
        _dragAccum.dy.abs() > _dragAccum.dx.abs()) {
      final key =
          _dragAccum.dy > 0 ? TvRemoteKey.dpadDown : TvRemoteKey.dpadUp;
      _dragAccum = Offset.zero;
      _triggerGesture(key);
    }
  }

  void _triggerGesture(TvRemoteKey key) {
    widget.onKeyPressed(key);
    setState(() => _gestureHint = key.label);
  }

  void _submitText() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    widget.onSendText(text);
    _textController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // TV Keyboard Input Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ChiqTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: ChiqTheme.chassisBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.keyboard_rounded,
                          size: 18,
                          color: ChiqTheme.accentCyan,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'TV Keyboard (Android TV IME)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ChiqTheme.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('tv_keyboard_input'),
                            controller: _textController,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _submitText(),
                            decoration: InputDecoration(
                              hintText: 'Type search or password for TV...',
                              hintStyle:
                                  const TextStyle(color: ChiqTheme.textMuted),
                              filled: true,
                              fillColor: ChiqTheme.scaffoldBg,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: ChiqTheme.keyBorder,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: ChiqTheme.keyBorder,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        RemoteButton(
                          key: const Key('tv_keyboard_send'),
                          onPressed: _submitText,
                          semanticLabel: 'Send Text',
                          width: 48,
                          height: 46,
                          backgroundColor: ChiqTheme.accentCyan,
                          pressedColor: const Color(0xFF0284C7),
                          foregroundColor: ChiqTheme.scaffoldBg,
                          borderColor: ChiqTheme.accentCyan,
                          icon: Icons.send_rounded,
                          iconSize: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: RemoteButton(
                            onPressed: () =>
                                widget.onKeyPressed(TvRemoteKey.search),
                            semanticLabel: 'Search',
                            height: 36,
                            label: 'Search',
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: RemoteButton(
                            onPressed: () =>
                                widget.onKeyPressed(TvRemoteKey.backspace),
                            semanticLabel: 'Backspace',
                            height: 36,
                            icon: Icons.backspace_outlined,
                            iconSize: 17,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: RemoteButton(
                            onPressed: () =>
                                widget.onKeyPressed(TvRemoteKey.enter),
                            semanticLabel: 'Enter',
                            height: 36,
                            label: 'Enter',
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Gesture Swipe Touchpad
              GestureDetector(
                key: const Key('tv_touchpad_surface'),
                onPanStart: (_) => _dragAccum = Offset.zero,
                onPanUpdate: _handlePanUpdate,
                onTap: () => _triggerGesture(TvRemoteKey.dpadCenter),
                onDoubleTap: () => _triggerGesture(TvRemoteKey.back),
                child: Container(
                  height: 260,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF1D222C), Color(0xFF13161D)],
                    ),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: ChiqTheme.keyBorder,
                      width: 1.5,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Positioned(
                        top: 16,
                        child: Icon(
                          Icons.keyboard_arrow_up_rounded,
                          color: ChiqTheme.textMuted,
                        ),
                      ),
                      const Positioned(
                        bottom: 16,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: ChiqTheme.textMuted,
                        ),
                      ),
                      const Positioned(
                        left: 16,
                        child: Icon(
                          Icons.keyboard_arrow_left_rounded,
                          color: ChiqTheme.textMuted,
                        ),
                      ),
                      const Positioned(
                        right: 16,
                        child: Icon(
                          Icons.keyboard_arrow_right_rounded,
                          color: ChiqTheme.textMuted,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.touch_app_rounded,
                            size: 38,
                            color: widget.isConnected
                                ? ChiqTheme.accentCyan.withValues(alpha: 0.85)
                                : ChiqTheme.textMuted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _gestureHint ?? 'Swipe to navigate · Tap for OK',
                            style: const TextStyle(
                              color: ChiqTheme.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Double-tap to go Back',
                            style: TextStyle(
                              color: ChiqTheme.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Quick Navigation + Volume Bar
              Row(
                children: [
                  Expanded(
                    child: RemoteButton(
                      onPressed: () => widget.onKeyPressed(TvRemoteKey.back),
                      semanticLabel: 'Back',
                      height: 48,
                      icon: Icons.arrow_back_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RemoteButton(
                      onPressed: () => widget.onKeyPressed(TvRemoteKey.home),
                      semanticLabel: 'Home',
                      height: 48,
                      icon: Icons.home_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RemoteButton(
                      onPressed: () =>
                          widget.onKeyPressed(TvRemoteKey.mediaPlayPause),
                      semanticLabel: 'Play / Pause',
                      height: 48,
                      icon: Icons.play_arrow_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RemoteButton(
                      onPressed: () =>
                          widget.onKeyPressed(TvRemoteKey.volumeDown),
                      semanticLabel: 'Volume Down',
                      height: 48,
                      repeatable: true,
                      icon: Icons.volume_down_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RemoteButton(
                      onPressed: () =>
                          widget.onKeyPressed(TvRemoteKey.volumeUp),
                      semanticLabel: 'Volume Up',
                      height: 48,
                      repeatable: true,
                      icon: Icons.volume_up_rounded,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
