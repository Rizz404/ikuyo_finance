import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

/// Data yang baru dimigrasi, diimpor, atau dipulihkan bisa tertinggal: grup
/// aktif dengan jadwal lebih dari 7 hari yang terlewat, di luar masa jedanya,
/// ditahan sampai pengguna memilih. Panggil di dalam write transaction.
void markMissedSchedules(Store store, DateTime now) {
  final box = store.box<AutoTransactionGroup>();
  final windowStart = now.subtract(const Duration(days: 7));
  final waiting = [
    for (final group in box.getAll())
      if (group.deletedAt == null &&
          group.isActive &&
          recordableTicks(group, now).any((at) => at.isBefore(windowStart)))
        group..missedPending = true,
  ];
  box.putMany(waiting);
}
