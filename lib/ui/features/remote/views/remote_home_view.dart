import 'package:flutter/material.dart';

import '../../../../domain/models/tv_connection_state.dart';
import '../../../../domain/models/tv_device.dart';
import '../../../core/theme/chiq_theme.dart';
import '../../discovery/views/device_sheet.dart';
import '../../discovery/views/pairing_dialog.dart';
import '../view_models/remote_view_model.dart';
import 'chiq_remote_body.dart';
import 'touchpad_keyboard_view.dart';
import 'tv_profile_view.dart';

/// Root screen hosting the top TV connection bar, pairing modal coordinator,
/// and the 3 tabs: CHiQ Remote, Touchpad + Keyboard, and TV Info.
class RemoteHomeView extends StatefulWidget {
  const RemoteHomeView({
    super.key,
    required this.viewModel,
  });

  final RemoteViewModel viewModel;

  @override
  State<RemoteHomeView> createState() => _RemoteHomeViewState();
}

class _RemoteHomeViewState extends State<RemoteHomeView> {
  bool _pairingDialogOpen = false;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onViewModelChanged);
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    super.dispose();
  }

  void _onViewModelChanged() {
    final state = widget.viewModel.connectionState;
    if (state.awaitingPin && !_pairingDialogOpen && mounted) {
      _pairingDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final device = state.activeDevice ?? TvDevice.demoDevice;
        await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => PairingPinDialog(
            device: device,
            demoHintPin: state.demoPairingPin,
            onSubmitPin: widget.viewModel.submitPairingPin,
            onCancel: widget.viewModel.cancelPairing,
          ),
        );
        _pairingDialogOpen = false;
      });
    }
  }

  void _openDeviceSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DeviceDiscoverySheet(viewModel: widget.viewModel),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final state = vm.connectionState;

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                _buildTopConnectionBar(state),
                if (vm.statusBanner != null) _buildStatusBanner(vm),
                Expanded(
                  child: switch (vm.selectedTab) {
                    RemoteTab.remote => ChiqRemoteBody(
                        onKeyPressed: vm.pressKey,
                        onLaunchApp: vm.launchApp,
                        isConnected: state.isConnected,
                        isPoweredOn: state.isPoweredOn,
                        volumeLevel: state.volumeLevel,
                        volumeMax: state.volumeMax,
                        isMuted: state.isMuted,
                      ),
                    RemoteTab.touchpad => TouchpadKeyboardView(
                        onKeyPressed: vm.pressKey,
                        onSendText: vm.sendText,
                        onLaunchApp: vm.launchApp,
                        isConnected: state.isConnected,
                      ),
                    RemoteTab.tvInfo => TvProfileView(
                        connectionState: state,
                        hapticsEnabled: vm.hapticsEnabled,
                        onToggleHaptics: vm.toggleHaptics,
                        onOpenDevices: _openDeviceSheet,
                      ),
                  },
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            backgroundColor: ChiqTheme.chassisBg,
            indicatorColor: ChiqTheme.accentCyan.withValues(alpha: 0.18),
            selectedIndex: vm.selectedTab.index,
            onDestinationSelected: (idx) => vm.selectTab(RemoteTab.values[idx]),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.settings_remote_outlined),
                selectedIcon: Icon(
                  Icons.settings_remote_rounded,
                  color: ChiqTheme.accentCyan,
                ),
                label: 'Remote',
              ),
              NavigationDestination(
                icon: Icon(Icons.touch_app_outlined),
                selectedIcon: Icon(
                  Icons.touch_app_rounded,
                  color: ChiqTheme.accentCyan,
                ),
                label: 'Touchpad',
              ),
              NavigationDestination(
                icon: Icon(Icons.tv_outlined),
                selectedIcon: Icon(
                  Icons.tv_rounded,
                  color: ChiqTheme.accentCyan,
                ),
                label: 'CHiQ TV',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopConnectionBar(TvConnectionState state) {
    final active = state.activeDevice;
    final statusColor = switch (state.phase) {
      TvConnectionPhase.connected => ChiqTheme.connectedGreen,
      TvConnectionPhase.connecting ||
      TvConnectionPhase.pairingRequested ||
      TvConnectionPhase.pairingVerifying =>
        ChiqTheme.warningAmber,
      TvConnectionPhase.error => ChiqTheme.powerRed,
      TvConnectionPhase.disconnected => ChiqTheme.textMuted,
    };

    final title = active?.name ?? 'CHiQ ${ChiqTvProfile.model}';
    final subtitle = switch (state.phase) {
      TvConnectionPhase.connected => state.lastCommandLabel != null
          ? '${state.currentAppDisplayName} · ${state.lastCommandLabel}'
          : state.currentAppDisplayName,
      TvConnectionPhase.connecting => 'Connecting over Wi-Fi...',
      TvConnectionPhase.pairingRequested => 'Enter 6-char PIN on TV',
      TvConnectionPhase.pairingVerifying => 'Verifying pairing code...',
      TvConnectionPhase.error => 'Tap to reconnect or pair',
      TvConnectionPhase.disconnected => 'Tap to connect or try Demo TV',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: InkWell(
        key: const Key('connection_status_pill'),
        borderRadius: BorderRadius.circular(16),
        onTap: _openDeviceSheet,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: ChiqTheme.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: state.isConnected
                  ? ChiqTheme.connectedGreen.withValues(alpha: 0.45)
                  : ChiqTheme.chassisBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor,
                  boxShadow: [
                    BoxShadow(
                      color: statusColor.withValues(alpha: 0.6),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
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
                        if (active?.isDemo ?? false) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  ChiqTheme.accentCyan.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'DEMO',
                              style: TextStyle(
                                color: ChiqTheme.accentCyan,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ChiqTheme.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (state.isBusy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(
                  Icons.wifi_find_rounded,
                  color: ChiqTheme.accentCyan,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBanner(RemoteViewModel vm) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: ChiqTheme.warningAmber.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: ChiqTheme.warningAmber.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              color: ChiqTheme.warningAmber,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                vm.statusBanner!,
                style: const TextStyle(
                  color: ChiqTheme.textPrimary,
                  fontSize: 12,
                ),
              ),
            ),
            TextButton(
              onPressed: _openDeviceSheet,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Connect',
                style: TextStyle(
                  color: ChiqTheme.accentCyan,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              onPressed: vm.clearBanner,
              iconSize: 16,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: const Icon(Icons.close_rounded, color: ChiqTheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
