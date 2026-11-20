import 'dart:async';

import '../../domain/models/tv_connection_state.dart';
import '../../domain/models/tv_device.dart';
import '../../domain/models/tv_remote_key.dart';
import '../protocol/cert_manager.dart';
import '../services/android_tv_client.dart';
import '../services/demo_tv_client.dart';
import '../services/mdns_discovery_service.dart';
import '../services/tv_client_interface.dart';
import '../services/tv_storage_service.dart';

/// Single source of truth for discovering, pairing, connecting, and sending
/// commands to the user's CHiQ L32G5NW Android TV (or Demo TV).
class TvRemoteRepository {
  TvRemoteRepository({
    TvStorageService? storageService,
    MdnsDiscoveryService? discoveryService,
    TvRemoteClient? realClient,
    TvRemoteClient? demoClient,
  })  : _storage = storageService ?? TvStorageService(),
        _discovery = discoveryService ?? const MdnsDiscoveryService(),
        _realClient = realClient ?? AndroidTvClient(),
        _demoClient = demoClient ?? DemoTvClient() {
    _activeClient = _realClient;
    _realSub = _realClient.stateStream.listen((s) {
      if (_activeClient == _realClient) _emitState(s);
    });
    _demoSub = _demoClient.stateStream.listen((s) {
      if (_activeClient == _demoClient) _emitState(s);
    });
  }

  final TvStorageService _storage;
  final MdnsDiscoveryService _discovery;
  final TvRemoteClient _realClient;
  final TvRemoteClient _demoClient;

  late TvRemoteClient _activeClient;
  StreamSubscription<TvConnectionState>? _realSub;
  StreamSubscription<TvConnectionState>? _demoSub;

  final StreamController<TvConnectionState> _stateController =
      StreamController<TvConnectionState>.broadcast();

  TvConnectionState _state = const TvConnectionState();
  ClientCredentials? _credentials;
  List<TvDevice> _savedDevices = <TvDevice>[];

  Stream<TvConnectionState> get stateStream => _stateController.stream;
  TvConnectionState get currentState => _state;
  List<TvDevice> get savedDevices => List.unmodifiable(_savedDevices);

  void _emitState(TvConnectionState next) {
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  Future<ClientCredentials> ensureCredentials() async {
    if (_credentials != null) return _credentials!;
    final loaded = await _storage.loadCredentials();
    if (loaded != null) {
      _credentials = loaded;
      return loaded;
    }
    final generated = await CertManager.generateCredentials();
    await _storage.saveCredentials(generated);
    _credentials = generated;
    return generated;
  }

  Future<List<TvDevice>> loadSavedDevices() async {
    _savedDevices = List<TvDevice>.of(await _storage.loadSavedDevices());
    return savedDevices;
  }

  Future<String?> loadLastDeviceId() => _storage.loadLastDeviceId();
  Future<bool> loadHapticsEnabled() => _storage.loadHapticsEnabled();
  Future<void> saveHapticsEnabled(bool enabled) =>
      _storage.saveHapticsEnabled(enabled);

  Future<List<TvDevice>> discoverDevices() => _discovery.discover();

  Future<void> _selectClientFor(TvDevice device) async {
    final target = device.isDemo ? _demoClient : _realClient;
    if (_activeClient != target) {
      await _activeClient.disconnect();
      _activeClient = target;
    }
  }

  Future<void> connectToDevice(TvDevice device) async {
    await _selectClientFor(device);
    final creds = device.isDemo
        ? const ClientCredentials(certificatePem: '', privateKeyPem: '')
        : await ensureCredentials();
    await _activeClient.connect(device, creds);
    await _upsertSavedDevice(
      device.copyWith(isPaired: true, lastConnectedAt: DateTime.now()),
    );
    await _storage.saveLastDeviceId(device.id);
  }

  Future<void> startPairing(TvDevice device) async {
    await _selectClientFor(device);
    final creds = device.isDemo
        ? const ClientCredentials(certificatePem: '', privateKeyPem: '')
        : await ensureCredentials();
    await _activeClient.startPairing(device, creds);
  }

  Future<void> submitPairingPin(String hexPin) async {
    await _activeClient.submitPairingPin(hexPin);
    final device = _activeClient.currentState.activeDevice;
    if (device != null && _activeClient.currentState.isConnected) {
      await _upsertSavedDevice(
        device.copyWith(isPaired: true, lastConnectedAt: DateTime.now()),
      );
      await _storage.saveLastDeviceId(device.id);
    }
  }

  Future<void> cancelPairing() => _activeClient.cancelPairing();

  Future<void> disconnect() => _activeClient.disconnect();

  Future<void> removeSavedDevice(TvDevice device) async {
    _savedDevices = _savedDevices.where((d) => d.id != device.id).toList();
    await _storage.saveDevices(_savedDevices);
  }

  Future<void> _upsertSavedDevice(TvDevice device) async {
    if (device.isDemo) return;
    final updated = List<TvDevice>.of(_savedDevices);
    final idx = updated.indexWhere((d) => d.host == device.host);
    if (idx >= 0) {
      updated[idx] = device;
    } else {
      updated.insert(0, device);
    }
    _savedDevices = updated;
    await _storage.saveDevices(_savedDevices);
  }

  Future<void> sendKey(
    TvRemoteKey key, {
    RemoteKeyDirection direction = RemoteKeyDirection.shortPress,
  }) =>
      _activeClient.sendKey(key, direction: direction);

  Future<void> launchApp(TvStreamingApp app) => _activeClient.launchApp(app);

  Future<void> sendText(String text) => _activeClient.sendText(text);

  Future<void> dispose() async {
    await _realSub?.cancel();
    await _demoSub?.cancel();
    await _realClient.dispose();
    await _demoClient.dispose();
    await _stateController.close();
  }
}
