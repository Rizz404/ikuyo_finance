import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/features/backup/models/backup_data.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';

/// Nominal backup lama yang desimalnya akan dibulatkan saat diimpor, untuk
/// ditampilkan sebelum pengguna menyetujui
List<RoundingItem> roundingInBackup(BackupData data, CurrencyCode currency) {
  final digits = Currency.currencies[currency]!.decimalDigits;
  final items = <RoundingItem>[];
  void check(DataEntity entity, String ulid, String label, double value) {
    if (!hasExcessDecimals(value, digits)) return;
    items.add(
      RoundingItem(
        entity: entity,
        ulid: ulid,
        label: label,
        value: value,
        minor: amountToMinor(value, digits),
      ),
    );
  }

  final categories = {for (final c in data.categories) c.ulid: c.name};
  for (final a in data.assets) {
    check(DataEntity.asset, a.ulid, a.name, a.balance);
  }
  for (final t in data.transactions) {
    check(DataEntity.transaction, t.ulid, t.description ?? '', t.amount);
  }
  for (final b in data.budgets) {
    check(
      DataEntity.budget,
      b.ulid,
      categories[b.categoryUlid] ?? '',
      b.amountLimit,
    );
  }
  return items;
}
