// Salinan sebelum migrasi dibatasi dua: yang pertama dan yang terbaru.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_copy.dart';

import '../../support/migration_harness.dart';
import '../../support/test_logger.dart';

void main() {
  setUpAll(bootstrapTestLogger);

  late Install install;
  setUp(() async {
    install = await Install.seeded(
      (store) =>
          store.box<Asset>().put(Asset(name: 'Dompet', type: 0, balance: 5)),
    );
  });
  tearDown(() => install.delete());

  List<String> names() =>
      [for (final f in install.copyFiles) f.uri.pathSegments.last]..sort();

  /// Percobaan migrasi yang dibatalkan setelah data berubah
  Future<void> attempt(String name) async {
    await install.open(
      (store) => store.box<Asset>().put(Asset(name: name, type: 0)),
    );
    await expectLater(
      install.migrate(currency: null),
      throwsA(isA<MigrationException>()),
    );
  }

  test('menyisakan yang pertama dan yang terbaru', () async {
    await attempt('a');
    final first = names().single;
    await attempt('b');
    await attempt('c');
    await attempt('d');

    expect(names(), hasLength(2));
    expect(names().first, first);
    expect(names().last, contains('-0004-'));
  });

  test('salinan dari pemulihan tidak ikut dihitung atau dibuang', () async {
    await attempt('a');
    await install.open(
      (store) => store.box<Asset>().put(Asset(name: 'pulih', type: 0)),
    );
    await copyDatabase(
      install.database,
      install.copies,
      prefix: restoreCopyPrefix,
    );
    await attempt('b');
    await attempt('c');

    expect(names().where((n) => n.startsWith(restoreCopyPrefix)), hasLength(1));
    expect(
      names().where((n) => n.startsWith(migrationCopyPrefix)),
      hasLength(2),
    );
  });

  test('yang di tengah tidak dibuang kalau salinan baru rusak', () async {
    install.copies.createSync(recursive: true);
    File copy(int number, String content) => File(
      '${install.copies.path}/$migrationCopyPrefix-000$number-20260101-000000.mdb',
    )..writeAsStringSync(content);
    copy(1, 'a');
    copy(2, 'b');
    final broken = copy(3, 'bukan database');

    await pruneMigrationCopies(install.copies, broken);

    expect(names(), hasLength(3));
  });
}
