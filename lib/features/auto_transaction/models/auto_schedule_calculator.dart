import 'package:ikuyo_finance/core/utils/local_time.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_fields.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_frequency.dart';
import 'package:ikuyo_finance/features/auto_transaction/models/auto_transaction_group.dart';

/// * Pure date-math utility — no Flutter, no ObjectBox, no side effects
class AutoScheduleCalculator {
  const AutoScheduleCalculator._();

  /// * Hitung jadwal berikutnya dari [from]
  static DateTime calculateNext(AutoTransactionGroup group, DateTime from) {
    final h = group.scheduleHour;
    final m = group.scheduleMinute;

    switch (group.scheduleFrequency) {
      case AutoScheduleFrequency.daily:
        // * Bit hari di luar 0-6 diabaikan; mask tanpa hari valid = setiap hari
        final mask = group.activeDaysMask & 0x7F;
        var offset = 1;
        if (mask != 0) {
          // * Maju per hari kalender (bukan Duration 24 jam) agar aman DST
          while (!_isDayActive(
            DateTime(from.year, from.month, from.day + offset).weekday,
            mask,
          )) {
            offset++;
          }
        }
        return DateTime(from.year, from.month, from.day + offset, h, m);

      case AutoScheduleFrequency.everyNDays:
        final interval = group.intervalDays.clamp(1, 365);
        return DateTime(from.year, from.month, from.day + interval, h, m);

      case AutoScheduleFrequency.weekly:
        return DateTime(from.year, from.month, from.day + 7, h, m);

      case AutoScheduleFrequency.monthly:
        final targetDay = group.dayOfMonth ?? group.startDate.day;
        return _addMonths(from.year, from.month, 1, targetDay, h, m);

      case AutoScheduleFrequency.yearly:
        final targetMonth = group.monthOfYear ?? group.startDate.month;
        final targetDay = group.dayOfMonth ?? group.startDate.day;
        return _clampDate(from.year + 1, targetMonth, targetDay, h, m);
    }
  }

  /// * Hitung jadwal pertama saat grup dibuat
  static DateTime calculateFirst(AutoTransactionGroup group) {
    final now = DateTime.now();
    final ref = group.startDate.isAfter(now) ? group.startDate : now;
    final h = group.scheduleHour;
    final m = group.scheduleMinute;
    DateTime candidate;

    switch (group.scheduleFrequency) {
      case AutoScheduleFrequency.daily:
        if (group.activeDaysMask & 0x7F != 0) {
          // * Cari hari aktif pertama mulai dari ref (inklusif)
          candidate = calculateNext(
            group,
            DateTime(ref.year, ref.month, ref.day - 1, h, m),
          );
        } else {
          candidate = DateTime(ref.year, ref.month, ref.day, h, m);
        }

      case AutoScheduleFrequency.everyNDays:
        candidate = DateTime(ref.year, ref.month, ref.day, h, m);

      case AutoScheduleFrequency.weekly:
        final targetDow = group.dayOfWeek ?? 1;
        final daysUntil = (targetDow - ref.weekday + 7) % 7;
        candidate = DateTime(ref.year, ref.month, ref.day + daysUntil, h, m);

      case AutoScheduleFrequency.monthly:
        final targetDay = group.dayOfMonth ?? group.startDate.day;
        candidate = _clampDate(ref.year, ref.month, targetDay, h, m);

      case AutoScheduleFrequency.yearly:
        final targetMonth = group.monthOfYear ?? group.startDate.month;
        final targetDay = group.dayOfMonth ?? group.startDate.day;
        candidate = _clampDate(ref.year, targetMonth, targetDay, h, m);
    }

    // * Jika kandidat sudah lewat atau sebelum hari startDate, maju satu periode
    final startDay = DateTime(
      group.startDate.year,
      group.startDate.month,
      group.startDate.day,
    );
    while (!candidate.isAfter(now) || candidate.isBefore(startDay)) {
      candidate = calculateNext(group, candidate);
    }

    return candidate;
  }

  /// Jadwal terdekat dari penunjuk [at]. Penunjuk disimpan sebagai saat
  /// absolut, jadi setelah zona waktu atau jam berubah tampilan lokalnya
  /// bergeser, sedangkan jadwalnya adalah tanggal dan jam lokal
  static DateTime slotNear(AutoTransactionGroup group, DateTime at) {
    DateTime onDay(int offset) => DateTime(
      at.year,
      at.month,
      at.day + offset,
      group.scheduleHour,
      group.scheduleMinute,
    );

    DateTime? best;
    for (var offset = -3; offset <= 3; offset++) {
      final slot = onDay(offset);
      if (!_isScheduleDay(group, slot)) continue;
      if (best == null ||
          slot.difference(at).abs() < best.difference(at).abs()) {
        best = slot;
      }
    }
    return best ?? onDay(0);
  }

  /// Jadwal berikutnya yang belum ditangani
  static DateTime? pointer(AutoTransactionGroup group) {
    final next = group.nextExecutedAt;
    if (next == null) return null;
    final saved = group.nextScheduledFor;
    return saved == null ? slotNear(group, next) : DateTime.parse(saved);
  }

  /// `scheduledFor` untuk jadwal pada hari [slot]: jam dari grup, bukan dari
  /// [slot] yang bisa bergeser oleh DST
  static String scheduledFor(AutoTransactionGroup group, DateTime slot) =>
      localMinute(
        DateTime.utc(
          slot.year,
          slot.month,
          slot.day,
          group.scheduleHour,
          group.scheduleMinute,
        ),
      );

  /// Batas berlaku untuk data lama: semua jadwal sebelum yang ditunjuk sudah
  /// ditangani versi lama. Jadwal yang tidak valid tidak bisa dihitung
  static String legacyEffectiveFrom(AutoTransactionGroup group) =>
      legacyScheduledFor(group) ?? localMinute(group.createdAt);

  static String? legacyScheduledFor(AutoTransactionGroup group) {
    final next = group.nextExecutedAt;
    if (next == null) return null;
    final invalid = hasInvalidSchedule(
      frequency: group.frequency,
      hour: group.scheduleHour,
      minute: group.scheduleMinute,
      dayOfWeek: group.dayOfWeek,
      dayOfMonth: group.dayOfMonth,
      monthOfYear: group.monthOfYear,
      intervalDays: group.intervalDays,
      activeDaysMask: group.activeDaysMask,
    );
    return invalid
        ? localMinute(next)
        : scheduledFor(group, slotNear(group, next));
  }

  static bool _isScheduleDay(AutoTransactionGroup group, DateTime day) {
    bool onDate(int target) =>
        day.day == _clampDate(day.year, day.month, target, 0, 0).day;

    switch (group.scheduleFrequency) {
      case AutoScheduleFrequency.daily:
        final mask = group.activeDaysMask & 0x7F;
        return mask == 0 || _isDayActive(day.weekday, mask);
      case AutoScheduleFrequency.everyNDays:
        return true;
      case AutoScheduleFrequency.weekly:
        return day.weekday == (group.dayOfWeek ?? 1);
      case AutoScheduleFrequency.monthly:
        return onDate(group.dayOfMonth ?? group.startDate.day);
      case AutoScheduleFrequency.yearly:
        return day.month == (group.monthOfYear ?? group.startDate.month) &&
            onDate(group.dayOfMonth ?? group.startDate.day);
    }
  }

  // * weekday: 1=Senin, 7=Minggu (Dart convention)
  // * mask:    bit 0 = Senin, bit 6 = Minggu
  static bool _isDayActive(int weekday, int mask) =>
      (mask >> (weekday - 1)) & 1 == 1;

  static DateTime _addMonths(
    int year,
    int month,
    int months,
    int day,
    int h,
    int m,
  ) {
    int newMonth = month + months;
    int newYear = year;
    while (newMonth > 12) {
      newMonth -= 12;
      newYear++;
    }
    return _clampDate(newYear, newMonth, day, h, m);
  }

  static DateTime _clampDate(int year, int month, int day, int h, int m) {
    // * DateTime(y, m+1, 0) → hari terakhir bulan m
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, day.clamp(1, lastDay), h, m);
  }
}
