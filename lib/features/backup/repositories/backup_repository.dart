import 'package:fpdart/fpdart.dart';
import 'package:ikuyo_finance/core/wrapper/failure.dart';
import 'package:ikuyo_finance/core/wrapper/success.dart';
import 'package:ikuyo_finance/features/backup/models/backup_content.dart';
import 'package:ikuyo_finance/features/backup/models/backup_v3.dart';

abstract class BackupRepository {
  /// Export semua data ke format 3.0.0
  TaskEither<Failure, Success<BackupV3>> exportData();

  /// Import backup 3.0.0 atau format lama (replace existing). Format lama
  /// yang desimalnya perlu dibulatkan butuh [roundingApproved]
  TaskEither<Failure, Success<void>> importData(
    BackupContent backup, {
    bool roundingApproved,
  });

  /// Get summary of current data count
  TaskEither<Failure, Success<Map<String, int>>> getDataSummary();
}
