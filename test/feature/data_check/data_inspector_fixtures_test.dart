import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_check/services/data_inspector.dart';
import 'package:ikuyo_finance/features/data_migration/services/legacy_converter.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

import '../../support/migration_fixtures.dart';

/// [legacy] menghitung yang hanya ada di data lama (ID huruf kecil, tanggal
/// kosong); sisanya diperiksa setelah konversi
Map<String, int> _anomalies(
  InspectionReport r, {
  required InspectionReport legacy,
  required int fractional,
}) {
  int count(DataIssueKind kind, DataEntity entity) => r.count(kind, entity);
  const tx = DataEntity.transaction;
  const budget = DataEntity.budget;
  const category = DataEntity.category;
  return {
    'lowercaseIds': legacy.lowercaseTransactionIds,
    'transactionAmountNotPositive': count(DataIssueKind.amountNotPositive, tx),
    'transactionAmountFractional': fractional,
    'transactionWithoutCategory': r.transactionsWithoutCategory,
    'transactionWithoutDate': legacy.transactionsWithoutDate,
    'transactionAssetMissing': count(DataIssueKind.missingAsset, tx),
    'transactionCategoryMissing': count(DataIssueKind.missingCategory, tx),
    'transactionKindMismatch': count(DataIssueKind.kindMismatch, tx),
    'transactionDescriptionOver500': count(
      DataIssueKind.descriptionTooLong,
      tx,
    ),
    'budgetCategoryMissing': count(DataIssueKind.missingCategory, budget),
    'budgetOnIncomeCategory': count(
      DataIssueKind.budgetOnIncomeCategory,
      budget,
    ),
    'budgetAmountNotPositive': count(DataIssueKind.amountNotPositive, budget),
    'budgetCustomWithoutDates': count(DataIssueKind.customWithoutDates, budget),
    'categoryTooDeep': count(DataIssueKind.categoryTooDeep, category),
    'categoryKindDiffersFromParent': count(
      DataIssueKind.kindDiffersFromParent,
      category,
    ),
    'categoryNameOver100': count(DataIssueKind.nameTooLong, category),
    'categoryColorInvalid': count(DataIssueKind.colorInvalid, category),
    'assetIconIsLocalFile': r.localFileIcons,
    'autoItemTemplateMissing': count(
      DataIssueKind.templateMissing,
      DataEntity.autoItem,
    ),
  };
}

String _hash(Directory dir) =>
    sha256.convert(File('${dir.path}/data.mdb').readAsBytesSync()).toString();

void main() {
  for (final fixture in migrationFixtures()) {
    test(
      '${fixture.name}: sama dengan expected.json dan tidak mengubah data',
      () async {
        final dir = fixture.copyDatabase();
        addTearDown(() => dir.deleteSync(recursive: true));
        final currency = CurrencyCode.values.byName(
          fixture.expected['currency'] as String,
        );
        final scale = currency == CurrencyCode.usd ? 100 : 1;
        var store = await openStore(directory: dir.path);
        final legacy = inspectData(store);
        final fractional = store
            .box<Transaction>()
            .getAll()
            .where((t) => t.amount != t.amount.roundToDouble())
            .length;
        // * Nominal yang dibulatkan menjadi nol baru terlihat setelah konversi
        final roundedToZero = store
            .box<Transaction>()
            .getAll()
            .where((t) => t.amount > 0 && (t.amount * scale).round() == 0)
            .length;
        store.runInTransaction(
          TxMode.write,
          () => convertLegacyData(store, currency),
        );
        store.close();
        final before = _hash(dir);

        store = await openStore(directory: dir.path);
        final report = inspectData(store);
        store.close();

        final expected =
            jsonDecode(jsonEncode(fixture.expected['anomalies']))
                as Map<String, dynamic>;
        expected['transactionAmountNotPositive'] =
            (expected['transactionAmountNotPositive'] as int) + roundedToZero;
        expect(
          _anomalies(report, legacy: legacy, fractional: fractional),
          expected,
        );
        expect(_hash(dir), before);
      },
    );
  }
}
