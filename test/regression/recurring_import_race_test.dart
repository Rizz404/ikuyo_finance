// Impor backup yang bersamaan dengan scheduler mengganti semua id internal.
// Item yang dibaca sebelum impor tidak boleh dipakai untuk membukukan.
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log_status.dart';
import 'package:ikuyo_finance/features/backup/services/backup_v3_store.dart';

import '../support/objectbox_test_store.dart';
import '../support/recurring_group.dart';
import '../support/test_logger.dart';

void main() {
  setUpAll(bootstrapTestLogger);

  late ObjectBoxTestStore db;
  setUp(() async => db = await ObjectBoxTestStore.open());
  tearDown(() => db.close());

  test('impor tepat sebelum jadwal ditulis tidak menghilangkannya', () async {
    seedDaily(db.storage.store, next: -2);
    final backup = exportBackupV3(db.storage.store);
    final repo = BeforeCommit(
      db.storage,
      () => importBackupV3(db.storage.store, backup),
    );

    await schedulerOf(db.storage, repo).runPendingExecutions();
    await schedulerOf(db.storage).runPendingExecutions();

    expect(repo.onCommit, isNull);
    expect(logCount(db.storage, AutoTransactionLogStatus.failed), 0);
    expect(bookedDates(db.storage), days(-2, 0));
  });

  test('juga saat jadwal terlewat dicatat', () async {
    seedDaily(db.storage.store, next: -10);
    db.storage.box<AutoTransactionGroup>().put(
      onlyGroup(db.storage)..missedPending = true,
    );
    final backup = exportBackupV3(db.storage.store);

    final saved = await schedulerOf(
      db.storage,
      BeforeCommit(db.storage, () => importBackupV3(db.storage.store, backup)),
    ).resolveMissed(onlyGroup(db.storage).ulid, record: true);

    expect(saved, isTrue);
    expect(logCount(db.storage, AutoTransactionLogStatus.failed), 0);
    expect(bookedDates(db.storage), days(-10, 0));
  });
}
