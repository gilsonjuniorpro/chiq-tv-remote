import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../data/repositories/tv_remote_repository.dart';
import '../../../../domain/models/tv_connection_state.dart';
import '../../../../domain/models/tv_device.dart';
import '../../../../domain/models/tv_remote_key.dart';

enum RemoteTab { remote, touchpad, tvInfo }

/// MVVM ViewModel coordinating TV discovery, pairing, connection state,
/// haptic feedback, and remote commands for the CHiQ L32G5NW remote UI.
class RemoteViewModel extends ChangeNotifier {
  RemoteViewModel({required TvRemoteRepository repository})
      // ignore: prefer_initializing_formals
      : _repository = repository {
    _stateSub = _repository.stateStream.listen(_onConnectionStateChanged);
  }

  final TvRemoteRepository _repository;
  StreamSubscription<TvConnectionState>? _stateSub;

  TvConnectionState _connectionState = const TvConnectionState();
  List<TvDevice> _savedDevices = const [];
  List<TvDevice> _discoveredDevices = const [];
  bool _isScanning = false;
  bool _hapticsEnabled = true;
  RemoteTab _selectedTab = RemoteTab.remote;
  String? _statusBanner;

  TvConnectionState get connectionState => _connectionState;
  List<TvDevice> get savedDevices => _savedDevices;
  List<TvDevice> get discoveredDevices => _discoveredDevices;
  bool get isScanning => _isScanning;
  bool get hapticsEnabled => _hapticsEnabled;
  RemoteTab get selectedTab => _selectedTab;
  String? get statusBanner => _statusBanner;

  Future<void> initialize() async {
    _hapticsEnabled = await _repository.loadHapticsEnabled();
    _savedDevices = await _repository.loadSavedDevices();
    notifyListeners();

    // Auto-reconnect to the last paired real TV if available
    final lastId = await _repository.loadLastDeviceId();
    if (lastId != null) {
      final match = _savedDevices.where((d) => d.id == lastId).firstOrNull;
      if (match != null && match.isPaired) {
        unawaited(_trySilentReconnect(match));
      }
    }
  }

  Future<void> _trySilentReconnect(TvDevice device) async {
    try {
      await _repository.connectToDevice(device);
    } catch (_) {
      // Keep UI clean on launch if TV is currently powered off / unreachable.
    }
  }

  void _onConnectionStateChanged(TvConnectionState next) {
    _connectionState = next;
    _savedDevices = _repository.savedDevices;
    if (next.errorMessage != null && next.errorMessage!.isNotEmpty) {
      _statusBanner = next.errorMessage;
    } else if (next.isConnected) {
      _statusBanner = null;
    }
    notifyListeners();
  }

  void selectTab(RemoteTab tab) {
    if (_selectedTab == tab) return;
    _selectedTab = tab;
    notifyListeners();
  }

  void clearBanner() {
    if (_statusBanner == null) return;
    _statusBanner = null;
    notifyListeners();
  }

  Future<void> toggleHaptics() async {
    _hapticsEnabled = !_hapticsEnabled;
    await _repository.saveHapticsEnabled(_hapticsEnabled);
    if (_hapticsEnabled) {
      unawaited(HapticFeedback.selectionClick());
    }
    notifyListeners();
  }

  Future<void> scanNetwork() async {
    if (_isScanning) return;
    _isScanning = true;
    notifyListeners();

    try {
      _discoveredDevices = await _repository.discoverDevices();
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<void> connectOrPair(TvDevice device) async {
    _statusBanner = null;
    notifyListeners();

    if (device.isPaired) {
      try {
        await _repository.connectToDevice(device);
        return;
      } catch (_) {
        // If the TV dropped the certificate or requires re-pairing, fall back
        // gracefully to PIN pairing.
        await startPairing(device);
      }
    } else {
      await startPairing(device);
    }
  }

  Future<void> startPairing(TvDevice device) async {
    _statusBanner = null;
    notifyListeners();
    try {
      await _repository.startPairing(device);
    } catch (e) {
      _statusBanner = _connectionState.errorMessage ?? e.toString();
      notifyListeners();
    }
  }

  Future<void> connectManualIp(
    String host, {
    String? name,
    bool forcePair = true,
  }) async {
    final trimmed = host.trim();
    if (trimmed.isEmpty) {
      _statusBanner = 'Please enter your CHiQ TV IP address (e.g. 192.168.1.42).';
      notifyListeners();
      return;
    }
    final existing =
        _savedDevices.where((d) => d.host == trimmed).firstOrNull;
    final device = (existing ??
            TvDevice(
              id: trimmed,
              name: (name == null || name.trim().isEmpty)
                  ? 'CHiQ ${ChiqTvProfile.model}'
                  : name.trim(),
              host: trimmed,
              model: ChiqTvProfile.model,
            ))
        .copyWith(isPaired: forcePair ? false : existing?.isPaired ?? false);

    await connectOrPair(device);
  }

  Future<String?> submitPairingPin(String hexPin) async {
    try {
      await _repository.submitPairingPin(hexPin);
      if (_hapticsEnabled) {
        unawaited(HapticFeedback.mediumImpact());
      }
      _savedDevices = _repository.savedDevices;
      notifyListeners();
      return null;
    } catch (e) {
      final msg = e is FormatException
          ? e.message
          : (e is StateError ? e.message : e.toString());
      return msg;
    }
  }

  Future<void> cancelPairing() async {
    await _repository.cancelPairing();
  }

  Future<void> startDemoMode({bool withPairing = false}) async {
    if (withPairing) {
      await _repository.startPairing(TvDevice.demoDevice);
    } else {
      await _repository.connectToDevice(TvDevice.demoDevice);
    }
  }

  Future<void> disconnect() async {
    await _repository.disconnect();
  }

  Future<void> removeSavedDevice(TvDevice device) async {
    await _repository.removeSavedDevice(device);
    _savedDevices = _repository.savedDevices;
    notifyListeners();
  }

  Future<void> pressKey(
    TvRemoteKey key, {
    RemoteKeyDirection direction = RemoteKeyDirection.shortPress,
  }) async {
    if (_hapticsEnabled) {
      unawaited(
        key == TvRemoteKey.power || key == TvRemoteKey.dpadCenter
            ? HapticFeedback.mediumImpact()
            : HapticFeedback.lightImpact(),
      );
    }
    if (!_connectionState.isConnected) {
      _statusBanner =
          'Connect to your CHiQ ${ChiqTvProfile.model} TV (or enable Demo TV) first.';
      notifyListeners();
      return;
    }
    try {
      await _repository.sendKey(key, direction: direction);
    } catch (e) {
      _statusBanner = 'Failed to send ${key.label}: $e';
      notifyListeners();
    }
  }

  Future<void> launchApp(TvStreamingApp app) async {
    if (_hapticsEnabled) {
      unawaited(HapticFeedback.mediumImpact());
    }
    if (!_connectionState.isConnected) {
      _statusBanner =
          'Connect to your CHiQ ${ChiqTvProfile.model} TV to launch ${app.label}.';
      notifyListeners();
      return;
    }
    try {
      await _repository.launchApp(app);
    } catch (e) {
      _statusBanner = 'Could not launch ${app.label}: $e';
      notifyListeners();
    }
  }

  Future<void> sendText(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (_hapticsEnabled) {
      unawaited(HapticFeedback.selectionClick());
    }
    if (!_connectionState.isConnected) {
      _statusBanner = 'Connect to your CHiQ TV before sending text.';
      notifyListeners();
      return;
    }
    try {
      await _repository.sendText(trimmed);
    } catch (e) {
      _statusBanner = 'Failed to send text: $e';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    super.dispose();
  }
}
