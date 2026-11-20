import 'package:flutter/material.dart';

import '../../../../domain/models/tv_device.dart';
import '../../../core/theme/chiq_theme.dart';
import '../../remote/view_models/remote_view_model.dart';

/// Modal sheet to discover CHiQ L32G5NW via mDNS, pick a saved TV, connect by
/// manual IP address, or try the built-in Demo CHiQ TV simulator.
class DeviceDiscoverySheet extends StatefulWidget {
  const DeviceDiscoverySheet({
    super.key,
    required this.viewModel,
  });

  final RemoteViewModel viewModel;

  @override
  State<DeviceDiscoverySheet> createState() => _DeviceDiscoverySheetState();
}

class _DeviceDiscoverySheetState extends State<DeviceDiscoverySheet> {
  final TextEditingController _ipController = TextEditingController();
  final TextEditingController _nameController =
      TextEditingController(text: 'CHiQ ${ChiqTvProfile.model}');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.viewModel.scanNetwork();
      }
    });
  }

  @override
  void dispose() {
    _ipController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final active = vm.connectionState.activeDevice;

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ChiqTheme.keyBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Header + Scan button
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Connect to CHiQ TV',
                            style: TextStyle(
                              color: ChiqTheme.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Model ${ChiqTvProfile.model} · Android TV Remote v2',
                            style: TextStyle(
                              color: ChiqTheme.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('scan_wifi_button'),
                      onPressed: vm.isScanning ? null : vm.scanNetwork,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ChiqTheme.accentCyan,
                        side: const BorderSide(color: ChiqTheme.keyBorder),
                      ),
                      icon: vm.isScanning
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.radar_rounded, size: 17),
                      label: Text(vm.isScanning ? 'Scanning...' : 'Scan Wi-Fi'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Active Connection Banner
                if (vm.connectionState.isConnected && active != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ChiqTheme.connectedGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: ChiqTheme.connectedGreen.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: ChiqTheme.connectedGreen,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                active.name,
                                style: const TextStyle(
                                  color: ChiqTheme.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                active.isDemo
                                    ? 'Simulated CHiQ L32G5NW session'
                                    : '${active.host}:${active.port}',
                                style: const TextStyle(
                                  color: ChiqTheme.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            vm.disconnect();
                            Navigator.of(context).pop();
                          },
                          child: const Text(
                            'Disconnect',
                            style: TextStyle(color: ChiqTheme.powerRed),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Discovered TVs on Wi-Fi
                _sectionHeader('Discovered on Wi-Fi (mDNS)'),
                const SizedBox(height: 8),
                if (vm.discoveredDevices.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: ChiqTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ChiqTheme.chassisBorder),
                    ),
                    child: Text(
                      vm.isScanning
                          ? 'Looking for CHiQ ${ChiqTvProfile.model} (_androidtvremote2._tcp)...'
                          : 'No Android TV found automatically. Make sure your TV is on the same Wi-Fi, or enter its IP address below.',
                      style: const TextStyle(
                        color: ChiqTheme.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  )
                else
                  ...vm.discoveredDevices.map(
                    (device) => _deviceTile(
                      device: device,
                      onConnect: () {
                        Navigator.of(context).pop();
                        vm.connectOrPair(device);
                      },
                      onPair: () {
                        Navigator.of(context).pop();
                        vm.startPairing(device);
                      },
                    ),
                  ),

                // Saved TVs
                if (vm.savedDevices.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _sectionHeader('Saved TVs'),
                  const SizedBox(height: 8),
                  ...vm.savedDevices.map(
                    (device) => _deviceTile(
                      device: device,
                      onConnect: () {
                        Navigator.of(context).pop();
                        vm.connectOrPair(device);
                      },
                      onPair: () {
                        Navigator.of(context).pop();
                        vm.startPairing(device);
                      },
                      onDelete: () => vm.removeSavedDevice(device),
                    ),
                  ),
                ],

                // Manual IP Entry
                const SizedBox(height: 18),
                _sectionHeader('Connect by IP Address'),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ChiqTheme.surfaceCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: ChiqTheme.chassisBorder),
                  ),
                  child: Column(
                    children: [
                      TextField(
                        key: const Key('manual_ip_field'),
                        controller: _ipController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'CHiQ TV IP Address',
                          hintText: 'e.g. 192.168.1.42',
                          filled: true,
                          fillColor: ChiqTheme.scaffoldBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'TV Name (optional)',
                          filled: true,
                          fillColor: ChiqTheme.scaffoldBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const Key('manual_ip_pair_button'),
                          onPressed: () {
                            final ip = _ipController.text.trim();
                            if (ip.isEmpty) return;
                            Navigator.of(context).pop();
                            vm.connectManualIp(
                              ip,
                              name: _nameController.text,
                              forcePair: true,
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: ChiqTheme.accentCyan,
                            foregroundColor: ChiqTheme.scaffoldBg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.link_rounded, size: 18),
                          label: const Text(
                            'Pair & Connect',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Demo / Preview Mode
                const SizedBox(height: 18),
                _sectionHeader('Test Without TV Nearby'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('demo_instant_button'),
                        onPressed: () {
                          Navigator.of(context).pop();
                          vm.startDemoMode(withPairing: false);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ChiqTheme.textPrimary,
                          side: const BorderSide(color: ChiqTheme.keyBorder),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: const Icon(Icons.play_circle_outline_rounded,
                            size: 18),
                        label: const Text('Demo TV'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('demo_pair_button'),
                        onPressed: () {
                          Navigator.of(context).pop();
                          vm.startDemoMode(withPairing: true);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ChiqTheme.accentCyan,
                          side: const BorderSide(color: ChiqTheme.keyBorder),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: const Icon(Icons.pin_outlined, size: 18),
                        label: const Text('Demo PIN Flow'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        color: ChiqTheme.textMuted,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _deviceTile({
    required TvDevice device,
    required VoidCallback onConnect,
    required VoidCallback onPair,
    VoidCallback? onDelete,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: ChiqTheme.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: ChiqTheme.chassisBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
        leading: const Icon(Icons.tv_rounded, color: ChiqTheme.accentCyan),
        title: Text(
          device.name,
          style: const TextStyle(
            color: ChiqTheme.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          '${device.host} · ${device.isPaired ? "Paired" : "Tap Pair"}',
          style: const TextStyle(color: ChiqTheme.textSecondary, fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              onPressed: device.isPaired ? onConnect : onPair,
              style: FilledButton.styleFrom(
                backgroundColor: ChiqTheme.keyBg,
                foregroundColor: ChiqTheme.textPrimary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: Size.zero,
              ),
              child: Text(device.isPaired ? 'Connect' : 'Pair'),
            ),
            if (onDelete != null)
              IconButton(
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: ChiqTheme.textMuted,
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }
}
