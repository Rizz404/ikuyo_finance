import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

Future<Digest> _hash(File file) => sha256.bind(file.openRead()).first;

/// Tempat salinan sebelum migrasi di aplikasi
Future<Directory> databaseCopiesDirectory() async => Directory(
  '${(await getApplicationDocumentsDirectory()).path}/ikuyo_finance_copies',
);

/// Salinan yang ada, terbaru dulu
List<File> listDatabaseCopies(Directory copies) => !copies.existsSync()
    ? []
    : (copies
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.mdb'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path)));

/// Menyalin data.mdb sebelum database dibuka. Ditulis ke file sementara,
/// dicocokkan hash-nya, baru diberi nama. File lama tidak pernah ditimpa;
/// salinan yang isinya sama persis dipakai lagi (`created` false) agar
/// percobaan berulang tidak memenuhi penyimpanan.
Future<({File file, bool created})> copyDatabase(
  Directory database,
  Directory copies, {
  void Function()? onWriting,
}) async {
  final source = File('${database.path}/data.mdb');
  await copies.create(recursive: true);
  final digest = await _hash(source);

  for (final file in copies.listSync().whereType<File>()) {
    if (file.path.endsWith('.tmp')) {
      // * Sisa penyalinan yang terputus
      file.deleteSync();
    } else if (file.path.endsWith('.mdb') && await _hash(file) == digest) {
      return (file: file, created: false);
    }
  }

  final temp = File('${copies.path}/copy.tmp');
  final output = await temp.open(mode: FileMode.write);
  try {
    await for (final chunk in source.openRead()) {
      await output.writeFrom(chunk);
      onWriting?.call();
    }
    await output.flush();
  } finally {
    await output.close();
  }
  if (await _hash(temp) != digest) {
    throw const FileSystemException('salinan database tidak sama dengan asli');
  }

  final stamp = DateFormat('yyyyMMdd-HHmmss').format(DateTime.now());
  var target = File('${copies.path}/sebelum-migrasi-$stamp.mdb');
  for (var i = 2; target.existsSync(); i++) {
    target = File('${copies.path}/sebelum-migrasi-$stamp-$i.mdb');
  }
  return (file: await temp.rename(target.path), created: true);
}
