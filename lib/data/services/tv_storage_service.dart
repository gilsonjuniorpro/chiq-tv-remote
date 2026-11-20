import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/tv_device.dart';
import '../protocol/cert_manager.dart';

/// Persists the client's self-signed mTLS certificate/private key and saved
/// TV devices locally on Android and iOS so pairing only happens once.
class TvStorageService {
  static const String _kCertPem = 'chiq_remote_client_cert_pem';
  static const String _kKeyPem = 'chiq_remote_client_key_pem';
  static const String _kSavedDevices = 'chiq_remote_saved_devices_v1';
  static const String _kLastDeviceId = 'chiq_remote_last_device_id';
  static const String _kHapticsEnabled = 'chiq_remote_haptics_enabled';

  Future<ClientCredentials?> loadCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final cert = prefs.getString(_kCertPem);
    final key = prefs.getString(_kKeyPem);
    if (cert == null || key == null || cert.isEmpty || key.isEmpty) {
      return null;
    }
    return ClientCredentials(certificatePem: cert, privateKeyPem: key);
  }

  Future<void> saveCredentials(ClientCredentials creds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCertPem, creds.certificatePem);
    await prefs.setString(_kKeyPem, creds.privateKeyPem);
  }

  Future<List<TvDevice>> loadSavedDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSavedDevices);
    if (raw == null || raw.isEmpty) return <TvDevice>[];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(TvDevice.fromJson)
          .toList();
    } catch (_) {
      return <TvDevice>[];
    }
  }

  Future<void> saveDevices(List<TvDevice> devices) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(devices.map((d) => d.toJson()).toList());
    await prefs.setString(_kSavedDevices, encoded);
  }

  Future<String?> loadLastDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kLastDeviceId);
  }

  Future<void> saveLastDeviceId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_kLastDeviceId);
    } else {
      await prefs.setString(_kLastDeviceId, id);
    }
  }

  Future<bool> loadHapticsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kHapticsEnabled) ?? true;
  }

  Future<void> saveHapticsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kHapticsEnabled, enabled);
  }
}
