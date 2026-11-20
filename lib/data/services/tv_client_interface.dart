import '../../domain/models/tv_connection_state.dart';
import '../../domain/models/tv_device.dart';
import '../../domain/models/tv_remote_key.dart';
import '../protocol/cert_manager.dart';

/// Abstract transport interface for controlling an Android TV.
/// Implemented by [AndroidTvClient] (real Wi-Fi mTLS Protocol v2) and
/// [DemoTvClient] (built-in simulator for testing without a TV nearby).
abstract class TvRemoteClient {
  Stream<TvConnectionState> get stateStream;
  TvConnectionState get currentState;

  Future<void> connect(TvDevice device, ClientCredentials credentials);
  Future<void> startPairing(TvDevice device, ClientCredentials credentials);
  Future<void> submitPairingPin(String hexPin);
  Future<void> cancelPairing();
  Future<void> disconnect();

  Future<void> sendKey(
    TvRemoteKey key, {
    RemoteKeyDirection direction = RemoteKeyDirection.shortPress,
  });
  Future<void> launchApp(TvStreamingApp app);
  Future<void> sendText(String text);

  Future<void> dispose();
}
