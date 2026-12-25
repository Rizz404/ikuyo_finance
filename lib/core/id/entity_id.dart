import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:ulid/ulid.dart';

const _crockford = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
final _entityId = RegExp('^[$_crockford]{26}\$');

/// Server hanya menerima ID huruf besar
String toEntityId(String id) => id.toUpperCase();

String newEntityId() => toEntityId(Ulid().toString());

bool isEntityId(String id) => _entityId.hasMatch(id);

/// ID satu jenis data yang menjadi sama setelah dijadikan huruf besar,
/// dikelompokkan menurut ID hasilnya. Kosong berarti aman diubah.
Map<String, List<String>> entityIdCollisions(Iterable<String> ids) {
  final groups = <String, List<String>>{};
  for (final id in ids) {
    (groups[toEntityId(id)] ??= []).add(id);
  }
  groups.removeWhere((_, originals) => originals.length < 2);
  return groups;
}

/// ID tetap dari teks: 128 bit pertama SHA-256, ditulis seperti ULID
String hashEntityId(String text) {
  var value = BigInt.zero;
  for (final byte in sha256.convert(utf8.encode(text)).bytes.take(16)) {
    value = (value << 8) | BigInt.from(byte);
  }
  final chars = List.filled(26, '0');
  for (var i = 25; i >= 0; i--) {
    chars[i] = _crockford[(value & BigInt.from(31)).toInt()];
    value >>= 5;
  }
  return chars.join();
}

/// Rumus di `api-sync.md` backend; server menolak ID yang tidak sesuai.
/// [scheduledFor] berbentuk `YYYY-MM-DDTHH:MM`, waktu lokal tanpa zona.
String recurringTransactionId(String itemId, String scheduledFor) =>
    hashEntityId('ikuyo-recurring-v1:${toEntityId(itemId)}:$scheduledFor');
