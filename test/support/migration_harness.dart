// Satu "instalasi" sementara untuk menjalankan mesin migrasi.
import 'dart:io';

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_migration.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

import 'migration_dump.dart';
import 'migration_fixtures.dart';

class Install {
  final Directory root;

  Install._(this.root);

  /// Instalasi yang sudah ada di [root], untuk proses anak
  Install.at(this.root);

  factory Install.empty() =>
      Install._(Directory.systemTemp.createTempSync('ikuyo_migration_'));

  factory Install.fromFixture(MigrationFixture fixture) {
    final install = Install.empty();
    install.database.createSync();
    File(
      '${fixture.directory.path}/db/data.mdb',
    ).copySync('${install.database.path}/data.mdb');
    return install;
  }

  /// Instalasi baru berisi data yang ditulis [seed] (format lama)
  static Future<Install> seeded(void Function(Store store) seed) async {
    final install = Install.empty();
    await install.open(seed);
    return install;
  }

  Directory get database => Directory('${root.path}/db');
  Directory get copies => Directory('${root.path}/copies');

  List<File> get copyFiles => !copies.existsSync()
      ? []
      : (copies.listSync().whereType<File>().toList()
          ..sort((a, b) => a.path.compareTo(b.path)));

  Future<T> open<T>(T Function(Store store) read) async {
    final store = await openStore(directory: database.path);
    try {
      return read(store);
    } finally {
      store.close();
    }
  }

  Future<Dump> dump() => open(dumpStore);

  Future<MigrationReport?> migrate({
    String? preference,
    CurrencyCode? currency = CurrencyCode.idr,
    bool approve = true,
    void Function(MigrationStep step)? onStep,
  }) => DataMigration(database: database, copies: copies, onStep: onStep).run(
    preferredCurrency: preference,
    chooseCurrency: (_) async => currency,
    approveRounding: (_) async => approve,
  );

  void delete() => root.deleteSync(recursive: true);
}

CurrencyCode currencyOf(MigrationFixture fixture) =>
    CurrencyCode.values.byName(fixture.expected['currency'] as String);
