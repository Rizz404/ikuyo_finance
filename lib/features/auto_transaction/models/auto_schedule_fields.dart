import 'package:ikuyo_finance/features/auto_transaction/models/auto_schedule_frequency.dart';

/// Apakah jadwal memakai nilai di luar rentang. Hanya kolom yang dipakai
/// frekuensinya yang diperiksa: formulir bisa menyisakan nilai di kolom lain.
/// Interval di atas 365 tidak dihitung karena scheduler memperlakukannya 365.
bool hasInvalidSchedule({
  required int frequency,
  required int hour,
  required int minute,
  required int? dayOfWeek,
  required int? dayOfMonth,
  required int? monthOfYear,
  required int intervalDays,
  required int activeDaysMask,
}) {
  bool outside(int? value, int min, int max) =>
      value != null && (value < min || value > max);

  if (frequency < 0 || frequency >= AutoScheduleFrequency.values.length) {
    return true;
  }
  if (outside(hour, 0, 23) || outside(minute, 0, 59)) return true;
  return switch (AutoScheduleFrequency.values[frequency]) {
    AutoScheduleFrequency.daily => outside(activeDaysMask, 0, 127),
    AutoScheduleFrequency.everyNDays => intervalDays < 1,
    AutoScheduleFrequency.weekly => outside(dayOfWeek, 1, 7),
    AutoScheduleFrequency.monthly => outside(dayOfMonth, 1, 31),
    AutoScheduleFrequency.yearly =>
      outside(dayOfMonth, 1, 31) || outside(monthOfYear, 1, 12),
  };
}
