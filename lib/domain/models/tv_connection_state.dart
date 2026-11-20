import 'tv_device.dart';

/// Lifecycle state of the connection to the CHiQ L32G5NW Android TV.
enum TvConnectionPhase {
  disconnected,
  connecting,
  pairingRequested,
  pairingVerifying,
  connected,
  error,
}

/// Immutable snapshot of the TV's live connection and telemetry state.
class TvConnectionState {
  const TvConnectionState({
    this.phase = TvConnectionPhase.disconnected,
    this.activeDevice,
    this.isPoweredOn = true,
    this.volumeLevel = 0,
    this.volumeMax = 100,
    this.isMuted = false,
    this.currentAppPackage,
    this.lastCommandLabel,
    this.errorMessage,
    this.demoPairingPin,
  });

  final TvConnectionPhase phase;
  final TvDevice? activeDevice;
  final bool isPoweredOn;
  final int volumeLevel;
  final int volumeMax;
  final bool isMuted;
  final String? currentAppPackage;
  final String? lastCommandLabel;
  final String? errorMessage;

  /// Only populated when connected to the built-in Demo TV so the user can
  /// preview the 6-char hex PIN pairing experience without a physical TV.
  final String? demoPairingPin;

  bool get isConnected => phase == TvConnectionPhase.connected;
  bool get isBusy =>
      phase == TvConnectionPhase.connecting ||
      phase == TvConnectionPhase.pairingVerifying;
  bool get awaitingPin => phase == TvConnectionPhase.pairingRequested;

  String get currentAppDisplayName {
    final pkg = currentAppPackage;
    if (pkg == null || pkg.isEmpty) return 'Android TV Home';
    if (pkg.contains('netflix')) return 'Netflix';
    if (pkg.contains('youtube')) return 'YouTube';
    if (pkg.contains('disney')) return 'Disney+';
    if (pkg.contains('amazonvideo') || pkg.contains('prime')) {
      return 'Prime Video';
    }
    if (pkg.contains('globo')) return 'Globoplay';
    if (pkg.contains('hbo') || pkg.contains('wbd.stream')) return 'Max';
    if (pkg.contains('spotify')) return 'Spotify';
    if (pkg.contains('apple')) return 'Apple TV';
    if (pkg.contains('vending')) return 'Google Play';
    if (pkg.contains('tvlauncher') || pkg.contains('leanback')) {
      return 'Android TV Home';
    }
    if (pkg.contains('settings')) return 'TV Settings';
    if (pkg.contains('livechannels') || pkg.contains('tvinput')) {
      return 'Live TV';
    }
    return pkg.split('.').last;
  }

  TvConnectionState copyWith({
    TvConnectionPhase? phase,
    TvDevice? activeDevice,
    bool clearActiveDevice = false,
    bool? isPoweredOn,
    int? volumeLevel,
    int? volumeMax,
    bool? isMuted,
    String? currentAppPackage,
    bool clearCurrentApp = false,
    String? lastCommandLabel,
    String? errorMessage,
    bool clearError = false,
    String? demoPairingPin,
    bool clearDemoPin = false,
  }) {
    return TvConnectionState(
      phase: phase ?? this.phase,
      activeDevice:
          clearActiveDevice ? null : (activeDevice ?? this.activeDevice),
      isPoweredOn: isPoweredOn ?? this.isPoweredOn,
      volumeLevel: volumeLevel ?? this.volumeLevel,
      volumeMax: volumeMax ?? this.volumeMax,
      isMuted: isMuted ?? this.isMuted,
      currentAppPackage: clearCurrentApp
          ? null
          : (currentAppPackage ?? this.currentAppPackage),
      lastCommandLabel: lastCommandLabel ?? this.lastCommandLabel,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      demoPairingPin:
          clearDemoPin ? null : (demoPairingPin ?? this.demoPairingPin),
    );
  }
}
