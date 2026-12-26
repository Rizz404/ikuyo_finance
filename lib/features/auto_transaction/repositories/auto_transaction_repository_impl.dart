import 'package:fpdart/fpdart.dart' hide Order;
import 'package:ikuyo_finance/core/constants/server_limits.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_book.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/storage/query_extensions.dart';
import 'package:ikuyo_finance/core/utils/local_time.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/wrapper/failure.dart';
import 'package:ikuyo_finance/core/wrapper/success.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_item.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_calculator.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_fields.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_item_template.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log_status.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_group_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/create_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_group_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/update_auto_item_params.dart';
import 'package:ikuyo_finance/features/auto_transaction/repositories/auto_transaction_repository.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/item_templates.dart';
import 'package:ikuyo_finance/objectbox.g.dart';

class AutoTransactionRepositoryImpl implements AutoTransactionRepository {
  final ObjectBoxStorage _storage;

  const AutoTransactionRepositoryImpl(this._storage);

  Box<AutoTransactionGroup> get _groupBox =>
      _storage.box<AutoTransactionGroup>();
  Box<AutoTransactionItem> get _itemBox => _storage.box<AutoTransactionItem>();
  Box<AutoTransactionLog> get _logBox => _storage.box<AutoTransactionLog>();

  // * Data terhapus diperlakukan sama seperti tidak ada
  AutoTransactionGroup? _findGroup(String ulid) => _groupBox
      .query(
        AutoTransactionGroup_.ulid
            .equals(ulid)
            .and(AutoTransactionGroup_.deletedAt.isNull()),
      )
      .findFirstAndClose();

  AutoTransactionItem? _findItem(String ulid) => _itemBox
      .query(
        AutoTransactionItem_.ulid
            .equals(ulid)
            .and(AutoTransactionItem_.deletedAt.isNull()),
      )
      .findFirstAndClose();

  // * Aturan sama dengan input transaksi baru
  void _applyTemplate(AutoTransactionItem item, AutoItemTemplate template) {
    final asset = _storage
        .box<Asset>()
        .query(
          Asset_.ulid.equals(template.assetUlid).and(Asset_.deletedAt.isNull()),
        )
        .findFirstAndClose();
    if (asset == null) throw Exception('Aset tidak ditemukan');

    final book = CurrencyBook.read(_storage.store);
    final currency = book.of(asset);
    final wrong =
        template.currency != null && template.currency != currency ||
        // * Pindah ke aset bermata uang lain: nominal baru wajib diisi
        item.amountMinor != null &&
            book.of(item.asset.target) != currency &&
            template.currency == null;
    if (wrong) throw Exception('Isi nominal dalam mata uang aset tujuan');

    Category? category;
    if (template.categoryUlid case final ulid?) {
      category = _storage
          .box<Category>()
          .query(Category_.ulid.equals(ulid).and(Category_.deletedAt.isNull()))
          .findFirstAndClose();
      if (category == null) throw Exception('Kategori tidak ditemukan');
      if (category.categoryType != template.type) {
        throw Exception('Jenis transaksi harus sama dengan jenis kategori');
      }
    }

    if (template.amountMinor <= 0 ||
        !isWithinServerLimit(template.amountMinor)) {
      throw Exception('Nominal item tidak valid');
    }
    // * Deskripsi lama yang terlalu panjang boleh tetap selama tidak diubah
    if (template.description != item.description) {
      _ensureTextLimits(description: template.description);
    }

    item.asset.target = asset;
    item.category.target = category;
    item.type = template.type.index;
    item.amountMinor = template.amountMinor;
    item.description = template.description;
    item.transaction.targetId = 0;
  }

  Condition<AutoTransactionItem> _liveItemsOf(int groupId) =>
      AutoTransactionItem_.group
          .equals(groupId)
          .and(AutoTransactionItem_.deletedAt.isNull());

  static void _setNext(AutoTransactionGroup group, DateTime next) {
    group.nextExecutedAt = next;
    group.nextScheduledFor = AutoScheduleCalculator.scheduledFor(group, next);
  }

  static Object _scheduleOf(AutoTransactionGroup g) => (
    g.frequency,
    g.scheduleHour,
    g.scheduleMinute,
    g.dayOfWeek,
    g.dayOfMonth,
    g.monthOfYear,
    g.intervalDays,
    g.activeDaysMask,
    localDay(g.startDate),
  );

  // * Batas server; hanya teks yang berubah yang diperiksa, supaya grup lama
  // * yang sudah terlalu panjang tetap bisa diubah bagian lainnya
  void _ensureTextLimits({String? name, String? description}) {
    if ((name?.runes.length ?? 0) > maxNameLength) {
      throw Exception('Nama grup maksimal $maxNameLength karakter');
    }
    if ((description?.runes.length ?? 0) > maxDescriptionLength) {
      throw Exception('Deskripsi maksimal $maxDescriptionLength karakter');
    }
  }

  // * Keadaan yang ditolak impor backup tidak boleh bisa dibuat di sini
  void _ensureRunnable(AutoTransactionGroup group) {
    if (!group.isActive) return;
    if (hasInvalidSchedule(
      frequency: group.frequency,
      hour: group.scheduleHour,
      minute: group.scheduleMinute,
      dayOfWeek: group.dayOfWeek,
      dayOfMonth: group.dayOfMonth,
      monthOfYear: group.monthOfYear,
      intervalDays: group.intervalDays,
      activeDaysMask: group.activeDaysMask,
    )) {
      throw Exception('Perbaiki jadwal grup sebelum mengaktifkannya');
    }
  }

  // ─── Group CRUD ───────────────────────────────────────────────────────────

  @override
  TaskEither<Failure, Success<AutoTransactionGroup>> createGroup(
    CreateAutoGroupParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Buat auto transaction group');
        _ensureTextLimits(name: params.name, description: params.description);

        // * Validasi batas 10 grup dengan scheduleHour:scheduleMinute yang sama
        final conflictCount = _groupBox
            .query(
              AutoTransactionGroup_.scheduleHour
                  .equals(params.scheduleHour)
                  .and(
                    AutoTransactionGroup_.scheduleMinute.equals(
                      params.scheduleMinute,
                    ),
                  )
                  .and(AutoTransactionGroup_.isActive.equals(true))
                  .and(AutoTransactionGroup_.deletedAt.isNull()),
            )
            .build()
            .count();

        if (conflictCount >= 10) {
          throw Exception(
            'Maksimal 10 grup dengan jadwal ${params.scheduleHour.toString().padLeft(2, '0')}:${params.scheduleMinute.toString().padLeft(2, '0')} yang sama',
          );
        }

        final group = AutoTransactionGroup(
          name: params.name,
          description: params.description,
          frequency: params.frequency.index,
          scheduleHour: params.scheduleHour,
          scheduleMinute: params.scheduleMinute,
          dayOfWeek: params.dayOfWeek,
          dayOfMonth: params.dayOfMonth,
          monthOfYear: params.monthOfYear,
          intervalDays: params.intervalDays,
          activeDaysMask: params.activeDaysMask,
          startDate: params.startDate,
          endDate: params.endDate,
        );

        _setNext(group, AutoScheduleCalculator.calculateFirst(group));
        group.effectiveFrom = localMinute(group.createdAt);
        _ensureRunnable(group);
        _groupBox.put(group);
        logInfo('Auto transaction group berhasil dibuat: ${group.ulid}');

        return Success(message: 'Grup berhasil dibuat', data: group);
      },
      (error, stackTrace) {
        logError('Gagal membuat auto transaction group', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, Success<AutoTransactionGroup>> updateGroup(
    UpdateAutoGroupParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Update auto transaction group', 'ulid: ${params.ulid}');

        final group = _findGroup(params.ulid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        _ensureNotWaiting(group);

        // * Validasi konflik jadwal jika jam/menit berubah
        final newHour = params.scheduleHour ?? group.scheduleHour;
        final newMinute = params.scheduleMinute ?? group.scheduleMinute;
        if (newHour != group.scheduleHour ||
            newMinute != group.scheduleMinute) {
          final conflictCount = _groupBox
              .query(
                AutoTransactionGroup_.scheduleHour
                    .equals(newHour)
                    .and(AutoTransactionGroup_.scheduleMinute.equals(newMinute))
                    .and(AutoTransactionGroup_.isActive.equals(true))
                    .and(AutoTransactionGroup_.ulid.notEquals(params.ulid))
                    .and(AutoTransactionGroup_.deletedAt.isNull()),
              )
              .build()
              .count();

          if (conflictCount >= 10) {
            throw Exception(
              'Maksimal 10 grup dengan jadwal ${newHour.toString().padLeft(2, '0')}:${newMinute.toString().padLeft(2, '0')} yang sama',
            );
          }
        }

        final description = params.description?.call();
        _ensureTextLimits(
          name: params.name == group.name ? null : params.name,
          description: description == group.description ? null : description,
        );
        final scheduleBefore = _scheduleOf(group);
        if (params.name != null) group.name = params.name!;
        if (params.description != null) group.description = description;
        if (params.frequency != null) {
          group.frequency = params.frequency!.index;
        }
        if (params.scheduleHour != null) {
          group.scheduleHour = params.scheduleHour!;
        }
        if (params.scheduleMinute != null) {
          group.scheduleMinute = params.scheduleMinute!;
        }
        if (params.dayOfWeek != null) group.dayOfWeek = params.dayOfWeek!();
        if (params.dayOfMonth != null) {
          group.dayOfMonth = params.dayOfMonth!();
        }
        if (params.monthOfYear != null) {
          group.monthOfYear = params.monthOfYear!();
        }
        if (params.intervalDays != null) {
          group.intervalDays = params.intervalDays!;
        }
        if (params.activeDaysMask != null) {
          group.activeDaysMask = params.activeDaysMask!;
        }
        if (params.startDate != null) group.startDate = params.startDate!;
        if (params.endDate != null) group.endDate = params.endDate!();
        if (params.isActive != null) group.isActive = params.isActive!;

        // * Recalculate nextExecutedAt jika ada field jadwal yang berubah
        if (_scheduleOf(group) != scheduleBefore ||
            group.nextExecutedAt == null) {
          _setNext(group, AutoScheduleCalculator.calculateFirst(group));
          group.effectiveFrom = localMinute(DateTime.now());
        }
        _ensureRunnable(group);
        group.updatedAt = DateTime.now();
        _groupBox.put(group);

        logInfo('Auto transaction group berhasil diupdate: ${group.ulid}');
        return Success(message: 'Grup berhasil diperbarui', data: group);
      },
      (error, stackTrace) {
        logError('Gagal update auto transaction group', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> deleteGroup({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Hapus auto transaction group', 'ulid: $ulid');

        final group = _findGroup(ulid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        _storage.store.runInTransaction(TxMode.write, () {
          final now = DateTime.now();

          // * Tandai semua item milik grup ini
          final items = _itemBox.query(_liveItemsOf(group.id)).findAndClose();
          for (final item in items) {
            item.deletedAt = item.updatedAt = now;
          }
          _itemBox.putMany(items);

          // * Log lokal saja, jadi benar-benar dihapus
          final logs = _logBox
              .query(AutoTransactionLog_.group.equals(group.id))
              .findAndClose();
          _logBox.removeMany(logs.map((e) => e.id).toList());

          group.deletedAt = group.updatedAt = now;
          _groupBox.put(group);
        });

        logInfo('Auto transaction group berhasil dihapus: $ulid');
        return const ActionSuccess(message: 'Grup berhasil dihapus');
      },
      (error, stackTrace) {
        logError('Gagal hapus auto transaction group', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, Success<List<AutoTransactionGroup>>> getGroups() {
    return TaskEither.tryCatch(
      () async {
        final groups = _groupBox
            .query(AutoTransactionGroup_.deletedAt.isNull())
            .findAndClose();
        groups.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return Success(
          message: '${groups.length} grup ditemukan',
          data: groups,
        );
      },
      (error, stackTrace) {
        logError('Gagal mengambil auto transaction groups', error, stackTrace);
        return Failure(message: 'Gagal mengambil daftar grup');
      },
    );
  }

  @override
  TaskEither<Failure, Success<AutoTransactionGroup>> getGroupByUlid({
    required String ulid,
  }) {
    return TaskEither.tryCatch(
      () async {
        final group = _findGroup(ulid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        return Success(data: group);
      },
      (error, stackTrace) {
        logError('Gagal mengambil auto transaction group', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  // ─── Item CRUD ────────────────────────────────────────────────────────────

  @override
  TaskEither<Failure, Success<AutoTransactionItem>> createItem(
    CreateAutoItemParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Buat auto transaction item', 'group: ${params.groupUlid}');

        final group = _findGroup(params.groupUlid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        // * Validasi batas 20 item aktif per grup
        final activeItemCount = _itemBox
            .query(
              _liveItemsOf(
                group.id,
              ).and(AutoTransactionItem_.isActive.equals(true)),
            )
            .build()
            .count();

        if (activeItemCount >= 20) {
          throw Exception('Maksimal 20 item aktif per grup');
        }

        final item = AutoTransactionItem(sortOrder: params.sortOrder);
        _applyTemplate(item, params.template);
        item.group.target = group;

        _itemBox.put(item);

        logInfo('Auto transaction item berhasil dibuat: ${item.ulid}');
        return Success(message: 'Item berhasil ditambahkan', data: item);
      },
      (error, stackTrace) {
        logError('Gagal membuat auto transaction item', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, Success<AutoTransactionItem>> updateItem(
    UpdateAutoItemParams params,
  ) {
    return TaskEither.tryCatch(
      () async {
        logService('Update auto transaction item', 'ulid: ${params.ulid}');

        final item = _findItem(params.ulid);

        if (item == null) {
          throw Exception('Item tidak ditemukan');
        }

        if (params.sortOrder != null) item.sortOrder = params.sortOrder!;
        if (params.isActive != null) item.isActive = params.isActive!;
        if (params.template != null) _applyTemplate(item, params.template!);

        if (item.isActive && !item.isComplete) {
          throw Exception('Lengkapi isi item sebelum mengaktifkannya');
        }
        item.updatedAt = DateTime.now();
        _itemBox.put(item);

        logInfo('Auto transaction item berhasil diupdate: ${item.ulid}');
        return Success(message: 'Item berhasil diperbarui', data: item);
      },
      (error, stackTrace) {
        logError('Gagal update auto transaction item', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> deleteItem({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Hapus auto transaction item', 'ulid: $ulid');

        final item = _findItem(ulid);

        if (item == null) {
          throw Exception('Item tidak ditemukan');
        }

        item.deletedAt = item.updatedAt = DateTime.now();
        _itemBox.put(item);
        logInfo('Auto transaction item berhasil dihapus: $ulid');
        return const ActionSuccess(message: 'Item berhasil dihapus');
      },
      (error, stackTrace) {
        logError('Gagal hapus auto transaction item', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, Success<List<AutoTransactionItem>>> getItemsByGroup({
    required String groupUlid,
  }) {
    return TaskEither.tryCatch(
      () async {
        final group = _findGroup(groupUlid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        final items = _itemBox
            .query(_liveItemsOf(group.id))
            .order(AutoTransactionItem_.sortOrder)
            .build()
            .find();

        return Success(message: '${items.length} item ditemukan', data: items);
      },
      (error, stackTrace) {
        logError('Gagal mengambil items grup', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> reorderItems({
    required String groupUlid,
    required List<String> orderedUlids,
  }) {
    return TaskEither.tryCatch(
      () async {
        logService('Reorder items', 'group: $groupUlid');

        final group = _findGroup(groupUlid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        final items = _itemBox.query(_liveItemsOf(group.id)).findAndClose();

        final itemMap = {for (final item in items) item.ulid: item};
        final now = DateTime.now();

        for (int i = 0; i < orderedUlids.length; i++) {
          final item = itemMap[orderedUlids[i]];
          if (item != null) {
            item.sortOrder = i;
            item.updatedAt = now;
          }
        }

        _itemBox.putMany(items);
        return const ActionSuccess(message: 'Urutan item berhasil disimpan');
      },
      (error, stackTrace) {
        logError('Gagal reorder items', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  // ─── Pause Management ─────────────────────────────────────────────────────

  @override
  TaskEither<Failure, ActionSuccess> pauseGroup({
    required String ulid,
    DateTime? pauseStartAt,
    DateTime? resumeAt,
  }) {
    return TaskEither.tryCatch(
      () async {
        logService('Pause gruppe', 'ulid: $ulid, resumeAt: $resumeAt');

        final group = _findGroup(ulid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        group.isPaused = true;
        group.pauseStartAt = pauseStartAt ?? DateTime.now();
        group.pauseEndAt = resumeAt; // * null = pause manual
        group.updatedAt = DateTime.now();
        _groupBox.put(group);

        logInfo('Grup di-pause: $ulid');
        return const ActionSuccess(message: 'Grup berhasil di-pause');
      },
      (error, stackTrace) {
        logError('Gagal pause grup', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> resumeGroup({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Resume grup', 'ulid: $ulid');

        final group = _findGroup(ulid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        // * Jeda berjangka berakhir pada waktunya, bukan saat aplikasi dibuka.
        // * Jadwal terlewat yang masih menunggu pilihan tidak ikut digeser
        final now = DateTime.now();
        final end = group.pauseEndAt;
        if (!(group.missedPending ?? false)) {
          group.effectiveFrom = localMinute(
            end != null && end.isBefore(now) ? end : now,
          );
        }
        group.isPaused = false;
        group.pauseStartAt = null;
        group.pauseEndAt = null;
        group.updatedAt = now;
        _groupBox.put(group);

        logInfo('Grup di-resume: $ulid');
        return const ActionSuccess(message: 'Grup berhasil di-resume');
      },
      (error, stackTrace) {
        logError('Gagal resume grup', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> clearMissed({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        final group = _findGroup(ulid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        group.missedPending = false;
        group.updatedAt = DateTime.now();
        _groupBox.put(group);
        return const ActionSuccess(message: 'Pilihan disimpan');
      },
      (error, stackTrace) {
        logError('Gagal menyimpan pilihan jadwal', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  // * Mengubah jadwal akan menghapus jadwal terlewat tanpa pilihan
  void _ensureNotWaiting(AutoTransactionGroup group) {
    if (group.missedPending ?? false) {
      throw Exception('Pilih dulu jadwal yang terlewat');
    }
  }

  @override
  TaskEither<Failure, ActionSuccess> toggleGroup({
    required String ulid,
    required bool isActive,
  }) {
    return TaskEither.tryCatch(
      () async {
        final group = _findGroup(ulid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        _ensureNotWaiting(group);

        // * Aktifkan ulang: mulai dari jadwal berikutnya, jangan backfill
        // * periode saat grup nonaktif (AUTO-5)
        if (isActive && !group.isActive) {
          _setNext(group, AutoScheduleCalculator.calculateFirst(group));
          group.effectiveFrom = localMinute(DateTime.now());
        }
        group.isActive = isActive;
        _ensureRunnable(group);
        group.updatedAt = DateTime.now();
        _groupBox.put(group);

        return ActionSuccess(
          message: isActive ? 'Grup diaktifkan' : 'Grup dinonaktifkan',
        );
      },
      (error, stackTrace) {
        logError('Gagal toggle grup', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  // ─── Scheduler Operations ─────────────────────────────────────────────────

  @override
  TaskEither<Failure, Success<List<AutoTransactionGroup>>> prepareRun() {
    return TaskEither.tryCatch(
      () async {
        return _storage.store.runInTransaction(TxMode.write, () {
          detachItemTemplates(_storage.store);
          final moved = <AutoTransactionGroup>[];
          for (final group
              in _groupBox
                  .query(AutoTransactionGroup_.deletedAt.isNull())
                  .findAndClose()) {
            if (group.nextScheduledFor == null) continue;
            final slot = AutoScheduleCalculator.pointer(group);
            if (slot == null || slot == group.nextExecutedAt) continue;
            group.nextExecutedAt = slot;
            moved.add(group);
          }
          _groupBox.putMany(moved);
          return Success(message: 'Jadwal siap', data: moved);
        });
      },
      (error, stackTrace) {
        logError('Gagal menyiapkan jadwal', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, Success<List<AutoTransactionGroup>>> getPendingGroups() {
    return TaskEither.tryCatch(
      () async {
        final now = DateTime.now();

        final groups = _groupBox
            .query(
              AutoTransactionGroup_.isActive
                  .equals(true)
                  .and(
                    AutoTransactionGroup_.nextExecutedAt.lessOrEqualDate(now),
                  )
                  .and(AutoTransactionGroup_.deletedAt.isNull()),
            )
            .build()
            .find();

        logService(
          'Ambil pending groups',
          '${groups.length} grup menunggu eksekusi',
        );

        return Success(message: '${groups.length} grup pending', data: groups);
      },
      (error, stackTrace) {
        logError('Gagal mengambil pending groups', error, stackTrace);
        return Failure(message: 'Gagal mengambil grup yang menunggu eksekusi');
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> updateGroupAfterExecution({
    required String ulid,
    DateTime? expectedNext,
    required DateTime nextExecutedAt,
    required DateTime lastExecutedAt,
    required bool isActive,
  }) {
    return TaskEither.tryCatch(
      () async {
        return _storage.store.runInTransaction(TxMode.write, () {
          final group = _findGroup(ulid);

          if (group == null) {
            throw Exception('Grup tidak ditemukan');
          }

          if (expectedNext != null &&
              group.nextExecutedAt?.millisecondsSinceEpoch !=
                  expectedNext.millisecondsSinceEpoch) {
            return const ActionSuccess(
              message: 'Jadwal grup sudah berubah, update dilewati',
            );
          }

          _setNext(group, nextExecutedAt);
          group.lastExecutedAt = lastExecutedAt;
          // * Scheduler hanya boleh menonaktifkan, bukan mengaktifkan ulang
          group.isActive = expectedNext == null
              ? isActive
              : group.isActive && isActive;
          group.updatedAt = DateTime.now();
          _groupBox.put(group);

          return const ActionSuccess(
            message: 'Grup diperbarui setelah eksekusi',
          );
        });
      },
      (error, stackTrace) {
        logError('Gagal update grup setelah eksekusi', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, bool> claimTick({
    required String ulid,
    required DateTime? expected,
    required DateTime next,
  }) {
    return TaskEither.tryCatch(
      () async {
        // * Compare-and-set dalam write transaction ObjectBox (diserialisasi
        // * antar isolate) agar satu tick hanya dibukukan sekali
        return _storage.store.runInTransaction(TxMode.write, () {
          final group = _findGroup(ulid);
          if (group == null || !group.isActive) return false;
          final stored = group.nextExecutedAt?.millisecondsSinceEpoch;
          if (stored != expected?.millisecondsSinceEpoch) return false;
          _setNext(group, next);
          group.updatedAt = DateTime.now();
          _groupBox.put(group);
          return true;
        });
      },
      (error, stackTrace) {
        logError('Gagal klaim tick grup', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, List<AutoTransactionLog>?> commitTick({
    required String ulid,
    required DateTime? expected,
    required DateTime next,
    bool allowPaused = false,
    required List<AutoTransactionLog> Function(AutoTransactionGroup group) book,
  }) {
    return TaskEither.tryCatch(
      () async {
        return _storage.store.runInTransaction(TxMode.write, () {
          final group = _findGroup(ulid);
          if (group == null || !group.isActive) return null;
          if (group.isPaused && !allowPaused) return null;
          final stored = group.nextExecutedAt?.millisecondsSinceEpoch;
          if (stored != expected?.millisecondsSinceEpoch) return null;
          _setNext(group, next);
          group.updatedAt = DateTime.now();
          _groupBox.put(group);

          final logs = book(group);
          for (final log in logs) {
            log.group.target = group;
          }
          _logBox.putMany(logs);
          return logs;
        });
      },
      (error, stackTrace) {
        logError('Gagal commit tick grup', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  bool wasBookedSync(AutoTransactionGroup group, DateTime scheduledAt) =>
      _logBox
          .query(
            AutoTransactionLog_.group
                .equals(group.id)
                .and(AutoTransactionLog_.scheduledAt.equalsDate(scheduledAt))
                .and(
                  AutoTransactionLog_.status.oneOf([
                    AutoTransactionLogStatus.success.index,
                    AutoTransactionLogStatus.partial.index,
                  ]),
                ),
          )
          .countAndClose() >
      0;

  @override
  TaskEither<Failure, ActionSuccess> saveExecutionLog(AutoTransactionLog log) {
    return TaskEither.tryCatch(
      () async {
        _logBox.put(log);
        logService(
          'Simpan log eksekusi',
          'group: ${log.group.target?.ulid}, status: ${log.logStatus.name}',
        );
        return const ActionSuccess(message: 'Log disimpan');
      },
      (error, stackTrace) {
        logError('Gagal menyimpan log eksekusi', error, stackTrace);
        return Failure(message: 'Gagal menyimpan log');
      },
    );
  }

  @override
  TaskEither<Failure, Success<List<AutoTransactionLog>>> getLogsByGroup({
    required String groupUlid,
  }) {
    return TaskEither.tryCatch(
      () async {
        final group = _findGroup(groupUlid);

        if (group == null) {
          throw Exception('Grup tidak ditemukan');
        }

        final logs = _logBox
            .query(AutoTransactionLog_.group.equals(group.id))
            .order(AutoTransactionLog_.scheduledAt, flags: Order.descending)
            .build()
            .find();

        return Success(message: '${logs.length} log ditemukan', data: logs);
      },
      (error, stackTrace) {
        logError('Gagal mengambil log grup', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }

  @override
  TaskEither<Failure, ActionSuccess> deleteLog({required String ulid}) {
    return TaskEither.tryCatch(
      () async {
        logService('Hapus auto transaction log', 'ulid: $ulid');

        final log = _logBox
            .query(AutoTransactionLog_.ulid.equals(ulid))
            .build()
            .findFirst();

        if (log == null) {
          throw Exception('Log tidak ditemukan');
        }

        _logBox.remove(log.id);
        logInfo('Auto transaction log berhasil dihapus: $ulid');
        return const ActionSuccess(message: 'Log berhasil dihapus');
      },
      (error, stackTrace) {
        logError('Gagal hapus auto transaction log', error, stackTrace);
        return Failure(message: error.toString());
      },
    );
  }
}
