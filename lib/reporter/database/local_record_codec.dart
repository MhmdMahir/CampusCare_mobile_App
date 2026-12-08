import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

class LocalRecordCodec {
  LocalRecordCodec(this._key);
  final Uint8List _key;
  static final _random = Random.secure();

  static Uint8List randomBytes(int count) =>
      Uint8List.fromList(List.generate(count, (_) => _random.nextInt(256)));

  Uint8List _convert(
    bool encrypt,
    Uint8List nonce,
    String recordKey,
    List<int> bytes,
  ) {
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        encrypt,
        AEADParameters(
          KeyParameter(_key),
          128,
          nonce,
          Uint8List.fromList(utf8.encode(recordKey)),
        ),
      );
    return cipher.process(Uint8List.fromList(bytes));
  }

  String encode(String recordKey, Object? value) {
    final nonce = randomBytes(12);
    final encrypted = _convert(
      true,
      nonce,
      recordKey,
      utf8.encode(jsonEncode(value)),
    );
    return base64Encode([...nonce, ...encrypted]);
  }

  Object? decode(String recordKey, String value) {
    final bytes = base64Decode(value);
    return jsonDecode(
      utf8.decode(
        _convert(false, bytes.sublist(0, 12), recordKey, bytes.sublist(12)),
      ),
    );
  }
}
