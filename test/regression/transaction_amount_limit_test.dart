// Batas nominal di repository: masukan pengguna harus 1 sampai 10^15 satuan
// terkecil, tetapi data lama dan jalur internal tidak ikut ditolak.
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/currency.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/transaction/models/create_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/models/transaction.dart';
import 'package:ikuyo_finance/features/transaction/models/update_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository_impl.dart';

import '../support/mixed_currencies.dart';
import '../support/objectbox_test_store.dart';
import '../support/test_logger.dart';

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore store;
  late MixedData data;
  late TransactionRepositoryImpl repository;

  setUp(() async {
    store = await ObjectBoxTestStore.open();
    data = MixedData(store.storage);
    repository = TransactionRepositoryImpl(store.storage);
  });
  tearDown(() => store.close());

  int count() => store.storage.box<Transaction>().count();
  Transaction row(Transaction t) => store.storage.box<Transaction>().get(t.id)!;

  Transaction legacy(int minor) {
    final t = Transaction(amountMinor: minor, type: 1, description: 'Lama')
      ..asset.target = data.usd;
    store.storage.box<Transaction>().put(t);
    return t;
  }

  // * Dalam dolar; 0,001 menjadi 0 dalam satuan terkecil
  for (final amount in [0.0, 0.001, -5.0, 10000000000000.01, 1e17, 1e300]) {
    test('$amount ditolak saat membuat, menyalin, dan mengubah', () async {
      final before = count();
      final params = CreateTransactionParams(
        assetUlid: data.usd.ulid,
        amount: amount,
      );
      expect((await repository.createTransaction(params).run()).isLeft(), true);

      final bulk = (await repository.createManyTransactions([
        params,
        CreateTransactionParams(assetUlid: data.usd.ulid, amount: 1.5),
      ]).run()).getOrElse((f) => throw Exception(f.message)).data!;
      expect(bulk.failedTransactions.single.index, 0);
      expect(bulk.successfulTransactions.single.amountMinor, 150);
      expect(count(), before + 1);

      final update = await repository
          .updateTransaction(
            UpdateTransactionParams(ulid: data.coffee.ulid, amount: amount),
          )
          .run();
      expect(update.isLeft(), true);
      expect(row(data.coffee).amountMinor, 150);
    });
  }

  test('tepat di batas masih diterima', () async {
    for (final (asset, amount, minor) in [
      (data.usd, 10000000000000.0, 1000000000000000),
      (data.idr, 1000000000000000.0, 1000000000000000),
      (data.usd, 0.01, 1),
    ]) {
      final made =
          (await repository
                  .createTransaction(
                    CreateTransactionParams(
                      assetUlid: asset.ulid,
                      amount: amount,
                    ),
                  )
                  .run())
              .getOrElse((f) => throw Exception(f.message))
              .data!;
      expect(made.amountMinor, minor);
    }
  });

  test('nominal persis dari params juga dibatasi', () async {
    for (final minor in [0, -1, 1000000000000001]) {
      final params = CreateTransactionParams(
        assetUlid: data.usd.ulid,
        amountMinor: minor,
      );
      expect((await repository.createTransaction(params).run()).isLeft(), true);
    }
  });

  for (final (minor, amount) in [(0, 0.0), (-5000, -50.0)]) {
    test('nominal lama $minor boleh tetap, tidak boleh pindah arti', () async {
      final old = legacy(minor);
      Future<bool> update(UpdateTransactionParams params) async =>
          (await repository.updateTransaction(params).run()).isRight();

      expect(
        await update(
          UpdateTransactionParams(ulid: old.ulid, description: 'Tanpa nominal'),
        ),
        true,
      );
      expect(
        await update(
          UpdateTransactionParams(
            ulid: old.ulid,
            amount: amount,
            description: 'Nominal sama',
          ),
        ),
        true,
      );
      expect(
        (row(old).description, row(old).amountMinor),
        ('Nominal sama', minor),
      );

      // * Mata uang lain berarti nominal baru, jadi batasnya berlaku
      expect(
        await update(
          UpdateTransactionParams(
            ulid: old.ulid,
            assetUlid: data.jpy.ulid,
            amount: minor.toDouble(),
            amountCurrency: CurrencyCode.jpy,
          ),
        ),
        false,
      );
      expect(row(old).asset.targetId, data.usd.id);
      expect(
        await update(UpdateTransactionParams(ulid: old.ulid, amount: 2)),
        true,
      );
      expect(row(old).amountMinor, 200);
    });
  }

  test('jadwal dengan item lama di luar batas tetap dibukukan', () {
    final result = repository.createManyTransactionsSync([
      CreateTransactionParams(assetUlid: data.usd.ulid, amountMinor: 0),
    ]);
    expect(result.successfulTransactions.single.amountMinor, 0);
    expect(store.storage.box<Asset>().get(data.usd.id)!.currency, 'usd');
  });
}
