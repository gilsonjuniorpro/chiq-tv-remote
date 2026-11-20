import 'package:flutter/material.dart';

import '../../../../domain/models/tv_connection_state.dart';
import '../../../../domain/models/tv_device.dart';
import '../../../core/theme/chiq_theme.dart';

/// Displays the CHiQ L32G5NW hardware profile extracted from the user's photos,
/// protocol diagnostics, haptic preferences, and Wi-Fi pairing instructions.
class TvProfileView extends StatelessWidget {
  const TvProfileView({
    super.key,
    required this.connectionState,
    required this.hapticsEnabled,
    required this.onToggleHaptics,
    required this.onOpenDevices,
  });

  final TvConnectionState connectionState;
  final bool hapticsEnabled;
  final VoidCallback onToggleHaptics;
  final VoidCallback onOpenDevices;

  @override
  Widget build(BuildContext context) {
    final active = connectionState.activeDevice;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // TV Hardware Card
              _sectionCard(
                title: 'Identified TV Profile (from Photos)',
                icon: Icons.tv_rounded,
                children: const [
                  _SpecRow('Brand', ChiqTvProfile.brand),
                  _SpecRow('Model', ChiqTvProfile.model),
                  _SpecRow('Display', ChiqTvProfile.displayType),
                  _SpecRow('Operating System', ChiqTvProfile.operatingSystem),
                  _SpecRow('Audio', ChiqTvProfile.audioSpec),
                  _SpecRow('Power', ChiqTvProfile.powerSpec),
                  _SpecRow('Manufacturer', ChiqTvProfile.manufacturer),
                  _SpecRow('Serial Number', ChiqTvProfile.serialNumber),
                ],
              ),
              const SizedBox(height: 14),

              // Active Session & Protocol Card
              _sectionCard(
                title: 'Network & Remote Protocol',
                icon: Icons.wifi_tethering_rounded,
                children: [
                  const _SpecRow('Protocol', ChiqTvProfile.protocolName),
                  const _SpecRow('mDNS Service', ChiqTvProfile.mdnsServiceType),
                  const _SpecRow(
                    'TLS Ports',
                    '6467 (PIN Pairing) · 6466 (Control)',
                  ),
                  _SpecRow(
                    'Current TV',
                    active == null
                        ? 'Not connected'
                        : '${active.name} (${active.host})',
                  ),
                  _SpecRow(
                    'Foreground App',
                    connectionState.isConnected
                        ? connectionState.currentAppDisplayName
                        : '—',
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onOpenDevices,
                      style: FilledButton.styleFrom(
                        backgroundColor: ChiqTheme.accentCyan,
                        foregroundColor: ChiqTheme.scaffoldBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.devices_rounded, size: 18),
                      label: const Text(
                        'Manage TV Connection & Pairing',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Preferences Card
              _sectionCard(
                title: 'App Preferences',
                icon: Icons.tune_rounded,
                children: [
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: hapticsEnabled,
                    onChanged: (_) => onToggleHaptics(),
                    title: const Text(
                      'Haptic Button Feedback',
                      style: TextStyle(
                        color: ChiqTheme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Vibrate lightly when pressing remote keys',
                      style: TextStyle(
                        color: ChiqTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Pairing Guide Card
              _sectionCard(
                title: 'How to Pair Your CHiQ L32G5NW',
                icon: Icons.help_outline_rounded,
                children: const [
                  _StepItem(
                    '1',
                    'Connect your iPhone or Android phone and your CHiQ L32G5NW TV to the same Wi-Fi network.',
                  ),
                  _StepItem(
                    '2',
                    'Tap the TV status bar at the top and choose "Scan Wi-Fi" — or enter your TV\'s IP address (found on TV under Settings → Network & Internet → your Wi-Fi name).',
                  ),
                  _StepItem(
                    '3',
                    'Tap "Pair" and type the 6-character code that pops up on your CHiQ TV screen. Your phone\'s TLS certificate is saved automatically so you only pair once.',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Material(
      color: ChiqTheme.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: ChiqTheme.chassisBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: ChiqTheme.accentCyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ChiqTheme.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20, color: ChiqTheme.chassisBorder),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 124,
            child: Text(
              label,
              style: const TextStyle(
                color: ChiqTheme.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: ChiqTheme.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepItem extends StatelessWidget {
  const _StepItem(this.number, this.text);

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: ChiqTheme.keyBg,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: ChiqTheme.accentCyan,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: ChiqTheme.textSecondary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
