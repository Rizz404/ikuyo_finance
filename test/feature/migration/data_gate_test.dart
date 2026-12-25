// Gerbang startup: data lama tidak pernah dipakai aplikasi.
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_gate.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_migration.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_version_file.dart';

import '../../support/migration_harness.dart';
import '../../support/test_logger.dart';

void main() {
  setUpAll(bootstrapTestLogger);

  Future<Install> legacy() => Install.seeded(
    (store) =>
        store.box<Asset>().put(Asset(name: 'Dompet', type: 0, balance: 5)),
  );

  DataMigration migration(Install install) =>
      DataMigration(database: install.database, copies: install.copies);

  test('dibatalkan atau gagal: tetap tidak boleh dibuka aplikasi', () async {
    final install = await legacy();
    addTearDown(install.delete);
    final before = await install.dump();

    expect(await isDataReady(install.database), isFalse);
    await expectLater(
      install.migrate(currency: null),
      throwsA(isA<MigrationException>()),
    );

    expect(await isDataReady(install.database), isFalse);
    expect(await prepareNewInstall(migration(install), null), isFalse);
    expect(await install.dump(), before);
  });

  test('siap setelah migrasi', () async {
    final install = await legacy();
    addTearDown(install.delete);

    await install.migrate();

    expect(await isDataReady(install.database), isTrue);
  });

  test('cermin yang mengaku sudah tidak dipercaya', () async {
    final install = await legacy();
    addTearDown(install.delete);
    writeDataVersionFile(install.database);

    expect(await isDataReady(install.database), isFalse);
    expect(isDataMigrated(install.database), isFalse);
  });

  test('instalasi baru langsung siap, tanpa salinan', () async {
    final install = Install.empty();
    addTearDown(install.delete);

    expect(await prepareNewInstall(migration(install), 'usd'), isTrue);

    expect(await isDataReady(install.database), isTrue);
    expect(install.copyFiles, isEmpty);
    expect(await install.open(readDataVersion), greaterThan(0));
  });
}
