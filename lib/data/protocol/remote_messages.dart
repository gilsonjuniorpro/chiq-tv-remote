import 'dart:typed_data';

import '../../domain/models/tv_remote_key.dart';
import 'proto_wire.dart';

/// Parsed incoming `RemoteMessage` received on TCP port 6466.
class RemoteServerEvent {
  const RemoteServerEvent({
    this.hasConfigure = false,
    this.configureCode,
    this.deviceModel,
    this.deviceVendor,
    this.hasSetActive = false,
    this.activeCode,
    this.pingVal1,
    this.hasStart = false,
    this.isStarted,
    this.hasVolumeUpdate = false,
    this.volumeLevel,
    this.volumeMax,
    this.volumeMuted,
    this.imeAppPackage,
    this.imeAppLabel,
    this.imeCounter,
    this.imeFieldCounter,
    this.imeTextValue,
  });

  final bool hasConfigure;
  final int? configureCode;
  final String? deviceModel;
  final String? deviceVendor;

  final bool hasSetActive;
  final int? activeCode;

  final int? pingVal1;

  final bool hasStart;
  final bool? isStarted;

  final bool hasVolumeUpdate;
  final int? volumeLevel;
  final int? volumeMax;
  final bool? volumeMuted;

  final String? imeAppPackage;
  final String? imeAppLabel;
  final int? imeCounter;
  final int? imeFieldCounter;
  final String? imeTextValue;

  static RemoteServerEvent decode(Uint8List bytes) {
    final fields = ProtoReader(bytes).readAll();

    var hasConfigure = false;
    int? configureCode;
    String? deviceModel;
    String? deviceVendor;

    var hasSetActive = false;
    int? activeCode;
    int? pingVal1;

    var hasStart = false;
    bool? isStarted;

    var hasVolumeUpdate = false;
    int? volumeLevel;
    int? volumeMax;
    bool? volumeMuted;

    String? imeAppPackage;
    String? imeAppLabel;
    int? imeCounter;
    int? imeFieldCounter;
    String? imeTextValue;

    for (final field in fields) {
      switch (field.fieldNumber) {
        case 1: // remote_configure
          hasConfigure = true;
          if (field.bytesValue != null) {
            for (final sub in ProtoReader(field.bytesValue!).readAll()) {
              if (sub.fieldNumber == 1) {
                configureCode = sub.asInt;
              } else if (sub.fieldNumber == 2 && sub.bytesValue != null) {
                for (final info in ProtoReader(sub.bytesValue!).readAll()) {
                  if (info.fieldNumber == 1) deviceModel = info.asString;
                  if (info.fieldNumber == 2) deviceVendor = info.asString;
                }
              }
            }
          }
        case 2: // remote_set_active
          hasSetActive = true;
          if (field.bytesValue != null) {
            for (final sub in ProtoReader(field.bytesValue!).readAll()) {
              if (sub.fieldNumber == 1) activeCode = sub.asInt;
            }
          }
        case 8: // remote_ping_request
          if (field.bytesValue != null) {
            for (final sub in ProtoReader(field.bytesValue!).readAll()) {
              if (sub.fieldNumber == 1) pingVal1 = sub.asInt;
            }
            pingVal1 ??= 0;
          }
        case 20: // remote_ime_key_inject
          if (field.bytesValue != null) {
            for (final sub in ProtoReader(field.bytesValue!).readAll()) {
              if (sub.fieldNumber == 1 && sub.bytesValue != null) {
                // RemoteAppInfo
                for (final app in ProtoReader(sub.bytesValue!).readAll()) {
                  if (app.fieldNumber == 1) imeCounter = app.asInt;
                  if (app.fieldNumber == 10) imeAppLabel = app.asString;
                  if (app.fieldNumber == 12) imeAppPackage = app.asString;
                }
              } else if (sub.fieldNumber == 2 && sub.bytesValue != null) {
                // RemoteTextFieldStatus
                for (final tf in ProtoReader(sub.bytesValue!).readAll()) {
                  if (tf.fieldNumber == 1) imeFieldCounter = tf.asInt;
                  if (tf.fieldNumber == 2) imeTextValue = tf.asString;
                }
              }
            }
          }
        case 40: // remote_start
          hasStart = true;
          isStarted = false;
          if (field.bytesValue != null) {
            for (final sub in ProtoReader(field.bytesValue!).readAll()) {
              if (sub.fieldNumber == 1) isStarted = sub.asBool;
            }
          }
        case 50: // remote_set_volume_level
          hasVolumeUpdate = true;
          volumeLevel = 0;
          volumeMax = 100;
          volumeMuted = false;
          if (field.bytesValue != null) {
            for (final sub in ProtoReader(field.bytesValue!).readAll()) {
              if (sub.fieldNumber == 6) volumeMax = sub.asInt;
              if (sub.fieldNumber == 7) volumeLevel = sub.asInt;
              if (sub.fieldNumber == 8) volumeMuted = sub.asBool;
            }
          }
      }
    }

    return RemoteServerEvent(
      hasConfigure: hasConfigure,
      configureCode: configureCode,
      deviceModel: deviceModel,
      deviceVendor: deviceVendor,
      hasSetActive: hasSetActive,
      activeCode: activeCode,
      pingVal1: pingVal1,
      hasStart: hasStart,
      isStarted: isStarted,
      hasVolumeUpdate: hasVolumeUpdate,
      volumeLevel: volumeLevel,
      volumeMax: volumeMax,
      volumeMuted: volumeMuted,
      imeAppPackage: imeAppPackage,
      imeAppLabel: imeAppLabel,
      imeCounter: imeCounter,
      imeFieldCounter: imeFieldCounter,
      imeTextValue: imeTextValue,
    );
  }
}

/// Builds framed `RemoteMessage` packets for active control on TCP port 6466.
class RemoteMessageBuilder {
  const RemoteMessageBuilder._();

  /// Feature bitmask supporting key injection, app links, power, volume & IME.
  static const int defaultFeatureCode = 622;

  static Uint8List buildConfigure({
    int code = defaultFeatureCode,
    String model = 'CHiQ Remote',
    String vendor = 'Flutter',
    String packageName = 'com.chiqremote.chiq_tv_remote',
    String appVersion = '1.0.0',
  }) {
    final w = ProtoWriter()
      ..writeMessageField(1, (cfg) {
        cfg.writeVarintField(1, code);
        cfg.writeMessageField(2, (info) {
          info.writeStringField(1, model);
          info.writeStringField(2, vendor);
          info.writeVarintField(3, 1);
          info.writeStringField(4, '1');
          info.writeStringField(5, packageName);
          info.writeStringField(6, appVersion);
        });
      });
    return ProtoWriter.frame(w.toBytes());
  }

  static Uint8List buildSetActive({int active = defaultFeatureCode}) {
    final w = ProtoWriter()
      ..writeMessageField(2, (sa) {
        sa.writeVarintField(1, active);
      });
    return ProtoWriter.frame(w.toBytes());
  }

  static Uint8List buildPingResponse(int val1) {
    final w = ProtoWriter()
      ..writeMessageField(9, (pong) {
        pong.writeVarintFieldAlways(1, val1);
      });
    return ProtoWriter.frame(w.toBytes());
  }

  static Uint8List buildKeyInject(
    TvRemoteKey key, {
    RemoteKeyDirection direction = RemoteKeyDirection.shortPress,
  }) {
    final w = ProtoWriter()
      ..writeMessageField(10, (ki) {
        ki.writeVarintField(1, key.keyCode);
        ki.writeVarintField(2, direction.wireValue);
      });
    return ProtoWriter.frame(w.toBytes());
  }

  static Uint8List buildAppLinkLaunch(String appLinkUri) {
    final w = ProtoWriter()
      ..writeMessageField(90, (launch) {
        launch.writeStringField(1, appLinkUri);
      });
    return ProtoWriter.frame(w.toBytes());
  }

  /// Sends direct UTF-8 text into the currently focused Android TV text field.
  static Uint8List buildImeBatchEdit({
    required int imeCounter,
    required int fieldCounter,
    required String text,
  }) {
    final w = ProtoWriter()
      ..writeMessageField(21, (batch) {
        batch.writeVarintFieldAlways(1, imeCounter);
        batch.writeVarintFieldAlways(2, fieldCounter);
        batch.writeMessageField(3, (editInfo) {
          editInfo.writeVarintField(1, 2); // insert / replace
          editInfo.writeMessageField(2, (obj) {
            obj.writeVarintFieldAlways(1, 0); // start
            obj.writeVarintFieldAlways(2, text.length); // end
            obj.writeStringField(3, text, force: true); // value
          });
        });
      });
    return ProtoWriter.frame(w.toBytes());
  }
}
