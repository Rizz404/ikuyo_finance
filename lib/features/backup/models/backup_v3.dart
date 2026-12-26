import 'dart:convert';

import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/features/backup/models/backup_content.dart';

/// Backup format 3.0.0: nominal integer, termasuk data tanpa relasi dan data
/// terhapus (dengan `deletedAt`).
/// * Semua daftar berada di bawah `data` dan nama kolom nominalnya baru, jadi
/// * aplikasi lama gagal membacanya, bukan salah menafsirkan 1500 sen
class BackupV3 implements BackupContent {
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

  // * Tanpa indentasi: batas ukuran file dihitung dari teks ini
  @override
  String toJsonString() => jsonEncode(toJson());

  @override
  int count(String table) =>
      data[table]?.where((row) => row['deletedAt'] == null).length ?? 0;

  @override
  int get totalItems => tables.fold(0, (sum, table) => sum + count(table));

  factory BackupV3.fromJsonString(String text) =>
      BackupV3.fromJson(jsonDecode(text) as Map<String, dynamic>);

  factory BackupV3.fromJson(Map<String, dynamic> json) {
    if (json['version'] != version) {
      throw FormatException('versi backup tidak didukung: ${json['version']}');
    }
    final data = json['data'];
    CurrencyCode currency(Object? name) =>
        CurrencyCode.values.asNameMap()[name] ??
        (throw FormatException('mata uang tidak dikenal: $name'));
    List<Map<String, dynamic>> rows(String table) {
      final list = data is Map ? data[table] : null;
      if (list is! List || list.any((e) => e is! Map<String, dynamic>)) {
        throw FormatException('tabel backup tidak valid: $table');
      }
      return list.cast<Map<String, dynamic>>();
    }

    // ! Boleh null, tetapi ekspor selalu menulis kuncinya; tanpa itu transaksi
    // ! tanpa aset akan terbaca dalam mata uang utama
    if (!json.containsKey('legacyCurrency')) {
      throw const FormatException('legacyCurrency tidak ada');
    }
    final legacy = json['legacyCurrency'];
    return BackupV3(
      createdAt: DateTime.parse(json['createdAt'] as String),
      currency: currency(json['mainCurrency']),
      legacyCurrency: legacy == null ? null : currency(legacy),
      data: {for (final table in tables) table: rows(table)},
    );
  }
}
