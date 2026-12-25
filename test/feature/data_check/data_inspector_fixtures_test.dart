import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_check/services/data_inspector.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

import '../../support/migration_fixtures.dart';

Map<String, int> _anomalies(InspectionReport r) {
  int count(DataIssueKind kind, DataEntity entity) => r.count(kind, entity);
  const tx = DataEntity.transaction;
  const budget = DataEntity.budget;
  const category = DataEntity.category;
  return {
    'lowercaseIds': r.lowercaseTransactionIds,
    'transactionAmountNotPositive': count(DataIssueKind.amountNotPositive, tx),
    'transactionAmountFractional': r.fractionalTransactionAmounts,
    'transactionWithoutCategory': r.transactionsWithoutCategory,
    'transactionWithoutDate': r.transactionsWithoutDate,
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
        // * Pembukaan pertama boleh memperbarui skema; setelah itu file harus
        // * persis sama sebelum dan sesudah diperiksa
        (await openStore(directory: dir.path)).close();
        final before = _hash(dir);

        final store = await openStore(directory: dir.path);
        final report = inspectData(
          store,
          CurrencyCode.values.byName(fixture.expected['currency'] as String),
        );
        store.close();

        expect(
          _anomalies(report),
          jsonDecode(jsonEncode(fixture.expected['anomalies'])),
        );
        expect(_hash(dir), before);
      },
    );
  }
}
