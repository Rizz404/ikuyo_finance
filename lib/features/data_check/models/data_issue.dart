enum DataIssueKind {
  amountNotConvertible,
  amountNotPositive,
  amountExcessDecimals,
  amountOverLimit,
  missingAsset,
  missingCategory,
  missingParent,
  kindMismatch,
  uncategorizedIncome,
  descriptionTooLong,
  nameTooLong,
  nameEmpty,
  budgetOnIncomeCategory,
  customWithoutDates,
  endBeforeStart,
  categoryTooDeep,
  kindDiffersFromParent,
  colorInvalid,
  intervalTooLong,
  templateMissing,
  scheduleInvalid,
  idInvalid,
  idCollision,
}

enum DataEntity {
  asset,
  category,
  transaction,
  budget,
  autoGroup,
  autoItem,
  autoLog,
}

class DataIssue {
  final DataIssueKind kind;
  final DataEntity entity;
  final String ulid;

  /// Nama atau deskripsi data, untuk dikenali pengguna
  final String label;

  /// Nilai yang bermasalah, kalau ada
  final String? value;

  /// Objek ObjectBox-nya, untuk membuka layar perbaikan
  final Object source;

  const DataIssue({
    required this.kind,
    required this.entity,
    required this.ulid,
    required this.label,
    required this.source,
    this.value,
  });
}

/// Hasil pemeriksaan. [issues] perlu dilihat pengguna; angka lainnya hanya
/// keterangan yang ditangani migrasi tanpa campur tangan pengguna.
class InspectionReport {
  final List<DataIssue> issues;
  final int lowercaseTransactionIds;
  final int fractionalTransactionAmounts;
  final int transactionsWithoutCategory;
  final int transactionsWithoutDate;
  final int localFileIcons;

  const InspectionReport({
    required this.issues,
    this.lowercaseTransactionIds = 0,
    this.fractionalTransactionAmounts = 0,
    this.transactionsWithoutCategory = 0,
    this.transactionsWithoutDate = 0,
    this.localFileIcons = 0,
  });

  int count(DataIssueKind kind, DataEntity entity) =>
      issues.where((i) => i.kind == kind && i.entity == entity).length;
}
