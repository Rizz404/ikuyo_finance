// Impor 3.0.0 menolak file rusak tanpa mengubah apa pun, tetapi tetap menerima
// data bermasalah yang memang dibiarkan migrasi.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_frequency.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/backup/models/backup_v3.dart';
import 'package:ikuyo_finance/features/backup/services/backup_v3_store.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

import '../../support/migration_harness.dart';
import '../../support/test_logger.dart';

typedef _Data = Map<String, dynamic>;

void _seed(Store store) {
  final asset = Asset(name: 'Dompet', type: 0, balance: 1000);
  final food = Category(name: 'Makan', type: 1);
  store.box<Asset>().put(asset);
  store.box<Category>().put(food);
  final tx = Transaction(amount: 100)
    ..asset.target = asset
    ..category.target = food;
  store.box<Transaction>().put(tx);
  store.box<Budget>().put(Budget(amountLimit: 500)..category.target = food);
  final group = AutoTransactionGroup(name: 'G', startDate: DateTime(2026));
  store.box<AutoTransactionGroup>().put(group);
  store.box<AutoTransactionItem>().put(
    AutoTransactionItem()
      ..group.target = group
      ..transaction.target = tx,
  );
  store.box<AutoTransactionLog>().put(
    AutoTransactionLog(scheduledAt: DateTime(2026), executedAt: DateTime(2026))
      ..group.target = group,
  );
}

void main() {
  setUpAll(bootstrapTestLogger);

  late Install install;
  setUp(() async {
    install = await Install.seeded(_seed);
    await install.migrate();
  });
  tearDown(() => install.delete());

  Future<_Data> backupJson() async =>
      jsonDecode(await install.open((s) => exportBackupV3(s).toJsonString()))
          as _Data;

  _Data row(_Data json, String table) =>
      ((json['data'] as _Data)[table] as List).first as _Data;

  Future<void> expectRejected(void Function(_Data json) damage) async {
    final before = await install.dump();
    final json = await backupJson();
    damage(json);
    // * JSON tidak punya tak hingga, tetapi 1e999 terbaca sebagai itu
    final text = jsonEncode(
      json,
      toEncodable: (value) => '@tak hingga',
    ).replaceAll('"@tak hingga"', '1e999');
    final backup = BackupV3.fromJsonString(text);
    await install.open((store) {
      expect(() => importBackupV3(store, backup), throwsFormatException);
    });
    expect(await install.dump(), before);
  }

  final damages = <String, (String, _Data)>{
    'amountMinor null': ('transactions', {'amountMinor': null}),
    'amountMinor pecahan': ('transactions', {'amountMinor': 1.5}),
    'amountMinor di atas 2^53': (
      'transactions',
      {'amountMinor': 9007199254740994},
    ),
    'openingBalanceMinor null': ('assets', {'openingBalanceMinor': null}),
    'amountLimitMinor null': ('budgets', {'amountLimitMinor': null}),
    'mata uang aset asing': ('assets', {'currency': 'xyz'}),
    'mata uang aset kosong': ('assets', {'currency': null}),
    'mata uang anggaran asing': ('budgets', {'currency': 'xyz'}),
    'nominal cadangan kosong di baris hidup': (
      'transactions',
      {'legacyAmount': null},
    ),
    'nominal cadangan tak hingga': (
      'transactions',
      {'legacyAmount': double.infinity},
    ),
    'saldo cadangan tak hingga': ('assets', {'legacyBalance': double.infinity}),
    'ID aset huruf kecil': ('assets', {'ulid': '01arz3ndektsv4rrffq69g5fav'}),
    'ID log huruf kecil': ('autoLogs', {'ulid': 'abc'}),
    'ID kosong': ('categories', {'ulid': ''}),
    'occurredOn bukan tanggal': (
      'transactions',
      {'occurredOn': 'bukan tanggal'},
    ),
    'occurredOn tanggal tidak nyata': (
      'transactions',
      {'occurredOn': '2026-02-30'},
    ),
    'transactionDate kosong': ('transactions', {'transactionDate': null}),
    'createdAt kosong': ('transactions', {'createdAt': null}),
    'createdAt tidak nyata': (
      'categories',
      {'createdAt': '2026-13-01T00:00:00.000'},
    ),
    'deletedAt bukan tanggal': ('assets', {'deletedAt': 'kemarin'}),
    'isAdjustment kosong': ('transactions', {'isAdjustment': null}),
    'jadwal tanpa item asal': (
      'transactions',
      {'scheduledFor': '2026-01-01T08:00'},
    ),
    'scheduledFor tidak nyata': (
      'transactions',
      {
        'recurringItemUlid': '01ARZ3NDEKTSV4RRFFQ69G5FAV',
        'scheduledFor': '2026-01-01T25:00',
      },
    ),
    'tanggal mulai anggaran tidak nyata': (
      'budgets',
      {'startDate': '2026-02-30T00:00:00.000'},
    ),
    'effectiveFrom kosong': ('autoGroups', {'effectiveFrom': null}),
    'jam 24 pada grup aktif': ('autoGroups', {'scheduleHour': 24}),
    'menit 60 pada grup aktif': ('autoGroups', {'scheduleMinute': 60}),
    'mask hari 200 pada grup aktif': ('autoGroups', {'activeDaysMask': 200}),
    'hari 8 pada grup aktif mingguan': (
      'autoGroups',
      {'frequency': AutoScheduleFrequency.weekly.index, 'dayOfWeek': 8},
    ),
    'interval 0 pada grup aktif setiap N hari': (
      'autoGroups',
      {'frequency': AutoScheduleFrequency.everyNDays.index, 'intervalDays': 0},
    ),
    'tanggal 32 pada grup aktif bulanan': (
      'autoGroups',
      {'frequency': AutoScheduleFrequency.monthly.index, 'dayOfMonth': 32},
    ),
    'jam kosong': ('autoGroups', {'scheduleHour': null}),
    'nominal item tanpa jenis': ('autoItems', {'type': null}),
    'jenis item tidak dikenal': ('autoItems', {'type': 5}),
    'item aktif tanpa template': (
      'autoItems',
      {'type': null, 'amountMinor': null},
    ),
    'jadwal log kosong': ('autoLogs', {'scheduledAt': null}),
  };

  for (final MapEntry(key: name, value: (table, change)) in damages.entries) {
    test('ditolak: $name', () async {
      await expectRejected((json) => row(json, table).addAll(change));
    });
  }

  test('file tanpa kunci legacyCurrency ditolak', () async {
    final json = await backupJson();
    expect(BackupV3.fromJson(json).data, isNotEmpty);
    json['legacyCurrency'] = null;
    expect(BackupV3.fromJson(json).legacyCurrency, isNull);
    json.remove('legacyCurrency');
    expect(() => BackupV3.fromJson(json), throwsFormatException);
  });

  test('teks backup tanpa indentasi', () async {
    final text = await install.open((s) => exportBackupV3(s).toJsonString());
    expect(text, isNot(contains('\n')));
    expect(text, jsonEncode(jsonDecode(text)));
  });

  test(
    'data bermasalah yang dibiarkan migrasi tetap bisa bolak-balik',
    () async {
      final source = await Install.seeded((store) {
        _seed(store);
        final asset = store.box<Asset>().getAll().single;
        store.box<Asset>().put(Asset(name: '', type: 0));
        store.box<Category>().put(
          Category(name: 'x' * 120, type: 0, color: 'merah'),
        );
        store.box<Transaction>().putMany([
          Transaction(amount: 0)..asset.target = asset,
          Transaction(amount: -5)..asset.target = asset,
          Transaction(amount: 7, description: 'tanpa aset'),
          Transaction(amount: 2e15, ulid: 'bukan-ulid')..asset.target = asset,
          Transaction(amount: double.nan, type: 1, deletedAt: DateTime.now())
            ..asset.target = asset,
        ]);
        store.box<Budget>().put(Budget(amountLimit: 0, period: 3));
        final groups = [
          AutoTransactionGroup(
            name: 'jam rusak',
            scheduleHour: 99,
            startDate: DateTime(2026),
          ),
          AutoTransactionGroup(
            name: 'interval panjang',
            frequency: AutoScheduleFrequency.everyNDays.index,
            intervalDays: 400,
            startDate: DateTime(2026, 5),
            endDate: DateTime(2026, 4),
          ),
          // * Sisa ketikan di field yang tidak dipakai frekuensi harian
          AutoTransactionGroup(
            name: 'sisa formulir',
            dayOfMonth: 99,
            intervalDays: 0,
            startDate: DateTime(2026),
          ),
        ];
        store.box<AutoTransactionGroup>().putMany(groups);
        store.box<AutoTransactionItem>().put(
          AutoTransactionItem()..group.target = groups.first,
        );
      });
      addTearDown(source.delete);
      final target = Install.empty();
      addTearDown(target.delete);

      await source.migrate();
      final groups = (await source.dump())['autoGroups']!.values;
      final text = await source.open((s) => exportBackupV3(s).toJsonString());
      await target.open(
        (s) => importBackupV3(s, BackupV3.fromJsonString(text)),
      );

      expect(
        {for (final g in groups) g['name']: g['isActive']},
        {
          'G': true,
          'jam rusak': false,
          'interval panjang': true,
          'sisa formulir': true,
        },
      );
      final again = await target.open(exportBackupV3);
      expect(again.data, BackupV3.fromJsonString(text).data);
    },
  );
}
