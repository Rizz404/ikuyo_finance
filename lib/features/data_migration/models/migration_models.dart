import 'dart:io';

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';

/// Titik-titik migrasi, untuk menghentikan atau mengamatinya di test
enum MigrationStep {
  locked,
  copying,
  copied,
  opened,
  chosen,
  converting,
  converted,
  verified,
  committed,
  done,
}

enum MigrationFailure {
  busy,
  currencyNotChosen,
  roundingDeclined,
  idCollision,
  amountNotConvertible,
  verificationFailed,
}

/// Migrasi tidak dijalankan; data tetap seperti semula.
/// ! [toString] tidak boleh memuat nama, deskripsi, atau nominal (masuk log)
class MigrationException implements Exception {
  final MigrationFailure reason;

  /// Data penyebabnya, untuk ditampilkan ke pengguna. `source`-nya berasal
  /// dari database yang sudah ditutup: jangan akses relasinya
  final List<DataIssue> rows;

  /// Pembulatan yang belum disetujui
  final List<RoundingItem> rounding;

  /// Pemeriksaan yang gagal, hanya berisi ID
  final String? detail;

  const MigrationException(
    this.reason, {
    this.rows = const [],
    this.rounding = const [],
    this.detail,
  });

  @override
  String toString() =>
      'MigrationException(${reason.name}, ${rows.length} data'
      '${detail == null ? '' : ', $detail'})';
}

/// Nominal dengan desimal berlebih: [value] disimpan sebagai [minor].
/// [ulid] adalah ID sebelum dijadikan huruf besar
class RoundingItem {
  final DataEntity entity;
  final String ulid;
  final String label;
  final double value;
  final int minor;

  const RoundingItem({
    required this.entity,
    required this.ulid,
    required this.label,
    required this.value,
    required this.minor,
  });
}

/// Bahan layar konfirmasi mata uang
class MigrationPreview {
  /// Null berarti pengguna harus memilih sendiri
  final CurrencyCode? preselected;
  final bool warnFractional;
  final List<(String, double)> balanceSamples;
  final List<(String, double)> amountSamples;

  const MigrationPreview({
    required this.preselected,
    required this.warnFractional,
    required this.balanceSamples,
    required this.amountSamples,
  });
}

/// Hasil pemeriksaan untuk mata uang yang dipilih
class MigrationCheck {
  /// Yang membuat migrasi tidak bisa dijalankan
  final List<DataIssue> blockers;
  final List<RoundingItem> rounding;

  /// Per ID aset: selisih pembulatan yang pindah ke saldo awal, dalam satuan
  /// terkecil
  final Map<String, double> openingShift;

  /// Per ID aset
  final Map<String, String> assetNames;

  const MigrationCheck({
    required this.blockers,
    required this.rounding,
    required this.openingShift,
    this.assetNames = const {},
  });
}

class MigrationReport {
  final CurrencyCode currency;

  /// Per ID aset
  final Map<String, int> openingBalances;
  final Map<String, String> assetNames;
  final List<RoundingItem> rounding;

  /// Data yang perlu diperbaiki. Database-nya sudah ditutup: jangan akses
  /// relasi `source`; periksa ulang di database yang terbuka
  final List<DataIssue> issues;

  /// Salinan database sebelum migrasi
  final File copy;

  const MigrationReport({
    required this.currency,
    required this.openingBalances,
    this.assetNames = const {},
    required this.rounding,
    required this.issues,
    required this.copy,
  });
}
