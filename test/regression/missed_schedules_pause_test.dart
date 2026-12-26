// Jadwal terlewat di sekitar jeda, dan "Catat" tanpa item yang lengkap.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log_status.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository_impl.dart';
import 'package:ikuyo_finance/features/auto_transaction/screens/auto_transaction_item_list_screen.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/features/data_migration/services/missed_schedules.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/objectbox_test_store.dart';
import '../support/recurring_group.dart';
import '../support/test_app.dart';
import '../support/test_logger.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(bootstrapTestLogger);

  group('scheduler', () {
    late ObjectBoxTestStore db;
    setUp(() async => db = await ObjectBoxTestStore.open());
    tearDown(() => db.close());

    AutoTransactionGroup group() => onlyGroup(db.storage);
    Future<bool> resolve({required bool record}) =>
        schedulerOf(db.storage).resolveMissed(group().ulid, record: record);
    void seed({
      required int next,
      int? pauseStart,
      int? pauseEnd,
      bool complete = true,
    }) {
      seedDaily(
        db.storage.store,
        next: next,
        pauseStart: pauseStart,
        pauseEnd: pauseEnd,
        complete: complete,
      );
      markMissedSchedules(db.storage.store, DateTime.now());
    }

    // * (mulai jeda, akhir jeda); null = sampai dilanjutkan sendiri
    for (final (start, end) in [(-10, 5), (-10, null), (-2, 5), (-3, -1)]) {
      test('terlewat sebelum jeda $start..$end ditanyakan', () async {
        seed(next: -20, pauseStart: start, pauseEnd: end);
        await schedulerOf(db.storage).runPendingExecutions();
        expect(group().missedPending, isTrue);
        expect(db.storage.box<AutoTransactionLog>().count(), 0);
        expect(recordableTicks(group()), days(-20, start - 1));

        expect(await resolve(record: true), isTrue);

        final resumed = end != null && end <= 0;
        expect(bookedDates(db.storage), [
          ...days(-20, start - 1),
          if (resumed) ...days(end, 0),
        ]);
        expect(
          logCount(db.storage, AutoTransactionLogStatus.skipped),
          (resumed ? end : 1) - start,
        );
        expect(group().isPaused, !resumed);
      });
    }

    for (final end in [-3, 5, null]) {
      test('seluruhnya di dalam jeda sampai $end: tidak ditanyakan', () {
        seed(next: -20, pauseStart: -30, pauseEnd: end);
        expect(group().missedPending, isNot(true));
      });
    }

    test('"Catat" tidak membukukan jadwal di dalam jeda', () async {
      seed(next: -30, pauseStart: -25, pauseEnd: -10);
      expect(recordableTicks(group()), [...days(-30, -26), ...days(-10, -7)]);

      expect(await resolve(record: true), isTrue);

      expect(bookedDates(db.storage), [...days(-30, -26), ...days(-10, 0)]);
      expect(logCount(db.storage, AutoTransactionLogStatus.skipped), 15);
    });

    test('jeda tidak bisa diubah sebelum dipilih', () async {
      seed(next: -30, pauseStart: -25, pauseEnd: -10);
      final repo = AutoTransactionRepositoryImpl(db.storage);

      final resumed = await repo.resumeGroup(ulid: group().ulid).run();
      final paused = await repo.pauseGroup(ulid: group().ulid).run();

      expect([resumed.isLeft(), paused.isLeft()], [true, true]);
      expect(group().pauseEndAt, day(-10));
    });

    test('"Catat" ditolak tanpa item yang bisa dibukukan', () async {
      seed(next: -20, complete: false);

      expect(await resolve(record: true), isFalse);
      expect(group().missedPending, isTrue);
      expect(group().nextExecutedAt, day(-20));
      expect(db.storage.box<AutoTransactionLog>().count(), 0);

      completeItem(db.storage.store);
      expect(await resolve(record: true), isTrue);
      expect(bookedDates(db.storage), days(-20, 0));
    });

    test('"Catat" ditolak kalau aset item sudah dihapus', () async {
      seed(next: -20);
      final assets = db.storage.box<Asset>();
      assets.put(assets.getAll().single..deletedAt = DateTime.now());

      expect(await resolve(record: true), isFalse);
      expect(group().nextExecutedAt, day(-20));
    });

    test('"Lewati" tetap bisa tanpa item yang lengkap', () async {
      seed(next: -20, complete: false);

      expect(await resolve(record: false), isTrue);
      expect(group().missedPending, isFalse);
      expect(bookedDates(db.storage), isEmpty);
    });
  });

  group('layar', () {
    late TestApp app;
    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'cached_exchange_rates': '{"usd":1.0,"idr":16800.0}',
        'exchange_rates_timestamp': DateTime.now().millisecondsSinceEpoch,
      });
      rootBundle.clear();
      app = await TestApp.boot();
    });
    tearDown(() => app.close());

    Future<void> open(WidgetTester tester) async {
      markMissedSchedules(app.storage.store, DateTime.now());
      await tester.pumpWidget(app.build());
      await tester.pumpAndSettle();
      app.router.go('/missed-schedules');
      await tester.pumpAndSettle();
    }

    testWidgets('jumlahnya sama dengan yang akan dibukukan', (tester) async {
      seedDaily(app.storage.store, next: -30, pauseStart: -25, pauseEnd: -10);
      await open(tester);

      expect(find.textContaining('9 schedules'), findsOneWidget);
      expect(find.text('Record'), findsOneWidget);
    });

    testWidgets('item belum lengkap: dijelaskan dan bisa dilengkapi', (
      tester,
    ) async {
      seedDaily(app.storage.store, next: -20, complete: false);
      await open(tester);

      expect(find.byKey(const Key('missed_incomplete')), findsOneWidget);
      expect(find.text('Record'), findsNothing);
      expect(find.text('Skip'), findsOneWidget);
      await tester.tap(find.byKey(const Key('missed_open_items')));
      await tester.pumpAndSettle();
      expect(find.byType(AutoTransactionItemListScreen), findsOneWidget);

      completeItem(app.storage.store);
      app.router.pop();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('missed_incomplete')), findsNothing);
      expect(find.text('Record'), findsOneWidget);
    });
  });
}
