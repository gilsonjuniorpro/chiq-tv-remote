import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/models/tv_connection_state.dart';
import '../../domain/models/tv_device.dart';
import '../../domain/models/tv_remote_key.dart';
import '../protocol/cert_manager.dart';
import '../protocol/pairing_messages.dart';
import '../protocol/proto_wire.dart';
import '../protocol/remote_messages.dart';
import 'tv_client_interface.dart';

/// Real Android TV Remote Protocol v2 client over Wi-Fi (mTLS + Protobuf).
///
/// Communicates directly with the CHiQ L32G5NW Android TV on:
/// - TCP port 6467: mutual TLS pairing handshake with 6-char hex TV PIN
/// - TCP port 6466: persistent mutual TLS remote control session
class AndroidTvClient implements TvRemoteClient {
  AndroidTvClient({
    this.clientName = 'CHiQ TV Remote',
    this.serviceName = 'chiq-remote',
    this.connectionTimeout = const Duration(seconds: 8),
  });

  final String clientName;
  final String serviceName;
  final Duration connectionTimeout;

  final StreamController<TvConnectionState> _stateController =
      StreamController<TvConnectionState>.broadcast();

  TvConnectionState _state = const TvConnectionState();

  SecureSocket? _pairingSocket;
  StreamSubscription<Uint8List>? _pairingSub;
  final VarintFrameDecoder _pairingFramer = VarintFrameDecoder();
  Completer<void>? _pairingSecretAckCompleter;
  Uint8List? _pairingServerCertDer;
  ClientCredentials? _activeCredentials;
  TvDevice? _pairingDevice;

  SecureSocket? _remoteSocket;
  StreamSubscription<Uint8List>? _remoteSub;
  final VarintFrameDecoder _remoteFramer = VarintFrameDecoder();

  int _imeCounter = 0;
  int _imeFieldCounter = 0;

  @override
  Stream<TvConnectionState> get stateStream => _stateController.stream;

  @override
  TvConnectionState get currentState => _state;

  void _emit(TvConnectionState next) {
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  SecurityContext _buildSecurityContext(ClientCredentials credentials) {
    final ctx = SecurityContext(withTrustedRoots: false);
    ctx.useCertificateChainBytes(utf8.encode(credentials.certificatePem));
    ctx.usePrivateKeyBytes(utf8.encode(credentials.privateKeyPem));
    return ctx;
  }

  @override
  Future<void> startPairing(
    TvDevice device,
    ClientCredentials credentials,
  ) async {
    await disconnect();
    _activeCredentials = credentials;
    _pairingDevice = device;

    _emit(
      TvConnectionState(
        phase: TvConnectionPhase.connecting,
        activeDevice: device,
      ),
    );

    try {
      final ctx = _buildSecurityContext(credentials);
      final socket = await SecureSocket.connect(
        device.host,
        device.pairingPort,
        context: ctx,
        onBadCertificate: (_) => true,
        timeout: connectionTimeout,
      );
      _pairingSocket = socket;

      final serverCert = socket.peerCertificate;
      if (serverCert == null) {
        throw StateError('TV did not present a TLS certificate.');
      }
      _pairingServerCertDer = Uint8List.fromList(serverCert.der);

      final pinReadyCompleter = Completer<void>();
      _pairingFramer.clear();

      _pairingSub = socket.listen(
        (Uint8List chunk) {
          for (final frame in _pairingFramer.addChunk(chunk)) {
            _handlePairingFrame(frame, pinReadyCompleter);
          }
        },
        onError: (Object err) {
          if (!pinReadyCompleter.isCompleted) {
            pinReadyCompleter.completeError(err);
          }
          if (_pairingSecretAckCompleter != null &&
              !_pairingSecretAckCompleter!.isCompleted) {
            _pairingSecretAckCompleter!.completeError(err);
          }
          _emit(
            _state.copyWith(
              phase: TvConnectionPhase.error,
              errorMessage: 'Pairing connection error: $err',
            ),
          );
        },
        onDone: () {
          if (!pinReadyCompleter.isCompleted) {
            pinReadyCompleter.completeError(
              StateError('TV closed the pairing connection unexpectedly.'),
            );
          }
          if (_pairingSecretAckCompleter != null &&
              !_pairingSecretAckCompleter!.isCompleted) {
            _pairingSecretAckCompleter!.completeError(
              StateError('TV rejected the pairing secret or timed out.'),
            );
          }
        },
        cancelOnError: false,
      );

      // Step 1: Send PairingRequest
      socket.add(
        PairingMessageBuilder.buildPairingRequest(
          serviceName: serviceName,
          clientName: clientName,
        ),
      );
      await socket.flush();

      await pinReadyCompleter.future.timeout(
        connectionTimeout,
        onTimeout: () => throw TimeoutException(
          'Timed out waiting for CHiQ TV to show the pairing code.',
        ),
      );

      _emit(
        _state.copyWith(
          phase: TvConnectionPhase.pairingRequested,
          clearError: true,
        ),
      );
    } catch (e) {
      await _closePairingSocket();
      _emit(
        TvConnectionState(
          phase: TvConnectionPhase.error,
          activeDevice: device,
          errorMessage: _friendlyError(e, device),
        ),
      );
      rethrow;
    }
  }

  void _handlePairingFrame(
    Uint8List payload,
    Completer<void> pinReadyCompleter,
  ) {
    final msg = PairingResponse.decode(payload);
    if (!msg.isOk) {
      final reason = switch (msg.status) {
        PairingStatus.badSecret => 'Incorrect pairing PIN.',
        PairingStatus.badConfiguration =>
          'TV rejected pairing configuration.',
        _ => 'TV returned pairing error status ${msg.status}.',
      };
      final err = StateError(reason);
      if (!pinReadyCompleter.isCompleted) {
        pinReadyCompleter.completeError(err);
      } else if (_pairingSecretAckCompleter != null &&
          !_pairingSecretAckCompleter!.isCompleted) {
        _pairingSecretAckCompleter!.completeError(err);
      }
      return;
    }

    if (msg.hasPairingRequestAck) {
      // Step 2: Send PairingOption (6-char Hex PIN, Input role)
      _pairingSocket?.add(PairingMessageBuilder.buildPairingOption());
      _pairingSocket?.flush();
    } else if (msg.hasPairingOption) {
      // Step 3: Send PairingConfiguration
      _pairingSocket?.add(PairingMessageBuilder.buildPairingConfiguration());
      _pairingSocket?.flush();
    } else if (msg.hasPairingConfigurationAck) {
      // TV is now displaying the 6-character hex PIN on screen!
      if (!pinReadyCompleter.isCompleted) {
        pinReadyCompleter.complete();
      }
    } else if (msg.hasPairingSecretAck) {
      // Pairing succeeded!
      if (_pairingSecretAckCompleter != null &&
          !_pairingSecretAckCompleter!.isCompleted) {
        _pairingSecretAckCompleter!.complete();
      }
    }
  }

  @override
  Future<void> submitPairingPin(String hexPin) async {
    final socket = _pairingSocket;
    final creds = _activeCredentials;
    final serverCertDer = _pairingServerCertDer;
    final device = _pairingDevice;

    if (socket == null ||
        creds == null ||
        serverCertDer == null ||
        device == null) {
      throw StateError('No active pairing session. Tap Pair again.');
    }

    // Validate PIN check byte locally before transmitting to TV
    final secretDigest = CertManager.computeAndVerifyPairingSecret(
      clientCertDer: creds.certificateDer,
      serverCertDer: serverCertDer,
      hexPin: hexPin,
    );

    _emit(
      _state.copyWith(
        phase: TvConnectionPhase.pairingVerifying,
        clearError: true,
      ),
    );

    _pairingSecretAckCompleter = Completer<void>();
    socket.add(PairingMessageBuilder.buildPairingSecret(secretDigest));
    await socket.flush();

    try {
      await _pairingSecretAckCompleter!.future.timeout(
        connectionTimeout,
        onTimeout: () =>
            throw TimeoutException('Timed out waiting for TV pairing approval.'),
      );
      await _closePairingSocket();

      // Immediately transition into the paired remote control session on port 6466
      await connect(device.copyWith(isPaired: true), creds);
    } catch (e) {
      await _closePairingSocket();
      _emit(
        _state.copyWith(
          phase: TvConnectionPhase.error,
          errorMessage: _friendlyError(e, device),
        ),
      );
      rethrow;
    }
  }

  @override
  Future<void> cancelPairing() async {
    await _closePairingSocket();
    _emit(
      _state.copyWith(
        phase: TvConnectionPhase.disconnected,
        clearError: true,
      ),
    );
  }

  @override
  Future<void> connect(TvDevice device, ClientCredentials credentials) async {
    await _closePairingSocket();
    await _closeRemoteSocket();
    _activeCredentials = credentials;

    _emit(
      TvConnectionState(
        phase: TvConnectionPhase.connecting,
        activeDevice: device,
      ),
    );

    try {
      final ctx = _buildSecurityContext(credentials);
      final socket = await SecureSocket.connect(
        device.host,
        device.port,
        context: ctx,
        onBadCertificate: (_) => true,
        timeout: connectionTimeout,
      );
      _remoteSocket = socket;
      _remoteFramer.clear();

      final readyCompleter = Completer<void>();

      _remoteSub = socket.listen(
        (Uint8List chunk) {
          for (final frame in _remoteFramer.addChunk(chunk)) {
            _handleRemoteFrame(frame, readyCompleter);
          }
        },
        onError: (Object err) {
          if (!readyCompleter.isCompleted) {
            readyCompleter.completeError(err);
          }
          _emit(
            _state.copyWith(
              phase: TvConnectionPhase.error,
              errorMessage: _friendlyError(err, device),
            ),
          );
        },
        onDone: () {
          if (!readyCompleter.isCompleted) {
            readyCompleter.completeError(
              StateError(
                'TV closed remote session. Pair this phone with your CHiQ TV first.',
              ),
            );
          } else if (_state.isConnected) {
            _emit(
              _state.copyWith(
                phase: TvConnectionPhase.disconnected,
                errorMessage: 'Disconnected from ${device.name}.',
              ),
            );
          }
        },
        cancelOnError: false,
      );

      await readyCompleter.future.timeout(
        connectionTimeout,
        onTimeout: () => throw TimeoutException(
          'Timed out waiting for remote session handshake from ${device.name}.',
        ),
      );

      _emit(
        _state.copyWith(
          phase: TvConnectionPhase.connected,
          activeDevice: device.copyWith(
            isPaired: true,
            lastConnectedAt: DateTime.now(),
          ),
          clearError: true,
        ),
      );
    } catch (e) {
      await _closeRemoteSocket();
      _emit(
        TvConnectionState(
          phase: TvConnectionPhase.error,
          activeDevice: device,
          errorMessage: _friendlyError(e, device),
        ),
      );
      rethrow;
    }
  }

  void _handleRemoteFrame(
    Uint8List payload,
    Completer<void> readyCompleter,
  ) {
    final event = RemoteServerEvent.decode(payload);

    if (event.hasConfigure) {
      _remoteSocket?.add(RemoteMessageBuilder.buildConfigure());
      _remoteSocket?.flush();
    }

    if (event.hasSetActive) {
      _remoteSocket?.add(RemoteMessageBuilder.buildSetActive());
      _remoteSocket?.flush();
      if (!readyCompleter.isCompleted) {
        readyCompleter.complete();
      }
    }

    if (event.pingVal1 != null) {
      _remoteSocket?.add(RemoteMessageBuilder.buildPingResponse(event.pingVal1!));
      _remoteSocket?.flush();
    }

    if (event.hasStart && event.isStarted != null) {
      if (!readyCompleter.isCompleted) {
        readyCompleter.complete();
      }
      _emit(_state.copyWith(isPoweredOn: event.isStarted));
    }

    if (event.hasVolumeUpdate) {
      _emit(
        _state.copyWith(
          volumeLevel: event.volumeLevel ?? _state.volumeLevel,
          volumeMax: event.volumeMax ?? _state.volumeMax,
          isMuted: event.volumeMuted ?? _state.isMuted,
        ),
      );
    }

    if (event.imeCounter != null) {
      _imeCounter = event.imeCounter!;
    }
    if (event.imeFieldCounter != null) {
      _imeFieldCounter = event.imeFieldCounter!;
    }
    if (event.imeAppPackage != null && event.imeAppPackage!.isNotEmpty) {
      _emit(_state.copyWith(currentAppPackage: event.imeAppPackage));
    }
  }

  @override
  Future<void> sendKey(
    TvRemoteKey key, {
    RemoteKeyDirection direction = RemoteKeyDirection.shortPress,
  }) async {
    final socket = _remoteSocket;
    if (socket == null || !_state.isConnected) {
      throw StateError('Not connected to TV.');
    }
    socket.add(RemoteMessageBuilder.buildKeyInject(key, direction: direction));
    await socket.flush();
    _emit(_state.copyWith(lastCommandLabel: key.label));
  }

  @override
  Future<void> launchApp(TvStreamingApp app) async {
    final socket = _remoteSocket;
    if (socket == null || !_state.isConnected) {
      throw StateError('Not connected to TV.');
    }
    socket.add(RemoteMessageBuilder.buildAppLinkLaunch(app.deepLink));
    await socket.flush();
    _emit(
      _state.copyWith(
        lastCommandLabel: 'Open ${app.label}',
        currentAppPackage: app.packageName,
      ),
    );
  }

  @override
  Future<void> sendText(String text) async {
    final socket = _remoteSocket;
    if (socket == null || !_state.isConnected) {
      throw StateError('Not connected to TV.');
    }
    socket.add(
      RemoteMessageBuilder.buildImeBatchEdit(
        imeCounter: _imeCounter,
        fieldCounter: _imeFieldCounter,
        text: text,
      ),
    );
    await socket.flush();
    _emit(_state.copyWith(lastCommandLabel: 'Typed "$text"'));
  }

  @override
  Future<void> disconnect() async {
    await _closePairingSocket();
    await _closeRemoteSocket();
    _emit(
      const TvConnectionState(phase: TvConnectionPhase.disconnected),
    );
  }

  Future<void> _closePairingSocket() async {
    await _pairingSub?.cancel();
    _pairingSub = null;
    final s = _pairingSocket;
    _pairingSocket = null;
    try {
      await s?.close();
    } catch (_) {}
    _pairingFramer.clear();
    _pairingSecretAckCompleter = null;
    _pairingServerCertDer = null;
  }

  Future<void> _closeRemoteSocket() async {
    await _remoteSub?.cancel();
    _remoteSub = null;
    final s = _remoteSocket;
    _remoteSocket = null;
    try {
      await s?.close();
    } catch (_) {}
    _remoteFramer.clear();
  }

  String _friendlyError(Object err, TvDevice device) {
    if (err is SocketException) {
      return 'Could not reach ${device.name} (${device.host}). '
          'Make sure your phone and CHiQ TV are on the same Wi-Fi network.';
    }
    if (err is HandshakeException) {
      return 'TV TLS handshake rejected. Tap "Pair with PIN" to authorize this phone.';
    }
    if (err is TimeoutException) {
      return err.message ?? 'Connection to ${device.name} timed out.';
    }
    if (err is FormatException) {
      return err.message;
    }
    if (err is StateError) {
      return err.message;
    }
    return err.toString();
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _stateController.close();
  }
}
