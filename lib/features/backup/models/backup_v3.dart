import 'dart:convert';

import 'package:ikuyo_finance/core/currency/models/currency.dart';

/// Backup format 3.0.0: nominal integer, termasuk data tanpa relasi dan data
/// terhapus (dengan `deletedAt`).
/// * Semua daftar berada di bawah `data` dan nama kolom nominalnya baru, jadi
/// * aplikasi lama gagal membacanya, bukan salah menafsirkan 1500 sen
class BackupV3 {
  static const version = '3.0.0';

  static const tables = [
    'categories',
    'assets',
    'transactions',
    'budgets',
    'autoGroups',
    'autoItems',
    'autoLogs',
  ];

  final DateTime createdAt;

  /// Mata uang utama (penanda database)
  final CurrencyCode currency;

  /// Mata uang sebelum migrasi, untuk transaksi tanpa aset
  final CurrencyCode? legacyCurrency;

  final Map<String, List<Map<String, dynamic>>> data;

  const BackupV3({
    required this.createdAt,
    required this.currency,
    this.legacyCurrency,
    required this.data,
  });

  Map<String, dynamic> toJson() => {
    'version': version,
    'createdAt': createdAt.toIso8601String(),
    'appName': 'Ikuyo Finance',
    'mainCurrency': currency.name,
    'legacyCurrency': legacyCurrency?.name,
    'data': data,
  };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory BackupV3.fromJsonString(String text) {
    final json = jsonDecode(text) as Map<String, dynamic>;
    if (json['version'] != version) {
      throw FormatException('versi backup tidak didukung: ${json['version']}');
    }
    final data = json['data'] as Map<String, dynamic>;
    final legacy = json['legacyCurrency'] as String?;
    return BackupV3(
      createdAt: DateTime.parse(json['createdAt'] as String),
      currency: CurrencyCode.values.byName(json['mainCurrency'] as String),
      legacyCurrency: legacy == null
          ? null
          : CurrencyCode.values.byName(legacy),
      data: {
        for (final table in tables)
          table: (data[table] as List).cast<Map<String, dynamic>>(),
      },
    );
  }
}
