import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';

/// Holds the client's self-signed X.509 PEM certificate and PKCS#8 PEM private
/// key used for mutual TLS (mTLS) with Android TV Remote Protocol v2.
class ClientCredentials {
  const ClientCredentials({
    required this.certificatePem,
    required this.privateKeyPem,
  });

  final String certificatePem;
  final String privateKeyPem;

  Uint8List get certificateDer => _pemToDer(certificatePem);

  static Uint8List _pemToDer(String pem) {
    final lines = pem
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('-----'))
        .join();
    return Uint8List.fromList(base64.decode(lines));
  }
}

/// Extracted unsigned big-endian RSA public key parameters from an X.509 cert.
class RsaPublicKeyBytes {
  const RsaPublicKeyBytes({
    required this.modulus,
    required this.exponent,
  });

  final Uint8List modulus;
  final Uint8List exponent;
}

/// Generates self-signed RSA-2048 mTLS credentials, extracts RSA parameters
/// from DER X.509 certificates, and calculates/verifies the Android TV Remote
/// Protocol v2 SHA-256 pairing challenge secret.
class CertManager {
  const CertManager._();

  /// Generates a fresh 2048-bit RSA keypair and self-signed X.509 v3 cert in a
  /// background isolate so the Flutter UI stays 100% responsive.
  static Future<ClientCredentials> generateCredentials({
    String commonName = 'chiq-l32g5nw-remote',
  }) {
    return Isolate.run(() => generateCredentialsSync(commonName: commonName));
  }

  /// Synchronous variant (useful in tests or background isolates).
  static ClientCredentials generateCredentialsSync({
    String commonName = 'chiq-l32g5nw-remote',
    int bitLength = 2048,
  }) {
    final random = FortunaRandom();
    final secureRandom = Random.secure();
    final seed = Uint8List.fromList(
      List<int>.generate(32, (_) => secureRandom.nextInt(256)),
    );
    random.seed(KeyParameter(seed));

    final keyGen = RSAKeyGenerator()
      ..init(
        ParametersWithRandom(
          RSAKeyGeneratorParameters(BigInt.from(65537), bitLength, 64),
          random,
        ),
      );
    final pair = keyGen.generateKeyPair();
    final publicKey = pair.publicKey as RSAPublicKey;
    final privateKey = pair.privateKey as RSAPrivateKey;

    final pkcs8Der = _encodePkcs8PrivateKey(privateKey);
    final certDer = _encodeSelfSignedCert(
      publicKey: publicKey,
      privateKey: privateKey,
      commonName: commonName,
      serialBytes: Uint8List.fromList(
        List<int>.generate(12, (_) => secureRandom.nextInt(256)),
      ),
    );

    return ClientCredentials(
      certificatePem: _derToPem(certDer, 'CERTIFICATE'),
      privateKeyPem: _derToPem(pkcs8Der, 'PRIVATE KEY'),
    );
  }

  /// Extracts unsigned big-endian `(modulus, exponent)` bytes from any DER
  /// X.509 certificate (client cert or TV server cert from `peerCertificate.der`).
  static RsaPublicKeyBytes extractRsaPublicKey(Uint8List x509Der) {
    final certSeq = _DerNode.parse(x509Der);
    final certChildren = certSeq.children();
    if (certChildren.isEmpty) {
      throw const FormatException('Invalid X.509 certificate: empty sequence');
    }

    // TBSCertificate children:
    // [0] version (optional), serialNumber, signature, issuer, validity,
    // subject, subjectPublicKeyInfo, ...
    final tbsChildren = certChildren[0].children();
    var idx = 0;
    if (tbsChildren.isNotEmpty && tbsChildren[0].tag == 0xA0) {
      idx = 1; // skip explicit [0] version
    }
    final spkiIndex = idx + 5;
    if (tbsChildren.length <= spkiIndex) {
      throw const FormatException(
        'Invalid X.509 certificate: missing SubjectPublicKeyInfo',
      );
    }

    final spkiChildren = tbsChildren[spkiIndex].children();
    if (spkiChildren.length < 2 || spkiChildren[1].tag != 0x03) {
      throw const FormatException(
        'Invalid SubjectPublicKeyInfo: expected BIT STRING',
      );
    }

    final bitString = spkiChildren[1].content;
    if (bitString.length < 2 || bitString[0] != 0x00) {
      throw const FormatException('Invalid RSA public key BIT STRING');
    }

    final rsaPubDer = Uint8List.sublistView(bitString, 1);
    final rsaChildren = _DerNode.parse(rsaPubDer).children();
    if (rsaChildren.length < 2 ||
        rsaChildren[0].tag != 0x02 ||
        rsaChildren[1].tag != 0x02) {
      throw const FormatException('Invalid RSAPublicKey ASN.1 structure');
    }

    return RsaPublicKeyBytes(
      modulus: _stripLeadingZeros(rsaChildren[0].content),
      exponent: _stripLeadingZeros(rsaChildren[1].content),
    );
  }

  /// Computes the 32-byte SHA-256 pairing secret and verifies the TV's 6-char
  /// hexadecimal PIN check-byte.
  ///
  /// Throws a [FormatException] if the PIN is malformed or fails the check byte.
  static Uint8List computeAndVerifyPairingSecret({
    required Uint8List clientCertDer,
    required Uint8List serverCertDer,
    required String hexPin,
  }) {
    final cleanPin = hexPin.trim().toUpperCase();
    if (!RegExp(r'^[0-9A-F]{6}$').hasMatch(cleanPin)) {
      throw const FormatException(
        'Enter the 6-character hexadecimal code shown on your TV (0–9, A–F).',
      );
    }

    final pinBytes = _hexDecode(cleanPin);
    final expectedCheckByte = pinBytes[0];
    final nonceBytes = Uint8List.sublistView(pinBytes, 1); // last 2 bytes

    final digest = computePairingDigest(
      clientCertDer: clientCertDer,
      serverCertDer: serverCertDer,
      nonceBytes: nonceBytes,
    );

    if (digest[0] != expectedCheckByte) {
      throw const FormatException(
        'Code mismatch. Double-check the 6-character code on your CHiQ TV screen.',
      );
    }

    return digest;
  }

  /// Computes `SHA256(clientMod || clientExp || serverMod || serverExp || nonce)`.
  static Uint8List computePairingDigest({
    required Uint8List clientCertDer,
    required Uint8List serverCertDer,
    required Uint8List nonceBytes,
  }) {
    final clientKey = extractRsaPublicKey(clientCertDer);
    final serverKey = extractRsaPublicKey(serverCertDer);

    final payload = BytesBuilder(copy: false)
      ..add(clientKey.modulus)
      ..add(clientKey.exponent)
      ..add(serverKey.modulus)
      ..add(serverKey.exponent)
      ..add(nonceBytes);

    return Uint8List.fromList(sha256.convert(payload.toBytes()).bytes);
  }

  /// Builds a valid 6-char hex PIN for the given client/server certs and 2-byte
  /// nonce (used by the built-in Demo TV server and unit tests).
  static String derivePinForNonce({
    required Uint8List clientCertDer,
    required Uint8List serverCertDer,
    required Uint8List nonceBytes,
  }) {
    assert(nonceBytes.length == 2);
    final digest = computePairingDigest(
      clientCertDer: clientCertDer,
      serverCertDer: serverCertDer,
      nonceBytes: nonceBytes,
    );
    final pinBytes = Uint8List.fromList([digest[0], nonceBytes[0], nonceBytes[1]]);
    return pinBytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
  }

  // ---------------------------------------------------------------------------
  // ASN.1 DER Encoding helpers
  // ---------------------------------------------------------------------------

  static Uint8List _encodePkcs8PrivateKey(RSAPrivateKey key) {
    final n = key.modulus!;
    final e = key.publicExponent!;
    final d = key.privateExponent!;
    final p = key.p!;
    final q = key.q!;
    final dP = d % (p - BigInt.one);
    final dQ = d % (q - BigInt.one);
    final qInv = q.modInverse(p);

    final pkcs1 = _derSequence([
      _derInt(BigInt.zero),
      _derInt(n),
      _derInt(e),
      _derInt(d),
      _derInt(p),
      _derInt(q),
      _derInt(dP),
      _derInt(dQ),
      _derInt(qInv),
    ]);

    // rsaEncryption OID: 1.2.840.113549.1.1.1
    final algId = _derSequence([
      _derOid([1, 2, 840, 113549, 1, 1, 1]),
      _derNull(),
    ]);

    return _derSequence([
      _derInt(BigInt.zero),
      algId,
      _derOctetString(pkcs1),
    ]);
  }

  static Uint8List _encodeSelfSignedCert({
    required RSAPublicKey publicKey,
    required RSAPrivateKey privateKey,
    required String commonName,
    required Uint8List serialBytes,
  }) {
    // Ensure positive serial number (clear MSB of first byte, set bit 0).
    final serialCopy = Uint8List.fromList(serialBytes);
    serialCopy[0] = (serialCopy[0] & 0x7F) | 0x01;
    final serialInt = _bytesToBigInt(serialCopy);

    // sha256WithRSAEncryption OID: 1.2.840.113549.1.1.11
    final sigAlgId = _derSequence([
      _derOid([1, 2, 840, 113549, 1, 1, 11]),
      _derNull(),
    ]);

    // X.500 Name: CN=<commonName> (OID 2.5.4.3)
    final name = _derSequence([
      _derSet([
        _derSequence([
          _derOid([2, 5, 4, 3]),
          _derUtf8String(commonName),
        ]),
      ]),
    ]);

    final now = DateTime.now().toUtc();
    final notBefore = now.subtract(const Duration(days: 1));
    final notAfter = DateTime.utc(now.year + 20, now.month, now.day);
    final validity = _derSequence([
      _derTime(notBefore),
      _derTime(notAfter),
    ]);

    // SubjectPublicKeyInfo
    final rsaPubKey = _derSequence([
      _derInt(publicKey.modulus!),
      _derInt(publicKey.exponent!),
    ]);
    final spki = _derSequence([
      _derSequence([
        _derOid([1, 2, 840, 113549, 1, 1, 1]),
        _derNull(),
      ]),
      _derBitString(rsaPubKey),
    ]);

    // Extensions [3]: BasicConstraints (CA:FALSE) + ExtendedKeyUsage (clientAuth & serverAuth)
    final basicConstraintsExt = _derSequence([
      _derOid([2, 5, 29, 19]),
      _derOctetString(_derSequence(const [])),
    ]);
    final extKeyUsageExt = _derSequence([
      _derOid([2, 5, 29, 37]),
      _derOctetString(
        _derSequence([
          _derOid([1, 3, 6, 1, 5, 5, 7, 3, 2]), // clientAuth
          _derOid([1, 3, 6, 1, 5, 5, 7, 3, 1]), // serverAuth
        ]),
      ),
    ]);
    final extensions = _derExplicit(
      3,
      _derSequence([basicConstraintsExt, extKeyUsageExt]),
    );

    final tbsCert = _derSequence([
      _derExplicit(0, _derInt(BigInt.two)), // v3
      _derInt(serialInt),
      sigAlgId,
      name, // issuer
      validity,
      name, // subject
      spki,
      extensions,
    ]);

    // Sign TBSCertificate with SHA256withRSA (PKCS#1 v1.5)
    final signer = RSASigner(SHA256Digest(), '0609608648016503040201')
      ..init(true, PrivateKeyParameter<RSAPrivateKey>(privateKey));
    final signature = signer.generateSignature(tbsCert).bytes;

    return _derSequence([
      tbsCert,
      sigAlgId,
      _derBitString(signature),
    ]);
  }

  static String _derToPem(Uint8List der, String label) {
    final b64 = base64.encode(der);
    final buf = StringBuffer('-----BEGIN $label-----\n');
    for (var i = 0; i < b64.length; i += 64) {
      final end = (i + 64 < b64.length) ? i + 64 : b64.length;
      buf.writeln(b64.substring(i, end));
    }
    buf.writeln('-----END $label-----');
    return buf.toString();
  }

  static Uint8List _derWrap(int tag, Uint8List content) {
    final out = BytesBuilder(copy: false)..addByte(tag);
    final len = content.length;
    if (len < 0x80) {
      out.addByte(len);
    } else {
      final lenBytes = <int>[];
      var remaining = len;
      while (remaining > 0) {
        lenBytes.insert(0, remaining & 0xFF);
        remaining >>= 8;
      }
      out
        ..addByte(0x80 | lenBytes.length)
        ..add(lenBytes);
    }
    out.add(content);
    return out.toBytes();
  }

  static Uint8List _derSequence(List<Uint8List> items) {
    final b = BytesBuilder(copy: false);
    for (final item in items) {
      b.add(item);
    }
    return _derWrap(0x30, b.toBytes());
  }

  static Uint8List _derSet(List<Uint8List> items) {
    final b = BytesBuilder(copy: false);
    for (final item in items) {
      b.add(item);
    }
    return _derWrap(0x31, b.toBytes());
  }

  static Uint8List _derExplicit(int tagNum, Uint8List inner) =>
      _derWrap(0xA0 | tagNum, inner);

  static Uint8List _derNull() => Uint8List.fromList(const [0x05, 0x00]);

  static Uint8List _derOctetString(Uint8List bytes) => _derWrap(0x04, bytes);

  static Uint8List _derBitString(Uint8List bytes) {
    final content = Uint8List(bytes.length + 1);
    content[0] = 0x00; // 0 unused bits
    content.setRange(1, content.length, bytes);
    return _derWrap(0x03, content);
  }

  static Uint8List _derUtf8String(String s) =>
      _derWrap(0x0C, Uint8List.fromList(utf8.encode(s)));

  static Uint8List _derInt(BigInt value) {
    if (value == BigInt.zero) {
      return Uint8List.fromList(const [0x02, 0x01, 0x00]);
    }
    var hex = value.toRadixString(16);
    if (hex.length.isOdd) hex = '0$hex';
    final bytes = <int>[];
    for (var i = 0; i < hex.length; i += 2) {
      bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
    }
    // Prepend 0x00 if MSB is set so DER integer stays positive.
    if ((bytes.first & 0x80) != 0) {
      bytes.insert(0, 0x00);
    }
    return _derWrap(0x02, Uint8List.fromList(bytes));
  }

  static Uint8List _derOid(List<int> arcs) {
    final out = <int>[arcs[0] * 40 + arcs[1]];
    for (var i = 2; i < arcs.length; i++) {
      var v = arcs[i];
      if (v == 0) {
        out.add(0);
      } else {
        final chunk = <int>[];
        while (v > 0) {
          chunk.insert(0, v & 0x7F);
          v >>= 7;
        }
        for (var j = 0; j < chunk.length - 1; j++) {
          chunk[j] |= 0x80;
        }
        out.addAll(chunk);
      }
    }
    return _derWrap(0x06, Uint8List.fromList(out));
  }

  static Uint8List _derTime(DateTime utc) {
    String two(int n) => n.toString().padLeft(2, '0');
    if (utc.year >= 1950 && utc.year <= 2049) {
      final yy = two(utc.year % 100);
      final s =
          '$yy${two(utc.month)}${two(utc.day)}${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
      return _derWrap(0x17, Uint8List.fromList(ascii.encode(s))); // UTCTime
    }
    final yyyy = utc.year.toString().padLeft(4, '0');
    final s =
        '$yyyy${two(utc.month)}${two(utc.day)}${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
    return _derWrap(
        0x18, Uint8List.fromList(ascii.encode(s))); // GeneralizedTime
  }

  static Uint8List _stripLeadingZeros(Uint8List bytes) {
    var start = 0;
    while (start < bytes.length - 1 && bytes[start] == 0) {
      start++;
    }
    return Uint8List.fromList(bytes.sublist(start));
  }

  static Uint8List _hexDecode(String hex) {
    final out = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  static BigInt _bytesToBigInt(Uint8List bytes) {
    var result = BigInt.zero;
    for (final b in bytes) {
      result = (result << 8) | BigInt.from(b);
    }
    return result;
  }
}

class _DerNode {
  const _DerNode({
    required this.tag,
    required this.content,
    required this.totalLength,
  });

  final int tag;
  final Uint8List content;
  final int totalLength;

  static _DerNode parse(Uint8List data, [int offset = 0]) {
    if (offset + 2 > data.length) {
      throw const FormatException('Truncated ASN.1 DER node');
    }
    final tag = data[offset];
    var pos = offset + 1;
    var length = data[pos++];
    if ((length & 0x80) != 0) {
      final numBytes = length & 0x7F;
      if (numBytes == 0 || pos + numBytes > data.length) {
        throw const FormatException('Invalid ASN.1 DER length');
      }
      length = 0;
      for (var i = 0; i < numBytes; i++) {
        length = (length << 8) | data[pos++];
      }
    }
    if (pos + length > data.length) {
      throw const FormatException('ASN.1 DER content exceeds buffer');
    }
    final content = Uint8List.sublistView(data, pos, pos + length);
    return _DerNode(
      tag: tag,
      content: content,
      totalLength: (pos + length) - offset,
    );
  }

  List<_DerNode> children() {
    final list = <_DerNode>[];
    var offset = 0;
    while (offset < content.length) {
      final child = _DerNode.parse(content, offset);
      list.add(child);
      offset += child.totalLength;
    }
    return list;
  }
}
