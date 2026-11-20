import 'package:flutter/material.dart';

import '../../../../domain/models/tv_device.dart';
import '../../../../domain/models/tv_remote_key.dart';
import '../../../core/theme/chiq_theme.dart';
import '../widgets/dpad_widget.dart';
import '../widgets/remote_button.dart';
import '../widgets/rocker_widget.dart';

/// Faithful, tactile Flutter recreation of the physical CHiQ L32G5NW remote.
class ChiqRemoteBody extends StatefulWidget {
  const ChiqRemoteBody({
    super.key,
    required this.onKeyPressed,
    required this.onLaunchApp,
    required this.isConnected,
    required this.isPoweredOn,
    required this.volumeLevel,
    required this.volumeMax,
    required this.isMuted,
  });

  final ValueChanged<TvRemoteKey> onKeyPressed;
  final ValueChanged<TvStreamingApp> onLaunchApp;
  final bool isConnected;
  final bool isPoweredOn;
  final int volumeLevel;
  final int volumeMax;
  final bool isMuted;

  @override
  State<ChiqRemoteBody> createState() => _ChiqRemoteBodyState();
}

class _ChiqRemoteBodyState extends State<ChiqRemoteBody> {
  bool _showNumpad = true;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            decoration: BoxDecoration(
              color: ChiqTheme.chassisBg,
              borderRadius: BorderRadius.circular(34),
              border: Border.all(color: ChiqTheme.chassisBorder, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.65),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Power & Mute row (with physical IR/Wi-Fi LED indicator)
                _buildTopRow(),
                const SizedBox(height: 14),

                // 2. Numpad toggle header + 3x4 Number Pad (1–9, INFO, 0, TV)
                _buildNumpadSection(),
                const SizedBox(height: 16),

                // 3. Settings & EXIT flanking the top of the D-pad
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    RemoteButton(
                      key: const Key('remote_settings'),
                      onPressed: () =>
                          widget.onKeyPressed(TvRemoteKey.settings),
                      semanticLabel: 'Settings',
                      width: 48,
                      height: 48,
                      isCircle: true,
                      icon: Icons.settings_outlined,
                      iconSize: 21,
                    ),
                    RemoteButton(
                      key: const Key('remote_exit'),
                      onPressed: () => widget.onKeyPressed(TvRemoteKey.exit),
                      semanticLabel: 'Exit',
                      width: 48,
                      height: 48,
                      isCircle: true,
                      label: 'EXIT',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ],
                ),

                // 4. Sculpted Circular D-Pad with metallic silver OK button
                ChiqDpadWidget(onKeyPressed: widget.onKeyPressed),

                // 5. Back & Home flanking the bottom of the D-pad
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    RemoteButton(
                      key: const Key('remote_back'),
                      onPressed: () => widget.onKeyPressed(TvRemoteKey.back),
                      semanticLabel: 'Back',
                      width: 48,
                      height: 48,
                      isCircle: true,
                      icon: Icons.arrow_back_rounded,
                      iconSize: 22,
                    ),
                    RemoteButton(
                      key: const Key('remote_home'),
                      onPressed: () => widget.onKeyPressed(TvRemoteKey.home),
                      semanticLabel: 'Home',
                      width: 48,
                      height: 48,
                      isCircle: true,
                      icon: Icons.home_rounded,
                      iconSize: 22,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 6. 2x2 Branded Streaming App Shortcuts (exact match to photo)
                _buildStreamingGrid(),
                const SizedBox(height: 18),

                // 7. Volume Rocker | Apps + Source | Channel Rocker
                _buildRockersRow(),
                const SizedBox(height: 18),

                // 8. 3x4 Media, USB, Audio I/II, Subtitles & Playback Controls
                _buildMediaCluster(),
                const SizedBox(height: 18),

                // 9. Red / Green / Yellow / Blue Color Buttons
                _buildColorDotsRow(),
                const SizedBox(height: 22),

                // 10. CHiQ Wordmark & Model Stamp
                Column(
                  children: [
                    const Text(
                      ChiqTvProfile.brand,
                      style: TextStyle(
                        color: Color(0xFFD5DCE8),
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${ChiqTvProfile.model} · ANDROID TV',
                      style: TextStyle(
                        color: ChiqTheme.textMuted.withValues(alpha: 0.9),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.8,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        RemoteButton(
          key: const Key('remote_power'),
          onPressed: () => widget.onKeyPressed(TvRemoteKey.power),
          semanticLabel: 'Power',
          width: 52,
          height: 52,
          isCircle: true,
          backgroundColor: ChiqTheme.powerRed,
          pressedColor: const Color(0xFFB42318),
          borderColor: const Color(0xFFF97066),
          icon: Icons.power_settings_new_rounded,
          iconSize: 26,
        ),
        // Status LED & compact volume/numpad indicator
        Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.isConnected
                        ? (widget.isPoweredOn
                            ? ChiqTheme.connectedGreen
                            : ChiqTheme.warningAmber)
                        : ChiqTheme.textMuted,
                    boxShadow: widget.isConnected
                        ? [
                            BoxShadow(
                              color: (widget.isPoweredOn
                                      ? ChiqTheme.connectedGreen
                                      : ChiqTheme.warningAmber)
                                  .withValues(alpha: 0.7),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  widget.isConnected
                      ? (widget.isMuted
                          ? 'MUTED'
                          : 'VOL ${widget.volumeLevel}')
                      : 'STANDBY',
                  style: const TextStyle(
                    color: ChiqTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _showNumpad = !_showNumpad),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _showNumpad ? 'Hide 0–9' : 'Show 0–9',
                      style: const TextStyle(
                        color: ChiqTheme.accentCyan,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Icon(
                      _showNumpad
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: ChiqTheme.accentCyan,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        RemoteButton(
          key: const Key('remote_mute'),
          onPressed: () => widget.onKeyPressed(TvRemoteKey.mute),
          semanticLabel: 'Mute',
          width: 52,
          height: 52,
          isCircle: true,
          backgroundColor:
              widget.isMuted ? const Color(0xFF47252B) : ChiqTheme.keyBg,
          borderColor: widget.isMuted ? ChiqTheme.powerRed : ChiqTheme.keyBorder,
          icon: widget.isMuted
              ? Icons.volume_off_rounded
              : Icons.volume_up_rounded,
          iconSize: 22,
        ),
      ],
    );
  }

  Widget _buildNumpadSection() {
    return AnimatedCrossFade(
      duration: const Duration(milliseconds: 200),
      crossFadeState:
          _showNumpad ? CrossFadeState.showFirst : CrossFadeState.showSecond,
      secondChild: const SizedBox.shrink(),
      firstChild: Column(
        children: [
          _numRow(TvRemoteKey.num1, TvRemoteKey.num2, TvRemoteKey.num3),
          const SizedBox(height: 8),
          _numRow(TvRemoteKey.num4, TvRemoteKey.num5, TvRemoteKey.num6),
          const SizedBox(height: 8),
          _numRow(TvRemoteKey.num7, TvRemoteKey.num8, TvRemoteKey.num9),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: RemoteButton(
                  key: const Key('remote_info'),
                  onPressed: () => widget.onKeyPressed(TvRemoteKey.info),
                  semanticLabel: 'Info',
                  height: 40,
                  label: 'INFO',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RemoteButton(
                  key: const Key('remote_num_0'),
                  onPressed: () => widget.onKeyPressed(TvRemoteKey.num0),
                  semanticLabel: '0',
                  height: 40,
                  label: '0',
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RemoteButton(
                  key: const Key('remote_tv_guide'),
                  onPressed: () => widget.onKeyPressed(TvRemoteKey.tvGuide),
                  semanticLabel: 'TV Guide',
                  height: 40,
                  icon: Icons.live_tv_rounded,
                  iconSize: 19,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _numRow(TvRemoteKey a, TvRemoteKey b, TvRemoteKey c) {
    return Row(
      children: [
        Expanded(
          child: RemoteButton(
            key: Key('remote_num_${a.label}'),
            onPressed: () => widget.onKeyPressed(a),
            semanticLabel: a.label,
            height: 40,
            label: a.label,
            fontSize: 16,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RemoteButton(
            key: Key('remote_num_${b.label}'),
            onPressed: () => widget.onKeyPressed(b),
            semanticLabel: b.label,
            height: 40,
            label: b.label,
            fontSize: 16,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RemoteButton(
            key: Key('remote_num_${c.label}'),
            onPressed: () => widget.onKeyPressed(c),
            semanticLabel: c.label,
            height: 40,
            label: c.label,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  Widget _buildStreamingGrid() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: RemoteButton(
                key: const Key('remote_app_netflix'),
                onPressed: () => widget.onLaunchApp(TvStreamingApp.netflix),
                semanticLabel: 'Launch Netflix',
                height: 42,
                backgroundColor: const Color(0xFFF5F5F5),
                pressedColor: const Color(0xFFDDDDDD),
                borderColor: Colors.white24,
                borderRadius: 10,
                child: const Text(
                  'NETFLIX',
                  style: TextStyle(
                    color: ChiqTheme.netflixRed,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: RemoteButton(
                key: const Key('remote_app_youtube'),
                onPressed: () => widget.onLaunchApp(TvStreamingApp.youtube),
                semanticLabel: 'Launch YouTube',
                height: 42,
                backgroundColor: const Color(0xFFF5F5F5),
                pressedColor: const Color(0xFFDDDDDD),
                borderColor: Colors.white24,
                borderRadius: 10,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: ChiqTheme.youtubeRed,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Text(
                      'YouTube',
                      style: TextStyle(
                        color: Color(0xFF181818),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: RemoteButton(
                key: const Key('remote_app_prime'),
                onPressed: () => widget.onLaunchApp(TvStreamingApp.primeVideo),
                semanticLabel: 'Launch Prime Video',
                height: 42,
                backgroundColor: ChiqTheme.primeBlue,
                pressedColor: const Color(0xFF0086B3),
                borderColor: const Color(0xFF4CC9F0),
                borderRadius: 10,
                child: const Text(
                  'prime video',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: RemoteButton(
                key: const Key('remote_app_gplay'),
                onPressed: () => widget.onLaunchApp(TvStreamingApp.googlePlay),
                semanticLabel: 'Launch Google Play',
                height: 42,
                backgroundColor: ChiqTheme.googlePlayPink,
                pressedColor: const Color(0xFFC2185B),
                borderColor: const Color(0xFFF48FB1),
                borderRadius: 10,
                child: const Text(
                  'Google Play',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRockersRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Volume Rocker (+ / wedge / -)
        RemoteRocker(
          upButtonKey: const Key('remote_vol_up'),
          downButtonKey: const Key('remote_vol_down'),
          onUp: () => widget.onKeyPressed(TvRemoteKey.volumeUp),
          onDown: () => widget.onKeyPressed(TvRemoteKey.volumeDown),
          upLabel: 'Volume Up',
          downLabel: 'Volume Down',
          upText: '+',
          downText: '−',
          centerWidget: const Padding(
            padding: EdgeInsets.symmetric(vertical: 2),
            child: Icon(
              Icons.signal_cellular_alt_rounded,
              size: 16,
              color: ChiqTheme.textSecondary,
            ),
          ),
        ),

        // Center column: Apps Grid + Source/Input
        Column(
          children: [
            RemoteButton(
              key: const Key('remote_apps'),
              onPressed: () => widget.onKeyPressed(TvRemoteKey.allApps),
              semanticLabel: 'All Apps',
              width: 68,
              height: 58,
              borderRadius: 16,
              icon: Icons.apps_rounded,
              iconSize: 26,
            ),
            const SizedBox(height: 16),
            RemoteButton(
              key: const Key('remote_input'),
              onPressed: () => widget.onKeyPressed(TvRemoteKey.tvInput),
              semanticLabel: 'Input Source',
              width: 68,
              height: 58,
              borderRadius: 16,
              icon: Icons.input_rounded,
              iconSize: 24,
            ),
          ],
        ),

        // Channel / Program Rocker (^ / P / v)
        RemoteRocker(
          upButtonKey: const Key('remote_ch_up'),
          downButtonKey: const Key('remote_ch_down'),
          onUp: () => widget.onKeyPressed(TvRemoteKey.channelUp),
          onDown: () => widget.onKeyPressed(TvRemoteKey.channelDown),
          upLabel: 'Channel Up',
          downLabel: 'Channel Down',
          upIcon: Icons.keyboard_arrow_up_rounded,
          downIcon: Icons.keyboard_arrow_down_rounded,
          centerWidget: const Padding(
            padding: EdgeInsets.symmetric(vertical: 2),
            child: Text(
              'P',
              style: TextStyle(
                color: ChiqTheme.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMediaCluster() {
    return Column(
      children: [
        // Row 1: Teletext, USB, I/II (Audio), SUBT
        Row(
          children: [
            _mediaBtn(
              key: const Key('remote_teletext'),
              tvKey: TvRemoteKey.teletext,
              icon: Icons.subject_rounded,
            ),
            const SizedBox(width: 8),
            _mediaBtn(
              key: const Key('remote_usb'),
              tvKey: TvRemoteKey.usbMedia,
              label: 'USB',
            ),
            const SizedBox(width: 8),
            _mediaBtn(
              key: const Key('remote_audio_track'),
              tvKey: TvRemoteKey.audioTrack,
              label: 'I/II',
            ),
            const SizedBox(width: 8),
            _mediaBtn(
              key: const Key('remote_subt'),
              tvKey: TvRemoteKey.subtitles,
              label: 'SUBT',
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Row 2: Play, Pause, Stop, Record
        Row(
          children: [
            _mediaBtn(
              key: const Key('remote_play'),
              tvKey: TvRemoteKey.mediaPlay,
              icon: Icons.play_arrow_rounded,
            ),
            const SizedBox(width: 8),
            _mediaBtn(
              key: const Key('remote_pause'),
              tvKey: TvRemoteKey.mediaPause,
              icon: Icons.pause_rounded,
            ),
            const SizedBox(width: 8),
            _mediaBtn(
              key: const Key('remote_stop'),
              tvKey: TvRemoteKey.mediaStop,
              icon: Icons.stop_rounded,
            ),
            const SizedBox(width: 8),
            _mediaBtn(
              key: const Key('remote_record'),
              tvKey: TvRemoteKey.mediaRecord,
              icon: Icons.fiber_manual_record_rounded,
              iconColor: ChiqTheme.powerRed,
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Row 3: Rewind, Previous, Next, Fast Forward
        Row(
          children: [
            _mediaBtn(
              key: const Key('remote_rewind'),
              tvKey: TvRemoteKey.mediaRewind,
              icon: Icons.fast_rewind_rounded,
              repeatable: true,
            ),
            const SizedBox(width: 8),
            _mediaBtn(
              key: const Key('remote_prev'),
              tvKey: TvRemoteKey.mediaPrevious,
              icon: Icons.skip_previous_rounded,
            ),
            const SizedBox(width: 8),
            _mediaBtn(
              key: const Key('remote_next'),
              tvKey: TvRemoteKey.mediaNext,
              icon: Icons.skip_next_rounded,
            ),
            const SizedBox(width: 8),
            _mediaBtn(
              key: const Key('remote_ff'),
              tvKey: TvRemoteKey.mediaFastForward,
              icon: Icons.fast_forward_rounded,
              repeatable: true,
            ),
          ],
        ),
      ],
    );
  }

  Widget _mediaBtn({
    Key? key,
    required TvRemoteKey tvKey,
    IconData? icon,
    String? label,
    Color foregroundColor = ChiqTheme.textPrimary,
    Color? iconColor,
    bool repeatable = false,
  }) {
    return Expanded(
      child: RemoteButton(
        key: key,
        onPressed: () => widget.onKeyPressed(tvKey),
        semanticLabel: tvKey.label,
        height: 36,
        borderRadius: 9,
        icon: icon,
        iconSize: 18,
        label: label,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        foregroundColor: iconColor ?? foregroundColor,
        repeatable: repeatable,
      ),
    );
  }

  Widget _buildColorDotsRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _colorDot(
          const Key('remote_color_red'),
          TvRemoteKey.progRed,
          ChiqTheme.dotRed,
        ),
        _colorDot(
          const Key('remote_color_green'),
          TvRemoteKey.progGreen,
          ChiqTheme.dotGreen,
        ),
        _colorDot(
          const Key('remote_color_yellow'),
          TvRemoteKey.progYellow,
          ChiqTheme.dotYellow,
        ),
        _colorDot(
          const Key('remote_color_blue'),
          TvRemoteKey.progBlue,
          ChiqTheme.dotBlue,
        ),
      ],
    );
  }

  Widget _colorDot(Key key, TvRemoteKey tvKey, Color color) {
    return RemoteButton(
      key: key,
      onPressed: () => widget.onKeyPressed(tvKey),
      semanticLabel: '${tvKey.label} Button',
      width: 38,
      height: 38,
      isCircle: true,
      backgroundColor: color,
      pressedColor: color.withValues(alpha: 0.7),
      borderColor: Colors.white24,
      child: const SizedBox.shrink(),
    );
  }
}
