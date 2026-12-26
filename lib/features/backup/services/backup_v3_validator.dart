/// Pemeriksaan isi [BackupV3] sebelum apa pun ditulis. Yang ditolak adalah
/// nilai yang tidak mungkin dihasilkan aplikasi; data bermasalah yang memang
/// dibiarkan migrasi (nominal nol, tanpa aset, nama kosong) tetap diterima.
library;

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_fields.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_frequency.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_log_status.dart';
import 'package:ikuyo_finance/features/backup/models/backup_v3.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/category/models/category.dart';

// * Sama dengan batas amountToMinor
const _maxMinor = 9007199254740992;

final _timestamp = RegExp(
  r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d):(\d\d)\.\d{3}(\d{3})?Z?$',
);
final _localMinute = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)$');
final _calendarDay = RegExp(r'^(\d{4})-(\d\d)-(\d\d)$');

/// DateTime.parse menerima 2026-13-01 lalu menggesernya, jadi tiap bagian
/// dibandingkan dengan hasilnya (UTC, agar bebas dari lompatan DST)
bool _isReal(RegExp format, String value) {
  final match = format.firstMatch(value);
  if (match == null) return false;
  final part = [
    for (var i = 1; i <= match.groupCount && i <= 6; i++)
      int.parse(match.group(i)!),
  ];
  while (part.length < 6) {
    part.add(0);
  }
  final date = DateTime.utc(
    part[0],
    part[1],
    part[2],
    part[3],
    part[4],
    part[5],
  );
  return date.year == part[0] &&
      date.month == part[1] &&
      date.day == part[2] &&
      date.hour == part[3] &&
      date.minute == part[4] &&
      date.second == part[5];
}

/// Satu baris; [fail] tidak memuat isi data, hanya tabel, ID, dan kolom
class _Row {
  final String table;
  final Map<String, dynamic> values;

  const _Row(this.table, this.values);

  Never fail(String column) => throw FormatException(
    'backup tidak valid: $table.$column (${values['ulid']})',
  );

  bool get deleted => values['deletedAt'] != null;

  T value<T>(String column) {
    final value = values[column];
    if (value is! T) fail(column);
    return value;
  }

  void text(String column) => value<String?>(column);

  String? id(String column, {bool required = false}) {
    final id = value<String?>(column);
    if (id == null) {
      if (required) fail(column);
    } else if (id.isEmpty || id != toEntityId(id)) {
      fail(column);
    }
    return id;
  }

  void time(String column, {bool required = false, RegExp? format}) {
    final time = value<String?>(column);
    if (time == null) {
      if (required) fail(column);
    } else if (!_isReal(format ?? _timestamp, time)) {
      fail(column);
    }
  }

  int inRange(String column, int length) {
    final index = value<int>(column);
    if (index < 0 || index >= length) fail(column);
    return index;
  }

  /// Nominal integer; kosong hanya boleh di baris terhapus
  void minor(String column) {
    final amount = value<int?>(column);
    if (amount == null) {
      if (!deleted) fail(column);
    } else if (amount.abs() > _maxMinor) {
      fail(column);
    }
  }

  // * 1e999 di JSON terbaca sebagai tak hingga
  void legacy(String column) {
    final amount = value<num?>(column);
    if (amount == null ? !deleted : !amount.isFinite) fail(column);
  }

  void currency(String column) {
    if (!CurrencyCode.values.asNameMap().containsKey(value<String>(column))) {
      fail(column);
    }
  }

  void stamps() {
    time('createdAt', required: true);
    time('updatedAt', required: true);
    time('deletedAt');
  }
}

/// Melempar [FormatException] pada nilai pertama yang tidak sah
void validateBackupV3(BackupV3 backup) {
  Iterable<_Row> rows(String table) sync* {
    for (final values in backup.data[table]!) {
      final row = _Row(table, values);
      row.id('ulid', required: true);
      yield row;
    }
  }

  for (final row in rows('categories')) {
    row.id('parentUlid');
    row.value<String>('name');
    row.inRange('type', CategoryType.values.length);
    row.text('icon');
    row.text('color');
    row.stamps();
  }

  for (final row in rows('assets')) {
    row.value<String>('name');
    row.inRange('type', AssetType.values.length);
    row.legacy('legacyBalance');
    final opening = row.value<int?>('openingBalanceMinor');
    // * Saldo awal adalah selisih, jadi tidak dibatasi seperti nominal
    if (opening == null && !row.deleted) row.fail('openingBalanceMinor');
    row.currency('currency');
    row.text('icon');
    row.stamps();
  }

  for (final row in rows('transactions')) {
    row.id('assetUlid');
    row.id('categoryUlid');
    row.inRange('type', CategoryType.values.length);
    row.legacy('legacyAmount');
    row.minor('amountMinor');
    row.time('transactionDate', required: true);
    row.time('occurredOn', required: true, format: _calendarDay);
    row.value<bool>('isAdjustment');
    row.value<bool?>('incomeConfirmed');
    final item = row.id('recurringItemUlid');
    row.time('scheduledFor', required: item != null, format: _localMinute);
    if (item == null && row.values['scheduledFor'] != null) {
      row.fail('scheduledFor');
    }
    row.text('description');
    row.text('imagePath');
    row.stamps();
  }

  for (final row in rows('budgets')) {
    row.id('categoryUlid');
    row.legacy('legacyAmountLimit');
    row.minor('amountLimitMinor');
    row.currency('currency');
    row.inRange('period', BudgetPeriod.values.length);
    row.time('startDate');
    row.time('endDate');
    row.stamps();
  }

  for (final row in rows('autoGroups')) {
    row.value<String>('name');
    row.text('description');
    final active = row.value<bool>('isActive') && !row.deleted;
    row.value<bool>('isPaused');
    row.value<bool?>('missedPending');
    final invalid = hasInvalidSchedule(
      frequency: row.inRange('frequency', AutoScheduleFrequency.values.length),
      hour: row.value<int>('scheduleHour'),
      minute: row.value<int>('scheduleMinute'),
      dayOfWeek: row.value<int?>('dayOfWeek'),
      dayOfMonth: row.value<int?>('dayOfMonth'),
      monthOfYear: row.value<int?>('monthOfYear'),
      intervalDays: row.value<int>('intervalDays'),
      activeDaysMask: row.value<int>('activeDaysMask'),
    );
    // * Jadwal di luar rentang hanya diterima selama grupnya nonaktif
    if (active && invalid) row.fail('jadwal');
    row.time('startDate', required: true);
    for (final column in [
      'endDate',
      'pauseStartAt',
      'pauseEndAt',
      'nextExecutedAt',
      'lastExecutedAt',
    ]) {
      row.time(column);
    }
    row.time('effectiveFrom', required: true, format: _localMinute);
    row.time('nextScheduledFor', format: _localMinute);
    row.stamps();
  }

  for (final row in rows('autoItems')) {
    row.id('groupUlid');
    row.id('transactionUlid');
    row.id('assetUlid');
    row.id('categoryUlid');
    final type = row.value<int?>('type');
    if (type != null) row.inRange('type', CategoryType.values.length);
    final amount = row.value<int?>('amountMinor');
    if (amount != null && amount.abs() > _maxMinor) row.fail('amountMinor');
    // * Item tanpa isi template sah hanya selama tidak bisa dijalankan
    final active = row.value<bool>('isActive') && !row.deleted;
    if ((type == null) != (amount == null) || active && type == null) {
      row.fail('type');
    }
    row.value<int>('sortOrder');
    row.text('description');
    row.stamps();
  }

  for (final row in rows('autoLogs')) {
    row.id('groupUlid');
    row.time('scheduledAt', required: true);
    row.time('executedAt', required: true);
    row.inRange('status', AutoTransactionLogStatus.values.length);
    row.value<int>('successCount');
    row.value<int>('failureCount');
    row.text('errorMessage');
    row.time('createdAt', required: true);
    row.time('updatedAt', required: true);
  }
}
