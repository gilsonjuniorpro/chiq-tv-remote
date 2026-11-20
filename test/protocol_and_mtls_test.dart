import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chiq_tv_remote/data/protocol/cert_manager.dart';
import 'package:chiq_tv_remote/data/protocol/pairing_messages.dart';
import 'package:chiq_tv_remote/data/protocol/proto_wire.dart';
import 'package:chiq_tv_remote/data/protocol/remote_messages.dart';
import 'package:chiq_tv_remote/data/repositories/tv_remote_repository.dart';
import 'package:chiq_tv_remote/data/services/android_tv_client.dart';
import 'package:chiq_tv_remote/data/services/demo_tv_client.dart';
import 'package:chiq_tv_remote/domain/models/tv_connection_state.dart';
import 'package:chiq_tv_remote/domain/models/tv_device.dart';
import 'package:chiq_tv_remote/domain/models/tv_remote_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ProtoWire & VarintFrameDecoder', () {
    test('reassembles fragmented multi-frame varint streams', () {
      final msg1 = PairingMessageBuilder.buildPairingRequest(
        serviceName: 'chiq-remote',
        clientName: 'iPhone',
      );
      final msg2 = RemoteMessageBuilder.buildKeyInject(TvRemoteKey.dpadCenter);
      final combined = Uint8List.fromList([...msg1, ...msg2]);

      final framer = VarintFrameDecoder();
      final decoded = <Uint8List>[];
      // Feed 2 bytes at a time to verify partial-header & partial-body handling.
      for (var i = 0; i < combined.length; i += 2) {
        final end = (i + 2 < combined.length) ? i + 2 : combined.length;
        decoded.addAll(framer.addChunk(combined.sublist(i, end)));
      }

      expect(decoded, hasLength(2));

      final fields1 = ProtoReader(decoded[0]).readAll();
      expect(fields1.firstWhere((f) => f.fieldNumber == 1).asInt, 2);
      expect(
        fields1.firstWhere((f) => f.fieldNumber == 2).asInt,
        PairingStatus.ok,
      );

      final fields2 = ProtoReader(decoded[1]).readAll();
      final keyInjectBytes =
          fields2.firstWhere((f) => f.fieldNumber == 10).bytesValue!;
      final kiFields = ProtoReader(keyInjectBytes).readAll();
      expect(
        kiFields.firstWhere((f) => f.fieldNumber == 1).asInt,
        TvRemoteKey.dpadCenter.keyCode,
      );
      expect(
        kiFields.firstWhere((f) => f.fieldNumber == 2).asInt,
        RemoteKeyDirection.shortPress.wireValue,
      );
    });
  });

  group('CertManager & Pairing Secret Cryptography', () {
    test('generates valid RSA X.509 cert and validates 6-char hex PIN', () {
      final clientCreds = CertManager.generateCredentialsSync(
        commonName: 'client-test',
        bitLength: 1024,
      );
      final serverCreds = CertManager.generateCredentialsSync(
        commonName: 'tv-test',
        bitLength: 1024,
      );

      final clientKey =
          CertManager.extractRsaPublicKey(clientCreds.certificateDer);
      final serverKey =
          CertManager.extractRsaPublicKey(serverCreds.certificateDer);

      // RSA-1024 modulus is 128 bytes unsigned; exponent 65537 is 0x01 0x00 0x01.
      expect(clientKey.modulus.length, 128);
      expect(serverKey.modulus.length, 128);
      expect(clientKey.exponent, Uint8List.fromList([0x01, 0x00, 0x01]));
      expect(serverKey.exponent, Uint8List.fromList([0x01, 0x00, 0x01]));

      final nonce = Uint8List.fromList([0x4A, 0x9C]);
      final validPin = CertManager.derivePinForNonce(
        clientCertDer: clientCreds.certificateDer,
        serverCertDer: serverCreds.certificateDer,
        nonceBytes: nonce,
      );
      expect(validPin.length, 6);

      final digest = CertManager.computeAndVerifyPairingSecret(
        clientCertDer: clientCreds.certificateDer,
        serverCertDer: serverCreds.certificateDer,
        hexPin: validPin,
      );
      expect(digest.length, 32);

      // Flipping the first hex character must fail the check-byte validation.
      final badFirstChar = validPin[0] == '0' ? '1' : '0';
      final wrongPin = '$badFirstChar${validPin.substring(1)}';
      expect(
        () => CertManager.computeAndVerifyPairingSecret(
          clientCertDer: clientCreds.certificateDer,
          serverCertDer: serverCreds.certificateDer,
          hexPin: wrongPin,
        ),
        throwsFormatException,
      );
    });
  });

  group('End-to-End Android TV Remote Protocol v2 mTLS Loopback', () {
    test('completes full pairing handshake, secret check, and remote session',
        () async {
      final clientCreds = CertManager.generateCredentialsSync(
        commonName: 'chiq-phone-client',
        bitLength: 1024,
      );
      final tvCreds = CertManager.generateCredentialsSync(
        commonName: 'CHiQ-L32G5NW',
        bitLength: 1024,
      );

      final serverCtx = SecurityContext(withTrustedRoots: false)
        ..useCertificateChainBytes(utf8.encode(tvCreds.certificatePem))
        ..usePrivateKeyBytes(utf8.encode(tvCreds.privateKeyPem))
        ..setTrustedCertificatesBytes(utf8.encode(clientCreds.certificatePem));

      final pairingNonce = Uint8List.fromList([0x2B, 0x7E]);
      final expectedPin = CertManager.derivePinForNonce(
        clientCertDer: clientCreds.certificateDer,
        serverCertDer: tvCreds.certificateDer,
        nonceBytes: pairingNonce,
      );
      final expectedDigest = CertManager.computePairingDigest(
        clientCertDer: clientCreds.certificateDer,
        serverCertDer: tvCreds.certificateDer,
        nonceBytes: pairingNonce,
      );

      // 1. Mock Pairing Server (port 6467 equivalent on ephemeral port)
      final pairingServer = await SecureServerSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
        serverCtx,
        requestClientCertificate: true,
      );

      pairingServer.listen((SecureSocket sock) {
        final framer = VarintFrameDecoder();
        sock.listen((Uint8List chunk) {
          for (final payload in framer.addChunk(chunk)) {
            final fields = ProtoReader(payload).readAll();
            final fieldNums = fields.map((f) => f.fieldNumber).toSet();

            if (fieldNums.contains(10)) {
              // PairingRequest -> PairingRequestAck (11)
              final ack = ProtoWriter()
                ..writeVarintField(1, 2)
                ..writeVarintField(2, PairingStatus.ok)
                ..writeMessageField(11, (a) {
                  a.writeStringField(1, 'CHiQ L32G5NW');
                });
              sock.add(ProtoWriter.frame(ack.toBytes()));
            } else if (fieldNums.contains(20)) {
              // PairingOption -> PairingOption (20)
              final opt = ProtoWriter()
                ..writeVarintField(1, 2)
                ..writeVarintField(2, PairingStatus.ok)
                ..writeMessageField(20, (o) {
                  o.writeVarintField(3, PairingRoleType.output);
                });
              sock.add(ProtoWriter.frame(opt.toBytes()));
            } else if (fieldNums.contains(30)) {
              // PairingConfiguration -> PairingConfigurationAck (31)
              final cfgAck = ProtoWriter()
                ..writeVarintField(1, 2)
                ..writeVarintField(2, PairingStatus.ok)
                ..writeMessageField(31, (_) {});
              sock.add(ProtoWriter.frame(cfgAck.toBytes()));
            } else if (fieldNums.contains(40)) {
              // PairingSecret -> verify digest -> PairingSecretAck (41)
              final secBytes =
                  fields.firstWhere((f) => f.fieldNumber == 40).bytesValue!;
              final secret = ProtoReader(secBytes)
                  .readAll()
                  .firstWhere((f) => f.fieldNumber == 1)
                  .bytesValue!;
              final matches = secret.length == expectedDigest.length &&
                  List<int>.generate(secret.length, (i) => i)
                      .every((i) => secret[i] == expectedDigest[i]);

              final secAck = ProtoWriter()
                ..writeVarintField(1, 2)
                ..writeVarintField(
                  2,
                  matches ? PairingStatus.ok : PairingStatus.badSecret,
                )
                ..writeMessageField(41, (a) {
                  a.writeBytesField(1, secret);
                });
              sock.add(ProtoWriter.frame(secAck.toBytes()));
            }
          }
        });
      });

      // 2. Mock Remote Control Server (port 6466 equivalent on ephemeral port)
      final receivedKeys = <int>[];
      final receivedAppLinks = <String>[];
      final receivedImeTexts = <String>[];
      final pongCompleter = Completer<int>();

      final remoteServer = await SecureServerSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
        serverCtx,
        requestClientCertificate: true,
      );

      remoteServer.listen((SecureSocket sock) {
        final framer = VarintFrameDecoder();

        // Send initial RemoteConfigure to start handshake
        final cfg = ProtoWriter()
          ..writeMessageField(1, (c) {
            c.writeVarintField(1, 622);
          });
        sock.add(ProtoWriter.frame(cfg.toBytes()));

        sock.listen((Uint8List chunk) {
          for (final payload in framer.addChunk(chunk)) {
            final fields = ProtoReader(payload).readAll();
            for (final f in fields) {
              if (f.fieldNumber == 1) {
                // Client replied RemoteConfigure -> send RemoteSetActive
                final sa = ProtoWriter()
                  ..writeMessageField(2, (s) => s.writeVarintField(1, 622));
                sock.add(ProtoWriter.frame(sa.toBytes()));
              } else if (f.fieldNumber == 2) {
                // Client replied RemoteSetActive -> send RemoteStart, Volume, Ping
                final start = ProtoWriter()
                  ..writeMessageField(40, (s) => s.writeBoolField(1, true));
                final vol = ProtoWriter()
                  ..writeMessageField(50, (v) {
                    v.writeVarintField(6, 100);
                    v.writeVarintField(7, 42);
                    v.writeBoolField(8, false, force: true);
                  });
                final ping = ProtoWriter()
                  ..writeMessageField(8, (p) => p.writeVarintField(1, 777));
                sock
                  ..add(ProtoWriter.frame(start.toBytes()))
                  ..add(ProtoWriter.frame(vol.toBytes()))
                  ..add(ProtoWriter.frame(ping.toBytes()));
              } else if (f.fieldNumber == 9 && f.bytesValue != null) {
                // RemotePingResponse
                final val1 = ProtoReader(f.bytesValue!)
                    .readAll()
                    .firstWhere((sf) => sf.fieldNumber == 1)
                    .asInt;
                if (!pongCompleter.isCompleted) pongCompleter.complete(val1);
              } else if (f.fieldNumber == 10 && f.bytesValue != null) {
                // RemoteKeyInject
                final keyCode = ProtoReader(f.bytesValue!)
                    .readAll()
                    .firstWhere((sf) => sf.fieldNumber == 1)
                    .asInt;
                receivedKeys.add(keyCode);
              } else if (f.fieldNumber == 21 && f.bytesValue != null) {
                // RemoteImeBatchEdit
                for (final sf in ProtoReader(f.bytesValue!).readAll()) {
                  if (sf.fieldNumber == 3 && sf.bytesValue != null) {
                    for (final ef in ProtoReader(sf.bytesValue!).readAll()) {
                      if (ef.fieldNumber == 2 && ef.bytesValue != null) {
                        for (final of in ProtoReader(ef.bytesValue!).readAll()) {
                          if (of.fieldNumber == 3) {
                            receivedImeTexts.add(of.asString);
                          }
                        }
                      }
                    }
                  }
                }
              } else if (f.fieldNumber == 90 && f.bytesValue != null) {
                // RemoteAppLinkLaunchRequest
                final link = ProtoReader(f.bytesValue!)
                    .readAll()
                    .firstWhere((sf) => sf.fieldNumber == 1)
                    .asString;
                receivedAppLinks.add(link);
              }
            }
          }
        });
      });

      final client = AndroidTvClient(
        connectionTimeout: const Duration(seconds: 5),
      );
      addTearDown(() async {
        await client.dispose();
        await pairingServer.close();
        await remoteServer.close();
      });

      final mockDevice = TvDevice(
        id: 'loopback-chiq',
        name: 'CHiQ L32G5NW',
        host: '127.0.0.1',
        port: remoteServer.port,
        pairingPort: pairingServer.port,
      );

      // Step A: Initiate pairing -> enters pairingRequested
      await client.startPairing(mockDevice, clientCreds);
      expect(client.currentState.phase, TvConnectionPhase.pairingRequested);

      // Step B: Submit valid 6-char hex PIN -> verifies & connects to port 6466
      await client.submitPairingPin(expectedPin);
      expect(client.currentState.phase, TvConnectionPhase.connected);

      // Wait briefly for initial telemetry & heartbeat pong
      expect(await pongCompleter.future.timeout(const Duration(seconds: 3)), 777);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(client.currentState.volumeLevel, 42);
      expect(client.currentState.volumeMax, 100);
      expect(client.currentState.isPoweredOn, isTrue);

      // Step C: Send real remote key, launch Netflix, and inject IME text
      await client.sendKey(TvRemoteKey.volumeUp);
      await client.launchApp(TvStreamingApp.netflix);
      await client.sendText('Stranger Things');
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(receivedKeys, contains(TvRemoteKey.volumeUp.keyCode));
      expect(receivedAppLinks, contains(TvStreamingApp.netflix.deepLink));
      expect(receivedImeTexts, contains('Stranger Things'));
    });
  });

  group('TvRemoteRepository Persistence', () {
    test('saves first newly paired TV after loading empty storage', () async {
      SharedPreferences.setMockInitialValues({
        'chiq_remote_client_cert_pem': 'DUMMY_CERT',
        'chiq_remote_client_key_pem': 'DUMMY_KEY',
      });
      final fakeRealClient = DemoTvClient();
      final repo = TvRemoteRepository(realClient: fakeRealClient);
      addTearDown(repo.dispose);

      expect(await repo.loadSavedDevices(), isEmpty);

      const realTv = TvDevice(
        id: '192.168.1.50',
        name: 'TV RENATA',
        host: '192.168.1.50',
        isDemo: false,
      );
      await repo.startPairing(realTv);
      final pin = fakeRealClient.currentState.demoPairingPin!;
      await repo.submitPairingPin(pin);

      expect(repo.savedDevices, hasLength(1));
      expect(repo.savedDevices.first.name, 'TV RENATA');
      expect(repo.savedDevices.first.isPaired, isTrue);
    });
  });
}
