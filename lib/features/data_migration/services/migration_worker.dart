/// Bagian migrasi yang berat, dijalankan di isolate pekerja supaya layar tetap
/// merespons. Semuanya fungsi tingkat atas dan hasilnya bisa dikirim antar
/// isolate. Pekerja tidak punya logger.
library;

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_check/services/data_inspector.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_migration.dart';
import 'package:ikuyo_finance/features/data_migration/services/legacy_converter.dart';
import 'package:ikuyo_finance/features/data_migration/services/migration_guard.dart';
import 'package:ikuyo_finance/features/data_migration/services/missed_schedules.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

// * Objek ObjectBox terikat store isolatenya dan tidak bisa dikirim
List<DataIssue> _detached(List<DataIssue> issues) => [
  for (final i in issues)
    DataIssue(
      kind: i.kind,
      entity: i.entity,
      ulid: i.ulid,
      label: i.label,
      value: i.value,
      source: '',
    ),
];

MigrationPreview previewInWorker(Store store, String? preferredCurrency) =>
    previewLegacyData(store, preferredCurrency);

MigrationCheck checkInWorker(Store store, CurrencyCode currency) {
  final check = checkLegacyData(store, currency);
  return MigrationCheck(
    blockers: _detached(check.blockers),
    rounding: check.rounding,
    openingShift: check.openingShift,
    assetNames: check.assetNames,
  );
}

/// Di dalam write transaction: gagal di mana pun berarti tidak ada yang berubah
void convertInWorker(
  Store store,
  (CurrencyCode, void Function(MigrationStep step)?) param,
) {
  final (currency, onStep) = param;
  MigrationGuard.whileWriting(() {
    // * Pengaman terakhir di bawah penjaga: hanya ada satu penulis pada satu
    // * waktu, jadi konversi kedua pasti melihat hasil yang pertama
    if (readDataVersion(store) >= currentDataVersion) {
      throw const MigrationException(MigrationFailure.busy);
    }
    convertAndVerify(store, currency, onStep: onStep);
    markMissedSchedules(store, DateTime.now());
  });
}

({
  Map<String, int> openingBalances,
  Map<String, String> assetNames,
  List<DataIssue> issues,
})
reportInWorker(Store store, bool _) {
  final assets = store.box<Asset>().getAll();
  return (
    openingBalances: {
      for (final a in assets)
        if (a.deletedAt == null) a.ulid: a.openingBalanceMinor!,
    },
    assetNames: {for (final a in assets) a.ulid: a.name},
    issues: _detached(inspectData(store).issues),
  );
}
