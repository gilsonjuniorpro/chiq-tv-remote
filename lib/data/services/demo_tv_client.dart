import 'dart:async';
import 'dart:math';

import '../../domain/models/tv_connection_state.dart';
import '../../domain/models/tv_device.dart';
import '../../domain/models/tv_remote_key.dart';
import '../protocol/cert_manager.dart';
import 'tv_client_interface.dart';

/// Built-in simulator for a CHiQ L32G5NW Android TV.
///
/// Lets the user experience the 6-char hex PIN pairing flow, real-time volume,
/// power toggle, app switching, and keyboard input even when away from their TV.
class DemoTvClient implements TvRemoteClient {
  final StreamController<TvConnectionState> _controller =
      StreamController<TvConnectionState>.broadcast();

  TvConnectionState _state = const TvConnectionState();
  String? _expectedPin;

  @override
  Stream<TvConnectionState> get stateStream => _controller.stream;

  @override
  TvConnectionState get currentState => _state;

  void _emit(TvConnectionState next) {
    _state = next;
    if (!_controller.isClosed) {
      _controller.add(next);
    }
  }

  @override
  Future<void> startPairing(
    TvDevice device,
    ClientCredentials credentials,
  ) async {
    _emit(
      TvConnectionState(
        phase: TvConnectionPhase.connecting,
        activeDevice: device,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));

    final rng = Random();
    final pin = List<int>.generate(3, (_) => rng.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
    _expectedPin = pin;

    _emit(
      TvConnectionState(
        phase: TvConnectionPhase.pairingRequested,
        activeDevice: device,
        demoPairingPin: pin,
      ),
    );
  }

  @override
  Future<void> submitPairingPin(String hexPin) async {
    final clean = hexPin.trim().toUpperCase();
    if (_expectedPin != null && clean != _expectedPin) {
      throw FormatException(
        'PIN mismatch. Enter $_expectedPin shown for the Demo TV.',
      );
    }
    _emit(_state.copyWith(phase: TvConnectionPhase.pairingVerifying));
    await Future<void>.delayed(const Duration(milliseconds: 200));

    final device = (_state.activeDevice ?? TvDevice.demoDevice).copyWith(
      isPaired: true,
      lastConnectedAt: DateTime.now(),
    );
    _expectedPin = null;
    _emit(
      TvConnectionState(
        phase: TvConnectionPhase.connected,
        activeDevice: device,
        isPoweredOn: true,
        volumeLevel: 24,
        volumeMax: 100,
        isMuted: false,
        currentAppPackage: 'com.google.android.tvlauncher',
        lastCommandLabel: 'Paired with CHiQ L32G5NW (Demo)',
      ),
    );
  }

  @override
  Future<void> cancelPairing() async {
    _expectedPin = null;
    _emit(const TvConnectionState(phase: TvConnectionPhase.disconnected));
  }

  @override
  Future<void> connect(TvDevice device, ClientCredentials credentials) async {
    _emit(
      TvConnectionState(
        phase: TvConnectionPhase.connecting,
        activeDevice: device,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _emit(
      TvConnectionState(
        phase: TvConnectionPhase.connected,
        activeDevice: device.copyWith(
          isPaired: true,
          lastConnectedAt: DateTime.now(),
        ),
        isPoweredOn: true,
        volumeLevel: 24,
        volumeMax: 100,
        isMuted: false,
        currentAppPackage: 'com.google.android.tvlauncher',
        lastCommandLabel: 'Connected (Demo)',
      ),
    );
  }

  @override
  Future<void> sendKey(
    TvRemoteKey key, {
    RemoteKeyDirection direction = RemoteKeyDirection.shortPress,
  }) async {
    if (!_state.isConnected) return;

    var powered = _state.isPoweredOn;
    var vol = _state.volumeLevel;
    var muted = _state.isMuted;
    var appPkg = _state.currentAppPackage;

    switch (key) {
      case TvRemoteKey.power:
        powered = !powered;
      case TvRemoteKey.mute:
        muted = !muted;
      case TvRemoteKey.volumeUp:
        muted = false;
        vol = (vol + 2).clamp(0, _state.volumeMax);
      case TvRemoteKey.volumeDown:
        muted = false;
        vol = (vol - 2).clamp(0, _state.volumeMax);
      case TvRemoteKey.home:
        appPkg = 'com.google.android.tvlauncher';
      case TvRemoteKey.settings:
        appPkg = 'com.android.tv.settings';
      case TvRemoteKey.tvGuide:
      case TvRemoteKey.channelUp:
      case TvRemoteKey.channelDown:
        appPkg = 'com.google.android.tv.livechannels';
      default:
        break;
    }

    _emit(
      _state.copyWith(
        isPoweredOn: powered,
        volumeLevel: vol,
        isMuted: muted,
        currentAppPackage: appPkg,
        lastCommandLabel: key.label,
      ),
    );
  }

  @override
  Future<void> launchApp(TvStreamingApp app) async {
    if (!_state.isConnected) return;
    _emit(
      _state.copyWith(
        isPoweredOn: true,
        currentAppPackage: app.packageName,
        lastCommandLabel: 'Launched ${app.label}',
      ),
    );
  }

  @override
  Future<void> sendText(String text) async {
    if (!_state.isConnected) return;
    _emit(_state.copyWith(lastCommandLabel: 'Sent "$text"'));
  }

  @override
  Future<void> disconnect() async {
    _expectedPin = null;
    _emit(const TvConnectionState(phase: TvConnectionPhase.disconnected));
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}
