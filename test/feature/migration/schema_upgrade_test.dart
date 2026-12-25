// Skema tahap 4 hanya menambah: database v1.0.0 sampai v1.1.1 harus terbuka
// dengan isi yang sama persis. Pembandingnya hasil ekspor versi aslinya.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency_marker.dart';
import 'package:ikuyo_finance/core/storage/data_version.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/backup/models/backup_data.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

import '../../support/migration_fixtures.dart';

Map<String, dynamic> _model(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

Map<String, Map<String, dynamic>> _byName(List<dynamic> list) => {
  for (final e in list.cast<Map<String, dynamic>>()) e['name'] as String: e,
};

// * backup.json menulis waktu tanpa zona, di mesin pembuat data uji (UTC+7)
const _fixtureOffset = '+07:00';

// * Waktu dibandingkan sebagai titik waktu, presisi milidetik (ObjectBox),
// * supaya hasilnya sama di zona waktu mana pun
Map<String, Object?> _normalize(Map<String, dynamic> row, String offset) => {
  for (final MapEntry(:key, :value) in row.entries)
    key: value is String && RegExp(r'^\d{4}-\d\d-\d\dT').hasMatch(value)
        ? DateTime.parse('$value$offset').millisecondsSinceEpoch
        : value,
};

Map<String, Map<String, Object?>> _rows(
  Iterable<Map<String, dynamic>> rows, [
  String offset = '',
]) => {for (final row in rows) row['ulid'] as String: _normalize(row, offset)};

void main() {
  test('objectbox-model.json hanya bertambah dibanding v1.1.1', () {
    final old = _model('test/fixtures/migration/objectbox-model-v1.1.1.json');
    final current = _model('lib/objectbox-model.json');
    final entities = _byName(current['entities'] as List);

    for (final MapEntry(key: name, value: before) in _byName(
      old['entities'] as List,
    ).entries) {
      final after = entities[name];
      expect(after, isNotNull, reason: 'entitas $name hilang');
      expect(after!['id'], before['id'], reason: name);
      final properties = _byName(after['properties'] as List);
      for (final MapEntry(key: column, value: was) in _byName(
        before['properties'] as List,
      ).entries) {
        final now = properties[column];
        expect(now, isNotNull, reason: '$name.$column hilang');
        for (final key in [
          'id',
          'type',
          'flags',
          'indexId',
          'relationTarget',
        ]) {
          expect(now![key], was[key], reason: '$name.$column $key');
        }
      }
    }
    for (final retired in [
      'retiredEntityUids',
      'retiredPropertyUids',
      'retiredIndexUids',
      'retiredRelationUids',
    ]) {
      expect(current[retired], old[retired], reason: retired);
    }
  });

  for (final fixture in migrationFixtures()) {
    test('${fixture.name}: terbuka dan isinya utuh', () async {
      final dir = fixture.copyDatabase();
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = await openStore(directory: dir.path);
      addTearDown(store.close);

      final categories = store.box<Category>().getAll();
      final assets = store.box<Asset>().getAll();
      final transactions = store.box<Transaction>().getAll();
      final budgets = store.box<Budget>().getAll();
      final groups = store.box<AutoTransactionGroup>().getAll();
      final items = store.box<AutoTransactionItem>().getAll();
      final logs = store.box<AutoTransactionLog>().getAll();

      final expected = fixture.expected;
      expect({
        'assets': assets.length,
        'categories': categories.length,
        'transactions': transactions.length,
        'budgets': budgets.length,
        'autoGroups': groups.length,
        'autoItems': items.length,
        'autoLogs': logs.length,
      }, expected['counts']);
      expect(
        {for (final a in assets) a.ulid: a.balance},
        {
          for (final a in expected['assets'] as List)
            a['ulid']: (a['balance'] as num).toDouble(),
        },
      );

      // * Data tanpa relasi tidak diekspor versi lama, jadi hanya baris yang
      // * ada di backup.json yang dibandingkan kolom demi kolom
      final backup = fixture.backup;
      void compare(String key, Iterable<Map<String, dynamic>> actual) {
        final rows = _rows(actual);
        final saved = _rows(
          (backup[key] as List).cast<Map<String, dynamic>>(),
          _fixtureOffset,
        );
        for (final MapEntry(key: ulid, value: row) in saved.entries) {
          final now = rows[ulid];
          expect(now, isNotNull, reason: '$key $ulid hilang');
          for (final column in row.keys) {
            expect(now![column], row[column], reason: '$key $ulid.$column');
          }
        }
      }

      compare(
        'categories',
        categories.map((c) => CategoryBackup.fromEntity(c).toJson()),
      );
      compare('assets', assets.map((a) => AssetBackup.fromEntity(a).toJson()));
      compare('transactions', [
        for (final t in transactions)
          if (t.asset.target != null) TransactionBackup.fromEntity(t).toJson(),
      ]);
      compare('budgets', [
        for (final b in budgets)
          if (b.category.target != null) BudgetBackup.fromEntity(b).toJson(),
      ]);
      compare(
        'autoGroups',
        groups.map((g) => AutoGroupBackup.fromEntity(g).toJson()),
      );
      compare('autoItems', [
        for (final i in items)
          if (i.transaction.target != null)
            AutoItemBackup.fromEntity(i).toJson(),
      ]);
      compare(
        'autoLogs',
        logs.map((l) => AutoLogBackup.fromEntity(l).toJson()),
      );

      // * Kolom baru belum berisi apa pun sebelum migrasi data. Diperiksa per
      // * baris, karena sebagian set tidak punya anggaran atau grup sama sekali
      for (final a in assets) {
        expect(
          (a.openingBalanceMinor, a.currency, a.deletedAt),
          (null, null, null),
        );
      }
      for (final t in transactions) {
        expect(
          (
            t.amountMinor,
            t.occurredOn,
            t.isAdjustment,
            t.recurringItemUlid,
            t.scheduledFor,
            t.deletedAt,
          ),
          (null, null, null, null, null, null),
        );
      }
      for (final b in budgets) {
        expect((b.amountLimitMinor, b.currency), (null, null));
      }
      for (final g in groups) {
        expect(g.effectiveFrom, isNull);
      }
      for (final i in items) {
        expect(
          (
            i.asset.targetId,
            i.category.targetId,
            i.type,
            i.amountMinor,
            i.description,
          ),
          (0, 0, null, null, null),
        );
      }
      expect(store.box<DataVersion>().count(), 0);
      final marker = store.box<CurrencyMarker>().getAll().map(
        (m) => m.currency,
      );
      expect(
        marker,
        expected['appVersion'] == 'v1.1.1' ? [expected['currency']] : isEmpty,
      );
    });
  }
}
