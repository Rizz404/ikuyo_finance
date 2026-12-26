import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/core/utils/local_time.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_calculator.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log_status.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_alarm_service.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_notification_service.dart';
import 'package:ikuyo_finance/features/transaction/models/create_transaction_params.dart';
import 'package:ikuyo_finance/features/transaction/repositories/transaction_repository.dart';

// * Batas eksklusif endDate: seluruh hari endDate masih dieksekusi
DateTime? _endExclusive(AutoTransactionGroup group) {
  final end = group.endDate;
  if (end == null) return null;
  return DateTime(end.year, end.month, end.day + 1);
}

bool _isPastEnd(DateTime scheduled, DateTime? endExclusive) =>
    endExclusive != null && !scheduled.isBefore(endExclusive);

bool _beforeEffective(AutoTransactionGroup group, String scheduledFor) =>
    scheduledFor.compareTo(group.effectiveFrom ?? '') < 0;

// * Akhir jeda dibandingkan per menit, sama dengan effectiveFrom sesudah jeda
bool _inPause(AutoTransactionGroup group, DateTime at) {
  if (!group.isPaused) return false;
  final start = group.pauseStartAt;
  if (start != null && at.isBefore(start)) return false;
  final end = group.pauseEndAt;
  return end == null ||
      AutoScheduleCalculator.scheduledFor(
            group,
            at,
          ).compareTo(localMinute(end)) <
          0;
}

/// Jadwal yang belum dijalankan dan lebih tua dari 7 hari. Pada grup yang
/// dijeda, juga yang lebih baru tetapi sebelum jedanya: setelah pilihan dibuat,
/// jadwal itu akan ikut dilewati bersama jedanya
List<DateTime> missedTicks(AutoTransactionGroup group, [DateTime? now]) {
  final today = now ?? DateTime.now();
  var windowStart = today.subtract(const Duration(days: 7));
  final pause = group.isPaused ? group.pauseStartAt : null;
  if (pause != null && pause.isAfter(windowStart)) {
    windowStart = pause.isAfter(today) ? today : pause;
  }
  final end = _endExclusive(group);
  final ticks = <DateTime>[];
  var at = AutoScheduleCalculator.pointer(group);
  while (at != null && at.isBefore(windowStart) && !_isPastEnd(at, end)) {
    ticks.add(at);
    at = AutoScheduleCalculator.calculateNext(group, at);
  }
  return ticks;
}

/// Bagian dari [missedTicks] yang dibukukan kalau pengguna memilih mencatat
List<DateTime> recordableTicks(AutoTransactionGroup group, [DateTime? now]) {
  final booked = {
    for (final log in group.logs)
      if (log.logStatus == AutoTransactionLogStatus.success ||
          log.logStatus == AutoTransactionLogStatus.partial)
        log.scheduledAt.millisecondsSinceEpoch,
  };
  return [
    for (final at in missedTicks(group, now))
      if (!_inPause(group, at) &&
          !_beforeEffective(
            group,
            AutoScheduleCalculator.scheduledFor(group, at),
          ) &&
          !booked.contains(at.millisecondsSinceEpoch))
        at,
  ];
}

class AutoTransactionScheduler {
  final AutoTransactionRepository _repo;
  final TransactionRepository _transactionRepo;
  final AutoTransactionNotificationService _notifService;
  final AutoTransactionAlarmService? _alarmService;

  AutoTransactionScheduler({
    required AutoTransactionRepository repo,
    required TransactionRepository transactionRepo,
    required AutoTransactionNotificationService notifService,
    AutoTransactionAlarmService? alarmService,
  }) : _repo = repo,
       _transactionRepo = transactionRepo,
       _notifService = notifService,
       _alarmService = alarmService;

  // * Single-flight: pemanggilan yang tumpang tindih memakai Future yang sama
  Future<void>? _inFlight;

  /// Selesai begitu tidak ada run yang sedang berjalan
  Future<void> get idle => _inFlight ?? Future.value();

  // * Entry point utama — dipanggil dari Workmanager & foreground trigger
  Future<void> runPendingExecutions() {
    return _inFlight ??= _runPendingExecutions().whenComplete(
      () => _inFlight = null,
    );
  }

  Future<void> _runPendingExecutions() async {
    logService('AutoTransactionScheduler: mulai scan pending groups');
    final moved = (await _repo.prepareRun().run()).match(
      (_) => <AutoTransactionGroup>[],
      (success) => success.data ?? <AutoTransactionGroup>[],
    );
    for (final group in moved) {
      if (group.isActive) await _alarmService?.scheduleForGroup(group);
    }

    final result = await _repo.getPendingGroups().run();
    final groups = result.match((failure) {
      logError(
        'Gagal mengambil pending groups: ${failure.message}',
        null,
        null,
      );
      return <AutoTransactionGroup>[];
    }, (success) => success.data ?? <AutoTransactionGroup>[]);
    logData('Pending groups ditemukan: ${groups.length}');

    for (final group in groups) {
      try {
        await _processGroup(group);
      } catch (e, st) {
        logError('Gagal memproses group ${group.ulid}', e, st);
      }
    }

    logService('AutoTransactionScheduler: selesai');
  }

  // * Ekspos untuk testing
  DateTime calculateNext(AutoTransactionGroup group, DateTime from) =>
      AutoScheduleCalculator.calculateNext(group, from);

  /// Pilihan pengguna untuk jadwal terlewat: [record] membukukannya, kalau
  /// tidak hanya dicatat sebagai dilewati. Jadwal yang lebih baru berjalan
  /// sesudahnya. False kalau ada yang gagal atau tidak ada item yang bisa
  /// dibukukan; grupnya tetap menunggu.
  Future<bool> resolveMissed(String ulid, {required bool record}) async {
    final group = (await _repo.getGroupByUlid(ulid: ulid).run()).match(
      (_) => null,
      (success) => success.data,
    );
    if (group == null || group.missedPending != true) return false;

    final now = DateTime.now();
    var expected = group.nextExecutedAt;
    for (final at in missedTicks(group, now)) {
      final next = AutoScheduleCalculator.calculateNext(group, at);
      final committed = await _commitTick(
        group,
        expected,
        next,
        (stored) {
          // * Membatalkan klaim, jadi jadwalnya tidak habis tanpa hasil
          if (record && !stored.hasBookableItem) {
            throw StateError('tidak ada item yang bisa dibukukan');
          }
          final paused = _inPause(stored, at);
          if (record && !paused) return [?_bookOneTick(stored, at, now)];
          return [
            AutoTransactionLog(
              scheduledAt: at,
              executedAt: now,
              status: AutoTransactionLogStatus.skipped.index,
              errorMessage: paused
                  ? 'Grup sedang di-pause'
                  : 'Dilewati oleh pengguna',
            ),
          ];
        },
        allowPaused: true,
        missed: true,
      );
      if (committed == null) return false;
      expected = next;
    }
    final cleared = await _repo.clearMissed(ulid: ulid).run();
    if (cleared.isLeft()) return false;
    // * Run yang sedang berjalan bisa sudah melewati grup ini
    await _inFlight;
    await runPendingExecutions();
    return true;
  }

  // ─── Private ──────────────────────────────────────────────────────────────

  // * Klaim tick + pembukuan + log dalam satu write transaction. Return null
  // * jika klaim kalah atau commit gagal (semua perubahan di-rollback).
  Future<List<AutoTransactionLog>?> _commitTick(
    AutoTransactionGroup group,
    DateTime? expected,
    DateTime next,
    List<AutoTransactionLog> Function(AutoTransactionGroup stored) book, {
    bool allowPaused = false,
    bool missed = false,
  }) async {
    final result = await _repo
        .commitTick(
          ulid: group.ulid,
          expected: expected,
          next: next,
          allowPaused: allowPaused,
          missed: missed,
          book: book,
        )
        .run();
    return result.match((failure) {
      logError(
        'Commit tick group ${group.ulid} gagal: ${failure.message}',
        null,
        null,
      );
      return null;
    }, (logs) => logs);
  }

  Future<void> _processGroup(AutoTransactionGroup group) async {
    // * Menunggu pilihan pengguna untuk jadwal yang terlewat
    if (group.missedPending ?? false) return;

    final now = DateTime.now();
    final windowStart = now.subtract(const Duration(days: 7));
    final endExclusive = _endExclusive(group);

    logDomain('Processing group: ${group.ulid}');

    // * Auto-resume jika pauseEndAt sudah lewat (AUTO-9)
    if (group.isPaused) {
      final pauseEnd = group.pauseEndAt;
      if (pauseEnd != null && !pauseEnd.isAfter(now)) {
        await _repo.resumeGroup(ulid: group.ulid).run();
        group.isPaused = false;
        group.pauseStartAt = null;
        group.pauseEndAt = null;
        logInfo('Auto-resume group: ${group.ulid}');
      } else {
        // * Masih pause — lewati semua tick, lanjut nextExecutedAt
        await _skipAllPendingTicks(group, now, endExclusive);
        return;
      }
    }

    final DateTime? initial = group.nextExecutedAt;
    DateTime? expected = initial;
    var scheduled = expected ?? now;
    final List<AutoTransactionLog> logs = [];
    int totalSuccess = 0;
    int totalFailure = 0;
    int totalSkipped = 0;

    // * Loop semua jadwal yang belum dieksekusi. `scheduled` adalah penunjuk
    // * tersimpan, `slot` tanggal dan jam jadwalnya
    var slot = AutoScheduleCalculator.pointer(group) ?? scheduled;
    while (!slot.isAfter(now) && !_isPastEnd(slot, endExclusive)) {
      final next = AutoScheduleCalculator.calculateNext(group, slot);
      final at = slot;
      final committed = await _commitTick(group, expected, next, (stored) {
        if (at.isBefore(windowStart)) {
          // * Terlalu lama terlewat → skip
          return [
            AutoTransactionLog(
              scheduledAt: at,
              executedAt: now,
              status: AutoTransactionLogStatus.skipped.index,
              errorMessage: 'Eksekusi terlewat lebih dari 7 hari',
            ),
          ];
        }
        return [?_bookOneTick(stored, at, now)];
      });
      if (committed == null) {
        // * Runner lain/pengguna sudah mengubah grup, atau commit gagal
        // * (dan sudah di-rollback) — tick akan dicoba lagi di run berikutnya
        logInfo('Tick group ${group.ulid} tidak dibukukan pada run ini');
        if (identical(expected, initial)) return;
        break;
      }
      expected = next;
      for (final log in committed) {
        logs.add(log);
        if (log.logStatus == AutoTransactionLogStatus.skipped) {
          totalSkipped++;
        } else {
          totalSuccess += log.successCount;
          totalFailure += log.failureCount;
        }
      }

      scheduled = next;
      slot = next;
    }

    // * Nonaktifkan grup jika sudah melewati endDate (inklusif seharian)
    bool stillActive = group.isActive;
    if (_isPastEnd(slot, endExclusive)) {
      stillActive = false;
      logInfo('Group ${group.ulid} nonaktif karena melewati endDate');
    }

    // * CAS: tidak menimpa perubahan jadwal/aktif/pause oleh pengguna
    await _repo
        .updateGroupAfterExecution(
          ulid: group.ulid,
          expectedNext: scheduled,
          nextExecutedAt: slot,
          lastExecutedAt: now,
          isActive: stillActive,
        )
        .run();
    final stored = (await _repo.getGroupByUlid(ulid: group.ulid).run()).match(
      (_) => null,
      (success) => success.data,
    );
    stillActive = stored?.isActive ?? stillActive;

    // * Re-arm exact alarm for the next tick so subsequent executions are
    //   triggered precisely at the scheduled time, not by WorkManager drift.
    if (stillActive && _alarmService != null) {
      // Reflect the updated nextExecutedAt on the in-memory group object
      // so the alarm service sees the correct next time.
      group.nextExecutedAt = stored?.nextExecutedAt ?? slot;
      group.isActive = stillActive;
      await _alarmService.scheduleForGroup(group);
    } else if (!stillActive && _alarmService != null) {
      await _alarmService.cancelForGroup(group);
    }

    // * Kirim satu notifikasi per grup per run
    if (logs.isNotEmpty) {
      await _notifService.showExecutionResult(
        group,
        totalSuccess,
        totalFailure,
        totalSkipped,
      );
    }
  }

  Future<void> _skipAllPendingTicks(
    AutoTransactionGroup group,
    DateTime now,
    DateTime? endExclusive,
  ) async {
    final skipped = <DateTime>[];
    var scheduled = AutoScheduleCalculator.pointer(group) ?? now;
    while (!scheduled.isAfter(now)) {
      if (!_isPastEnd(scheduled, endExclusive)) skipped.add(scheduled);
      scheduled = AutoScheduleCalculator.calculateNext(group, scheduled);
    }

    final committed = await _commitTick(
      group,
      group.nextExecutedAt,
      scheduled,
      (_) => [
        for (final at in skipped)
          AutoTransactionLog(
            scheduledAt: at,
            executedAt: now,
            status: AutoTransactionLogStatus.skipped.index,
            errorMessage: 'Grup sedang di-pause',
          ),
      ],
      allowPaused: true,
    );
    if (committed == null) return;

    // * Grup yang di-pause tetap dinonaktifkan setelah endDate (AUTO-6)
    final stillActive = group.isActive && !_isPastEnd(scheduled, endExclusive);
    await _repo
        .updateGroupAfterExecution(
          ulid: group.ulid,
          expectedNext: scheduled,
          nextExecutedAt: scheduled,
          lastExecutedAt: now,
          isActive: stillActive,
        )
        .run();
    if (!stillActive) await _alarmService?.cancelForGroup(group);
  }

  // * Dijalankan sinkron di dalam write transaction commitTick: exception di
  // * sini me-rollback klaim, transaksi, dan saldo sekaligus. Item juga dibaca
  // * di sini: impor yang bersamaan mengganti semua id internal
  AutoTransactionLog? _bookOneTick(
    AutoTransactionGroup group,
    DateTime at,
    DateTime now,
  ) {
    final scheduledFor = AutoScheduleCalculator.scheduledFor(group, at);
    // * Sudah dibukukan versi lama (yang belum memberi ID tetap)
    if (_repo.wasBookedSync(group, at)) return null;

    // * Mis. jadwal selama jeda yang baru diketahui setelah jedanya berakhir
    if (_beforeEffective(group, scheduledFor)) {
      return AutoTransactionLog(
        scheduledAt: at,
        executedAt: now,
        status: AutoTransactionLogStatus.skipped.index,
        errorMessage: 'Di luar masa berlaku jadwal',
      );
    }

    final activeItems = group.liveItems.where((i) => i.isActive).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    if (activeItems.isEmpty) {
      return AutoTransactionLog(
        scheduledAt: at,
        executedAt: now,
        status: AutoTransactionLogStatus.skipped.index,
        errorMessage: 'Tidak ada item aktif dalam grup',
      );
    }

    final params = <CreateTransactionParams>[];
    final skipErrors = <String>[];

    for (final item in activeItems) {
      // * ID tetap: jadwal yang sama tidak dibukukan lagi, juga kalau
      // * transaksinya sudah dihapus pengguna
      if (_transactionRepo.transactionExistsSync(
        recurringTransactionId(item.ulid, scheduledFor),
      )) {
        continue;
      }
      final assetUlid = item.asset.target?.ulid;
      if (!item.isComplete || assetUlid == null) {
        skipErrors.add('Item ${item.ulid}: isi item belum lengkap');
        continue;
      }
      params.add(
        CreateTransactionParams(
          assetUlid: assetUlid,
          categoryUlid: item.category.target?.ulid,
          type: CategoryType.values[item.type!],
          amountMinor: item.amountMinor,
          transactionDate: at,
          description: item.description,
          recurring: (itemUlid: item.ulid, scheduledFor: scheduledFor),
        ),
      );
    }

    if (params.isEmpty && skipErrors.isEmpty) return null;
    // * Semua item invalid
    if (params.isEmpty) {
      return AutoTransactionLog(
        scheduledAt: at,
        executedAt: now,
        status: AutoTransactionLogStatus.failed.index,
        failureCount: skipErrors.length,
        errorMessage: skipErrors.join('; '),
      );
    }

    // * Eksekusi bulk create transaction di transaksi yang sama
    final data = _transactionRepo.createManyTransactionsSync(params);
    final successCount = data.successfulTransactions.length;
    final failureCount = skipErrors.length + data.failedTransactions.length;
    final String? txError = data.failedTransactions.isEmpty
        ? null
        : data.failedTransactions.map((f) => f.errorMessage).join('; ');
    logInfo(
      'Group ${group.ulid}: $successCount berhasil, ${data.failedTransactions.length} gagal',
    );

    // * Gabungkan semua pesan error
    final allErrors = [
      if (skipErrors.isNotEmpty) skipErrors.join('; '),
      ?txError,
    ].join('; ');

    final logStatus = switch ((successCount, failureCount)) {
      (> 0, 0) when skipErrors.isEmpty => AutoTransactionLogStatus.success,
      (> 0, _) => AutoTransactionLogStatus.partial,
      _ => AutoTransactionLogStatus.failed,
    };

    return AutoTransactionLog(
      scheduledAt: at,
      executedAt: now,
      status: logStatus.index,
      successCount: successCount,
      failureCount: failureCount,
      errorMessage: allErrors.isEmpty ? null : allErrors,
    );
  }
}
