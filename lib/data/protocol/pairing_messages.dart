import 'dart:typed_data';

import 'proto_wire.dart';

/// Pairing protocol status codes from `pairingmessage.proto`.
class PairingStatus {
  const PairingStatus._();

  static const int unknown = 0;
  static const int ok = 200;
  static const int error = 400;
  static const int badConfiguration = 401;
  static const int badSecret = 402;
}

/// Role type constants from `pairingmessage.proto`.
class PairingRoleType {
  const PairingRoleType._();

  static const int unknown = 0;
  static const int input = 1;
  static const int output = 2;
}

/// Encoding type constants from `pairingmessage.proto`.
class PairingEncodingType {
  const PairingEncodingType._();

  static const int unknown = 0;
  static const int alphanumeric = 1;
  static const int numeric = 2;
  static const int hexadecimal = 3;
  static const int qrCode = 4;
}

/// Parsed incoming `PairingMessage` received on TCP port 6467.
class PairingResponse {
  const PairingResponse({
    required this.protocolVersion,
    required this.status,
    this.hasPairingRequestAck = false,
    this.serverName,
    this.hasPairingOption = false,
    this.hasPairingConfigurationAck = false,
    this.hasPairingSecretAck = false,
    this.serverSecret,
  });

  final int protocolVersion;
  final int status;
  final bool hasPairingRequestAck;
  final String? serverName;
  final bool hasPairingOption;
  final bool hasPairingConfigurationAck;
  final bool hasPairingSecretAck;
  final Uint8List? serverSecret;

  bool get isOk => status == PairingStatus.ok;

  static PairingResponse decode(Uint8List bytes) {
    final fields = ProtoReader(bytes).readAll();
    var protocolVersion = 0;
    var status = PairingStatus.unknown;
    var hasRequestAck = false;
    String? serverName;
    var hasOption = false;
    var hasConfigAck = false;
    var hasSecretAck = false;
    Uint8List? serverSecret;

    for (final field in fields) {
      switch (field.fieldNumber) {
        case 1:
          protocolVersion = field.asInt;
        case 2:
          status = field.asInt;
        case 11: // pairing_request_ack
          hasRequestAck = true;
          if (field.bytesValue != null && field.bytesValue!.isNotEmpty) {
            for (final sub in ProtoReader(field.bytesValue!).readAll()) {
              if (sub.fieldNumber == 1) {
                serverName = sub.asString;
              }
            }
          }
        case 20: // pairing_option
          hasOption = true;
        case 31: // pairing_configuration_ack
          hasConfigAck = true;
        case 41: // pairing_secret_ack
          hasSecretAck = true;
          if (field.bytesValue != null && field.bytesValue!.isNotEmpty) {
            for (final sub in ProtoReader(field.bytesValue!).readAll()) {
              if (sub.fieldNumber == 1) {
                serverSecret = sub.bytesValue;
              }
            }
          }
      }
    }

    return PairingResponse(
      protocolVersion: protocolVersion,
      status: status,
      hasPairingRequestAck: hasRequestAck,
      serverName: serverName,
      hasPairingOption: hasOption,
      hasPairingConfigurationAck: hasConfigAck,
      hasPairingSecretAck: hasSecretAck,
      serverSecret: serverSecret,
    );
  }
}

/// Builds framed `PairingMessage` packets for the Android TV Remote v2
/// pairing handshake on TCP port 6467.
class PairingMessageBuilder {
  const PairingMessageBuilder._();

  static Uint8List buildPairingRequest({
    required String serviceName,
    required String clientName,
  }) {
    final w = ProtoWriter()
      ..writeVarintField(1, 2) // protocol_version = 2
      ..writeVarintField(2, PairingStatus.ok) // status = STATUS_OK
      ..writeMessageField(10, (req) {
        req.writeStringField(1, serviceName);
        req.writeStringField(2, clientName);
      });
    return ProtoWriter.frame(w.toBytes());
  }

  static Uint8List buildPairingOption({
    int encodingType = PairingEncodingType.hexadecimal,
    int symbolLength = 6,
    int preferredRole = PairingRoleType.input,
  }) {
    final w = ProtoWriter()
      ..writeVarintField(1, 2)
      ..writeVarintField(2, PairingStatus.ok)
      ..writeMessageField(20, (opt) {
        opt.writeMessageField(1, (enc) {
          // input_encodings
          enc.writeVarintField(1, encodingType);
          enc.writeVarintField(2, symbolLength);
        });
        opt.writeVarintField(3, preferredRole);
      });
    return ProtoWriter.frame(w.toBytes());
  }

  static Uint8List buildPairingConfiguration({
    int encodingType = PairingEncodingType.hexadecimal,
    int symbolLength = 6,
    int clientRole = PairingRoleType.input,
  }) {
    final w = ProtoWriter()
      ..writeVarintField(1, 2)
      ..writeVarintField(2, PairingStatus.ok)
      ..writeMessageField(30, (cfg) {
        cfg.writeMessageField(1, (enc) {
          enc.writeVarintField(1, encodingType);
          enc.writeVarintField(2, symbolLength);
        });
        cfg.writeVarintField(2, clientRole);
      });
    return ProtoWriter.frame(w.toBytes());
  }

  static Uint8List buildPairingSecret(Uint8List sha256Digest) {
    final w = ProtoWriter()
      ..writeVarintField(1, 2)
      ..writeVarintField(2, PairingStatus.ok)
      ..writeMessageField(40, (sec) {
        sec.writeBytesField(1, sha256Digest);
      });
    return ProtoWriter.frame(w.toBytes());
  }
}
