/// Hardware and protocol profile for the CHiQ L32G5NW Android TV
/// extracted from the user's TV label and physical remote control.
class ChiqTvProfile {
  const ChiqTvProfile._();

  static const String brand = 'CHiQ';
  static const String manufacturer = 'Changhong Europe Electric s.r.o.';
  static const String model = 'L32G5NW';
  static const String displayType = '32" HD LED (Backlighting) Smart TV';
  static const String powerSpec = '100–240V~ 50/60Hz · 55W';
  static const String audioSpec = 'Dolby Audio';
  static const String operatingSystem = 'Android TV';
  static const String serialNumber = 'GZB2H3H3CZE0000511';
  static const String assembledIn = 'Czech Republic';
  static const String protocolName = 'Android TV Remote Protocol v2';
  static const String mdnsServiceType = '_androidtvremote2._tcp.local';
  static const int pairingPort = 6467;
  static const int remotePort = 6466;
}

/// Represents a discoverable or saved Android TV on the local Wi-Fi network.
class TvDevice {
  const TvDevice({
    required this.id,
    required this.name,
    required this.host,
    this.port = ChiqTvProfile.remotePort,
    this.pairingPort = ChiqTvProfile.pairingPort,
    this.model = ChiqTvProfile.model,
    this.isPaired = false,
    this.isDemo = false,
    this.lastConnectedAt,
  });

  final String id;
  final String name;
  final String host;
  final int port;
  final int pairingPort;
  final String model;
  final bool isPaired;
  final bool isDemo;
  final DateTime? lastConnectedAt;

  static const TvDevice demoDevice = TvDevice(
    id: 'demo-chiq-l32g5nw',
    name: 'CHiQ L32G5NW (Demo TV)',
    host: '127.0.0.1',
    model: ChiqTvProfile.model,
    isPaired: false,
    isDemo: true,
  );

  TvDevice copyWith({
    String? id,
    String? name,
    String? host,
    int? port,
    int? pairingPort,
    String? model,
    bool? isPaired,
    bool? isDemo,
    DateTime? lastConnectedAt,
  }) {
    return TvDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      pairingPort: pairingPort ?? this.pairingPort,
      model: model ?? this.model,
      isPaired: isPaired ?? this.isPaired,
      isDemo: isDemo ?? this.isDemo,
      lastConnectedAt: lastConnectedAt ?? this.lastConnectedAt,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'host': host,
        'port': port,
        'pairingPort': pairingPort,
        'model': model,
        'isPaired': isPaired,
        'isDemo': isDemo,
        'lastConnectedAt': lastConnectedAt?.toIso8601String(),
      };

  factory TvDevice.fromJson(Map<String, Object?> json) {
    return TvDevice(
      id: json['id'] as String? ?? (json['host'] as String? ?? 'unknown'),
      name: json['name'] as String? ?? 'CHiQ L32G5NW',
      host: json['host'] as String? ?? '',
      port: (json['port'] as num?)?.toInt() ?? ChiqTvProfile.remotePort,
      pairingPort:
          (json['pairingPort'] as num?)?.toInt() ?? ChiqTvProfile.pairingPort,
      model: json['model'] as String? ?? ChiqTvProfile.model,
      isPaired: json['isPaired'] as bool? ?? false,
      isDemo: json['isDemo'] as bool? ?? false,
      lastConnectedAt: json['lastConnectedAt'] is String
          ? DateTime.tryParse(json['lastConnectedAt'] as String)
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TvDevice &&
          runtimeType == other.runtimeType &&
          host == other.host &&
          port == other.port &&
          isDemo == other.isDemo;

  @override
  int get hashCode => Object.hash(host, port, isDemo);
}
