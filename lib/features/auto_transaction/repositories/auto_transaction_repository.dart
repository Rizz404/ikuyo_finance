import 'package:fpdart/fpdart.dart';
import 'package:ikuyo_finance/core/wrapper/failure.dart';
import 'package:ikuyo_finance/core/wrapper/success.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_group_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_group_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_item_params.dart';

abstract class AutoTransactionRepository {
  // * Group CRUD
  TaskEither<Failure, Success<AutoTransactionGroup>> createGroup(
    CreateAutoGroupParams params,
  );
  TaskEither<Failure, Success<AutoTransactionGroup>> updateGroup(
    UpdateAutoGroupParams params,
  );
  TaskEither<Failure, ActionSuccess> deleteGroup({required String ulid});
  TaskEither<Failure, Success<List<AutoTransactionGroup>>> getGroups();
  TaskEither<Failure, Success<AutoTransactionGroup>> getGroupByUlid({
    required String ulid,
  });

  // * Item CRUD
  TaskEither<Failure, Success<AutoTransactionItem>> createItem(
    CreateAutoItemParams params,
  );
  TaskEither<Failure, Success<AutoTransactionItem>> updateItem(
    UpdateAutoItemParams params,
  );
  TaskEither<Failure, ActionSuccess> deleteItem({required String ulid});
  TaskEither<Failure, Success<List<AutoTransactionItem>>> getItemsByGroup({
    required String groupUlid,
  });

  // * Reorder items dalam sebuah grup
  TaskEither<Failure, ActionSuccess> reorderItems({
    required String groupUlid,
    required List<String> orderedUlids,
  });

  // * Pause management
  TaskEither<Failure, ActionSuccess> pauseGroup({
    required String ulid,
    DateTime? pauseStartAt,
    DateTime? resumeAt,
  });
  TaskEither<Failure, ActionSuccess> resumeGroup({required String ulid});

  /// Jadwal terlewat grup ini sudah dipilih
  TaskEither<Failure, ActionSuccess> clearMissed({required String ulid});

  // * Toggle aktif/nonaktif grup
  TaskEither<Failure, ActionSuccess> toggleGroup({
    required String ulid,
    required bool isActive,
  });

  // * Scheduler operations
  /// * Query semua grup yang aktif dan nextExecutedAt ≤ now
  TaskEither<Failure, Success<List<AutoTransactionGroup>>> getPendingGroups();

  /// * Update grup setelah eksekusi (nextExecutedAt, lastExecutedAt, isActive).
  /// * Bila [expectedNext] diisi, update bersifat compare-and-set: diabaikan
  /// * jika nextExecutedAt tersimpan sudah berubah. isActive hanya bisa
  /// * diturunkan (tidak mengaktifkan ulang grup yang dinonaktifkan pengguna)
  /// * dan status pause tidak pernah disentuh.
  TaskEither<Failure, ActionSuccess> updateGroupAfterExecution({
    required String ulid,
    DateTime? expectedNext,
    required DateTime nextExecutedAt,
    required DateTime lastExecutedAt,
    required bool isActive,
  });

  /// * Klaim satu tick secara atomik: majukan nextExecutedAt hanya jika nilai
  /// * tersimpan masih [expected]. Return false bila runner lain sudah klaim.
  TaskEither<Failure, bool> claimTick({
    required String ulid,
    required DateTime? expected,
    required DateTime next,
  });

  /// * Klaim tick + pembukuan + log dalam SATU write transaction ObjectBox.
  /// * [book] dijalankan sinkron di dalam transaksi; exception apa pun
  /// * me-rollback klaim, transaksi, saldo, dan log sehingga retry aman.
  /// * Return null bila klaim kalah (runner lain/pengguna sudah mengubah
  /// * jadwal, grup nonaktif, atau di-pause saat [allowPaused] false), atau
  /// * status menunggu pilihannya bukan [missed] (mis. baru ditahan impor).
  TaskEither<Failure, List<AutoTransactionLog>?> commitTick({
    required String ulid,
    required DateTime? expected,
    required DateTime next,
    bool allowPaused = false,
    bool missed = false,
    required List<AutoTransactionLog> Function(AutoTransactionGroup group) book,
  });

  /// Sebelum menjalankan jadwal: item lama dilepas dari transaksi asalnya, dan
  /// setelah zona waktu berubah saat absolut jadwal berikutnya digeser supaya
  /// tanggal dan jam lokalnya tetap. Mengembalikan grup yang digeser
  TaskEither<Failure, Success<List<AutoTransactionGroup>>> prepareRun();

  /// Apakah jadwal ini sudah dibukukan menurut log. Untuk transaksi lama tanpa
  /// ID tetap: versi sebelum v1.1.1 bisa mati di antara membukukan dan memajukan
  /// jadwal. Aman di dalam [commitTick]
  bool wasBookedSync(AutoTransactionGroup group, DateTime scheduledAt);

  TaskEither<Failure, ActionSuccess> saveExecutionLog(AutoTransactionLog log);
  TaskEither<Failure, Success<List<AutoTransactionLog>>> getLogsByGroup({
    required String groupUlid,
  });
  TaskEither<Failure, ActionSuccess> deleteLog({required String ulid});
}
