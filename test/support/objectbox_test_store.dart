import 'dart:io';

import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_migration.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Opens a throwaway ObjectBox store backed by a temp directory, so
/// repository/bloc tests hit a real store without touching the app's DB.
class ObjectBoxTestStore {
  final ObjectBoxStorage storage;
  final Directory _dir;

  ObjectBoxTestStore._(this.storage, this._dir);

  static Future<ObjectBoxTestStore> open({Directory? directory}) async {
    final dir =
        directory ??
        Directory.systemTemp.createTempSync('ikuyo_finance_test_db_');
    final store = await openStore(directory: dir.path);
    // * Seperti aplikasi: database yang dipakai sudah berformat baru
    if (directory == null) writeDataVersion(store, null);
    return ObjectBoxTestStore._(ObjectBoxStorage.forTesting(store), dir);
  }

  void close() {
    storage.close();
    if (_dir.existsSync()) {
      _dir.deleteSync(recursive: true);
    }
  }
}
