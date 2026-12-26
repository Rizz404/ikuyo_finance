import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

const migrationCopyPrefix = 'sebelum-migrasi';
const restoreCopyPrefix = 'sebelum-pulihkan';

Future<Digest> fileDigest(File file) => sha256.bind(file.openRead()).first;

String _name(File file) => file.uri.pathSegments.last;

/// Nomor urut di nama file: jam perangkat bisa mundur, urutan pembuatan tidak
int _sequence(File file) =>
    int.tryParse(
      RegExp(r'-(\d{4,})-\d{8}-').firstMatch(_name(file))?.group(1) ?? '',
    ) ??
    0;

/// Tempat salinan database di aplikasi
Future<Directory> databaseCopiesDirectory() async => Directory(
  '${(await getApplicationDocumentsDirectory()).path}/ikuyo_finance_copies',
);

/// Salinan yang ada, terbaru dulu
List<File> listDatabaseCopies(Directory copies) {
  if (!copies.existsSync()) return [];
  final files = copies
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.mdb'))
      .toList();
  return files..sort((a, b) {
    final time = b.lastModifiedSync().compareTo(a.lastModifiedSync());
    return time != 0 ? time : _sequence(b).compareTo(_sequence(a));
  });
}

/// Menyalin lewat file sementara dan mencocokkan hash; [target] baru diganti
/// di langkah terakhir
Future<void> copyVerified(
  File source,
  File target, {
  void Function()? onWriting,
  void Function()? onStaged,
}) async {
  final temp = File('${target.path}.tmp');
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
  if (await fileDigest(temp) != await fileDigest(source)) {
    throw const FileSystemException('salinan database tidak sama dengan asli');
  }
  onStaged?.call();
  await temp.rename(target.path);
}

/// Menyalin data.mdb sebelum database dibuka. File lama tidak pernah ditimpa;
/// salinan yang isinya sama persis dipakai lagi (`created` false) agar
/// percobaan berulang tidak memenuhi penyimpanan.
Future<({File file, bool created})> copyDatabase(
  Directory database,
  Directory copies, {
  String prefix = migrationCopyPrefix,
  void Function()? onWriting,
}) async {
  final source = File('${database.path}/data.mdb');
  await copies.create(recursive: true);
  final digest = await fileDigest(source);

  var last = 0;
  for (final file in copies.listSync().whereType<File>()) {
    if (file.path.endsWith('.tmp')) {
      // * Sisa penyalinan yang terputus
      file.deleteSync();
      continue;
    }
    if (!file.path.endsWith('.mdb')) continue;
    if (await fileDigest(file) == digest) return (file: file, created: false);
    if (_name(file).startsWith(prefix) && _sequence(file) > last) {
      last = _sequence(file);
    }
  }

  final stamp = DateFormat('yyyyMMdd-HHmmss').format(DateTime.now());
  final number = '${last + 1}'.padLeft(4, '0');
  final target = File('${copies.path}/$prefix-$number-$stamp.mdb');
  await copyVerified(source, target, onWriting: onWriting);
  return (file: target, created: true);
}

/// Apakah [file] bisa dibuka sebagai database. Diuji pada salinannya, karena
/// membuka database menulis ke file itu
Future<bool> isReadableDatabase(File file) async {
  if (!file.existsSync() || file.lengthSync() == 0) return false;
  final scratch = await Directory.systemTemp.createTemp('ikuyo_check_');
  try {
    await file.copy('${scratch.path}/data.mdb');
    final store = await openStore(directory: scratch.path);
    try {
      store.box<Transaction>().count();
    } finally {
      store.close();
    }
    return true;
  } catch (_) {
    return false;
  } finally {
    await scratch.delete(recursive: true);
  }
}

/// Menyisakan salinan sebelum migrasi yang pertama dan yang terbaru. Yang di
/// tengah dibuang hanya kalau [newest] terbukti utuh. Salinan dari pemulihan
/// tidak dihitung
Future<void> pruneMigrationCopies(Directory copies, File newest) async {
  final files =
      listDatabaseCopies(
          copies,
        ).where((f) => _name(f).startsWith(migrationCopyPrefix)).toList()
        ..sort((a, b) => _sequence(a).compareTo(_sequence(b)));
  if (files.length <= 2 || !await isReadableDatabase(newest)) return;
  for (final file in files.sublist(1, files.length - 1)) {
    if (_name(file) != _name(newest)) file.deleteSync();
  }
}
