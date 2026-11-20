import 'dart:convert';
import 'dart:typed_data';

/// Minimal, zero-dependency Protocol Buffers wire-format encoder.
///
/// Implements the subset of the Protobuf binary wire format used by the
/// Android TV Remote Protocol v2 (`pairingmessage.proto` and `remotemessage.proto`).
class ProtoWriter {
  final BytesBuilder _buffer = BytesBuilder(copy: false);

  void writeVarintField(int fieldNumber, int value) {
    if (value == 0) return;
    _writeTag(fieldNumber, 0);
    _writeVarint(value);
  }

  /// Writes a varint field even if [value] is 0 (required for proto2/explicit fields).
  void writeVarintFieldAlways(int fieldNumber, int value) {
    _writeTag(fieldNumber, 0);
    _writeVarint(value);
  }

  void writeBoolField(int fieldNumber, bool value, {bool force = false}) {
    if (!value && !force) return;
    _writeTag(fieldNumber, 0);
    _writeVarint(value ? 1 : 0);
  }

  void writeStringField(int fieldNumber, String value, {bool force = false}) {
    if (value.isEmpty && !force) return;
    writeBytesField(fieldNumber, Uint8List.fromList(utf8.encode(value)),
        force: force);
  }

  void writeBytesField(int fieldNumber, Uint8List bytes, {bool force = false}) {
    if (bytes.isEmpty && !force) return;
    _writeTag(fieldNumber, 2);
    _writeVarint(bytes.length);
    _buffer.add(bytes);
  }

  void writeMessageField(
    int fieldNumber,
    void Function(ProtoWriter writer) build, {
    bool allowEmpty = true,
  }) {
    final nested = ProtoWriter();
    build(nested);
    final payload = nested.toBytes();
    if (payload.isEmpty && !allowEmpty) return;
    _writeTag(fieldNumber, 2);
    _writeVarint(payload.length);
    _buffer.add(payload);
  }

  Uint8List toBytes() => _buffer.toBytes();

  /// Prefixes [payload] with its unsigned base-128 varint length,
  /// which is the framing format used by Android TV Remote Protocol v2.
  static Uint8List frame(Uint8List payload) {
    final out = BytesBuilder(copy: false);
    var v = payload.length;
    while (v >= 0x80) {
      out.addByte((v & 0x7F) | 0x80);
      v >>= 7;
    }
    out.addByte(v);
    out.add(payload);
    return out.toBytes();
  }

  void _writeTag(int fieldNumber, int wireType) {
    _writeVarint((fieldNumber << 3) | wireType);
  }

  void _writeVarint(int value) {
    var v = value;
    // Handle negative 32-bit/64-bit values safely via unsigned masking.
    if (v < 0) {
      var u = BigInt.from(v).toUnsigned(64);
      final mask7 = BigInt.from(0x7F);
      final high = BigInt.from(0x80);
      while (u >= high) {
        _buffer.addByte((u & mask7).toInt() | 0x80);
        u >>= 7;
      }
      _buffer.addByte(u.toInt());
      return;
    }
    while (v >= 0x80) {
      _buffer.addByte((v & 0x7F) | 0x80);
      v >>= 7;
    }
    _buffer.addByte(v);
  }
}

/// Decoded single field from a Protobuf binary message.
class ProtoField {
  const ProtoField({
    required this.fieldNumber,
    required this.wireType,
    this.varintValue,
    this.bytesValue,
  });

  final int fieldNumber;
  final int wireType;
  final int? varintValue;
  final Uint8List? bytesValue;

  String get asString =>
      bytesValue == null ? '' : utf8.decode(bytesValue!, allowMalformed: true);
  bool get asBool => (varintValue ?? 0) != 0;
  int get asInt => varintValue ?? 0;
}

/// Minimal, zero-dependency Protocol Buffers wire-format decoder.
class ProtoReader {
  ProtoReader(this._bytes);

  final Uint8List _bytes;
  int _offset = 0;

  List<ProtoField> readAll() {
    final fields = <ProtoField>[];
    while (_offset < _bytes.length) {
      final tag = _readVarint();
      final fieldNumber = tag >> 3;
      final wireType = tag & 0x07;
      switch (wireType) {
        case 0: // Varint
          fields.add(ProtoField(
            fieldNumber: fieldNumber,
            wireType: wireType,
            varintValue: _readVarint(),
          ));
        case 1: // 64-bit fixed
          final slice = _readBytes(8);
          fields.add(ProtoField(
            fieldNumber: fieldNumber,
            wireType: wireType,
            bytesValue: slice,
          ));
        case 2: // Length-delimited
          final length = _readVarint();
          final slice = _readBytes(length);
          fields.add(ProtoField(
            fieldNumber: fieldNumber,
            wireType: wireType,
            bytesValue: slice,
          ));
        case 5: // 32-bit fixed
          final slice = _readBytes(4);
          fields.add(ProtoField(
            fieldNumber: fieldNumber,
            wireType: wireType,
            bytesValue: slice,
          ));
        default:
          throw FormatException(
            'Unsupported protobuf wire type $wireType at offset $_offset',
          );
      }
    }
    return fields;
  }

  int _readVarint() {
    var result = 0;
    var shift = 0;
    while (_offset < _bytes.length) {
      final b = _bytes[_offset++];
      result |= (b & 0x7F) << shift;
      if ((b & 0x80) == 0) return result;
      shift += 7;
      if (shift > 63) {
        throw const FormatException('Protobuf varint overflow');
      }
    }
    throw const FormatException('Unexpected EOF while reading protobuf varint');
  }

  Uint8List _readBytes(int length) {
    if (length < 0 || _offset + length > _bytes.length) {
      throw FormatException(
        'Invalid protobuf length $length at offset $_offset (buffer ${_bytes.length})',
      );
    }
    final slice = Uint8List.sublistView(_bytes, _offset, _offset + length);
    _offset += length;
    return slice;
  }
}

/// Stateful decoder that accumulates TCP chunks and emits complete
/// varint-length-delimited Protobuf payloads.
class VarintFrameDecoder {
  final List<int> _buffer = <int>[];

  List<Uint8List> addChunk(List<int> chunk) {
    _buffer.addAll(chunk);
    final messages = <Uint8List>[];

    while (_buffer.isNotEmpty) {
      var length = 0;
      var shift = 0;
      var headerBytes = 0;
      var headerComplete = false;

      for (var i = 0; i < _buffer.length && i < 10; i++) {
        final b = _buffer[i];
        length |= (b & 0x7F) << shift;
        headerBytes = i + 1;
        if ((b & 0x80) == 0) {
          headerComplete = true;
          break;
        }
        shift += 7;
      }

      if (!headerComplete) break;
      if (_buffer.length < headerBytes + length) break;

      final payload = Uint8List.fromList(
        _buffer.sublist(headerBytes, headerBytes + length),
      );
      _buffer.removeRange(0, headerBytes + length);
      messages.add(payload);
    }

    return messages;
  }

  void clear() => _buffer.clear();
}
