import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Selama menunggu migrasi tidak ada yang berjalan: grup aktif dengan jadwal
/// lebih dari 7 hari yang terlewat ditahan sampai pengguna memilih. Panggil di
/// dalam write transaction, setelah konversi.
void markMissedSchedules(Store store, DateTime now) {
  final box = store.box<AutoTransactionGroup>();
  final waiting = [
    for (final group in box.getAll())
      if (group.deletedAt == null &&
          group.isActive &&
          !group.isCurrentlyPaused() &&
          missedTicks(group, now).isNotEmpty)
        group..missedPending = true,
  ];
  box.putMany(waiting);
}
