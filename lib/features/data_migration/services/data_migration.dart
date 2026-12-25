/// Mesin migrasi data tahap 4. Belum dipasang ke aplikasi (bagian 6).
library;

import 'dart:io';

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/service/currency_migration_service.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/backup/models/backup_data.dart';
import 'package:ikuyo_finance/features/backup/repositories/backup_repository_impl.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_check/services/data_inspector.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_version_file.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_copy.dart';
import 'package:ikuyo_finance/features/data_migration/services/legacy_converter.dart';
import 'package:ikuyo_finance/features/data_migration/services/migration_guard.dart';
import 'package:ikuyo_finance/features/data_migration/services/migration_verifier.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

int readDataVersion(Store store) =>
    store.box<DataVersion>().getAll().firstOrNull?.version ?? 0;

void writeDataVersion(Store store, CurrencyCode? legacyCurrency) {
  final box = store.box<DataVersion>();
  final row = DataVersion(
    id: box.getAll().firstOrNull?.id ?? 0,
    version: currentDataVersion,
    legacyCurrency: legacyCurrency?.name,
  );
  box.put(row);
}

/// Konversi, penanda, dan pencocokan. Panggil di dalam write transaction:
/// gagal di mana pun berarti tidak ada yang berubah.
void convertAndVerify(
  Store store,
  CurrencyCode currency, {
  void Function(MigrationStep step)? onStep,
}) {
  final before = LegacySnapshot.read(store);
  convertLegacyData(
    store,
    currency,
    onTable: () => onStep?.call(MigrationStep.converting),
  );
  CurrencyMigrationService(
    ObjectBoxStorage.wrap(store),
  ).markStoredCurrency(currency);
  writeDataVersion(store, currency);
  onStep?.call(MigrationStep.converted);
  before.verify(store, currency);
  onStep?.call(MigrationStep.verified);
}

void _ensureAllowed(MigrationCheck check, {required bool roundingApproved}) {
  if (check.blockers.isNotEmpty) {
    throw MigrationException(
      check.blockers.any((i) => i.kind == DataIssueKind.idCollision)
          ? MigrationFailure.idCollision
          : MigrationFailure.amountNotConvertible,
      rows: check.blockers,
    );
  }
  if (check.rounding.isNotEmpty && !roundingApproved) {
    throw MigrationException(
      MigrationFailure.roundingDeclined,
      rounding: check.rounding,
    );
  }
}

/// Impor backup 1.x/2.x ke data format baru, dengan aturan yang sama persis
/// dengan migrasi. Seluruh isi diganti dalam satu transaksi.
void importLegacyBackup(
  Store store,
  BackupData data, {
  required bool roundingApproved,
}) {
  store.runInTransaction(TxMode.write, () {
    BackupRepositoryImpl(
      ObjectBoxStorage.wrap(store),
    ).replaceAllFromLegacy(data);
    final currency = data.currency!.currencyCode!;
    _ensureAllowed(
      checkLegacyData(store, currency),
      roundingApproved: roundingApproved,
    );
    convertAndVerify(store, currency);
  });
}

class DataMigration {
  /// Direktori ObjectBox (berisi data.mdb)
  final Directory database;

  /// Tempat salinan sebelum migrasi; hanya pengguna yang menghapus isinya
  final Directory copies;

  final void Function(MigrationStep step)? onStep;

  const DataMigration({
    required this.database,
    required this.copies,
    this.onStep,
  });

  /// Mengembalikan null kalau tidak ada yang perlu dimigrasi (instalasi baru
  /// atau sudah selesai). Melempar [MigrationException] kalau tidak dijalankan.
  Future<MigrationReport?> run({
    required String? preferredCurrency,
    required Future<CurrencyCode?> Function(MigrationPreview preview)
    chooseCurrency,
    required Future<bool> Function(MigrationCheck check) approveRounding,
  }) async {
    await database.create(recursive: true);
    final guard = await MigrationGuard.tryAcquire(database);
    if (guard == null) throw const MigrationException(MigrationFailure.busy);
    Store? store;
    try {
      _step(MigrationStep.locked);
      final fresh = !File('${database.path}/data.mdb').existsSync();
      // * Disalin sebelum dibuka: membuka dengan model baru sudah menulis skema
      // shortcut: aplikasi yang mati di antara commit dan penulisan cermin,
      // * lalu mati lagi sebelum salinan barunya dibuang, meninggalkan salinan
      // * data baru di folder salinan; salinan lama tetap ada
      var copy = fresh || isDataMigrated(database) ? null : await _copy();
      store = await openStore(directory: database.path);

      // * Database kosong (instalasi baru, juga kalau terputus saat pertama
      // * dibuat) tidak punya apa pun untuk dikonversi
      final migrated = readDataVersion(store) >= currentDataVersion;
      if (migrated || !_hasData(store)) {
        if (!migrated) {
          // * Belum ada nominal: pakai preferensi, atau IDR seperti aplikasi
          CurrencyMigrationService(
            ObjectBoxStorage.wrap(store),
          ).resolveStoredCurrency(
            CurrencyCode.values
                    .where((c) => c.name == preferredCurrency)
                    .firstOrNull ??
                CurrencyCode.idr,
          );
          writeDataVersion(store, null);
        }
        writeDataVersionFile(database);
        // * Salinan data yang ternyata sudah dimigrasi bukan salinan "sebelum
        // * migrasi"; hanya file yang baru saja dibuat yang boleh dibuang
        if (copy != null && copy.created) copy.file.deleteSync();
        return null;
      }
      if (copy == null) {
        // * Cermin mengaku sudah, database belum: database yang dipercaya
        store.close();
        store = null;
        copy = await _copy();
        store = await openStore(directory: database.path);
      }
      _step(MigrationStep.opened);

      final currency = await chooseCurrency(
        previewLegacyData(store, preferredCurrency),
      );
      if (currency == null) {
        throw const MigrationException(MigrationFailure.currencyNotChosen);
      }
      final check = checkLegacyData(store, currency);
      // * Jangan minta persetujuan pembulatan kalau migrasi pasti batal
      _ensureAllowed(
        check,
        roundingApproved:
            check.blockers.isNotEmpty ||
            check.rounding.isEmpty ||
            await approveRounding(check),
      );
      _step(MigrationStep.chosen);

      final opened = store;
      opened.runInTransaction(TxMode.write, () {
        // * Pengaman terakhir di bawah penjaga: hanya ada satu penulis pada
        // * satu waktu, jadi konversi kedua pasti melihat hasil yang pertama
        if (readDataVersion(opened) >= currentDataVersion) {
          throw const MigrationException(MigrationFailure.busy);
        }
        convertAndVerify(opened, currency, onStep: onStep);
      });
      _step(MigrationStep.committed);
      writeDataVersionFile(database);
      _step(MigrationStep.done);
      logInfo('Migrasi data selesai');

      return MigrationReport(
        currency: currency,
        openingBalances: {
          for (final a in opened.box<Asset>().getAll())
            if (a.deletedAt == null) a.ulid: a.openingBalanceMinor!,
        },
        rounding: check.rounding,
        issues: _remainingIssues(opened, currency),
        copy: copy.file,
      );
    } catch (e) {
      // ! Hanya jenis galat: pesan galat lain bisa memuat isi data
      logWarning(
        'Migrasi data tidak selesai: '
        '${e is MigrationException ? e : e.runtimeType}',
      );
      rethrow;
    } finally {
      store?.close();
      await guard.release();
    }
  }

  void _step(MigrationStep step) => onStep?.call(step);

  bool _hasData(Store store) => [
    store.box<Asset>().count(),
    store.box<Category>().count(),
    store.box<Transaction>().count(),
    store.box<Budget>().count(),
    store.box<AutoTransactionGroup>().count(),
    store.box<AutoTransactionItem>().count(),
    store.box<AutoTransactionLog>().count(),
  ].any((count) => count > 0);

  Future<({File file, bool created})> _copy() async {
    final copy = await copyDatabase(
      database,
      copies,
      onWriting: () => _step(MigrationStep.copying),
    );
    _step(MigrationStep.copied);
    return copy;
  }

  // * Yang tersisa setelah konversi: desimal berlebih sudah dibulatkan, dan
  // * nominal yang menjadi nol baru terlihat sekarang
  List<DataIssue> _remainingIssues(Store store, CurrencyCode currency) {
    DataIssue zero(
      DataEntity entity,
      String ulid,
      String label,
      double value,
      Object source,
    ) => DataIssue(
      kind: DataIssueKind.amountNotPositive,
      entity: entity,
      ulid: ulid,
      label: label,
      value: '$value',
      source: source,
    );

    return [
      for (final issue in inspectData(store, currency).issues)
        if (issue.kind != DataIssueKind.amountExcessDecimals) issue,
      for (final t in store.box<Transaction>().getAll())
        if (t.deletedAt == null && t.amount > 0 && t.amountMinor == 0)
          zero(
            DataEntity.transaction,
            t.ulid,
            t.description ?? '',
            t.amount,
            t,
          ),
      for (final b in store.box<Budget>().getAll())
        if (b.deletedAt == null && b.amountLimit > 0 && b.amountLimitMinor == 0)
          zero(
            DataEntity.budget,
            b.ulid,
            b.category.target?.name ?? '',
            b.amountLimit,
            b,
          ),
    ];
  }
}
