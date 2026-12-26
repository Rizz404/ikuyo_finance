// Dijalankan sebagai proses tersendiri oleh migration_interruption_test.dart,
// lalu dimatikan paksa di tengah migrasi. Namanya sengaja tidak berakhiran
// _test agar tidak ikut jalan sendiri.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_restore.dart';

import 'migration_harness.dart';
import 'test_logger.dart';

void main() {
  test('migrasi yang akan dimatikan', () async {
    bootstrapTestLogger();
    final env = Platform.environment;
    final root = env['IKUYO_KILL_ROOT']!;
    final copy = env['IKUYO_KILL_COPY'];
    if (copy != null) {
      final install = Install.at(Directory(root));
      await restoreDatabase(
        database: install.database,
        copies: install.copies,
        copy: File(copy),
        onStep: (step) {
          if (step.name != env['IKUYO_KILL_AT']) return;
          File('$root/child.pid').writeAsStringSync('$pid', flush: true);
          Process.killPid(pid, ProcessSignal.sigkill);
          sleep(const Duration(seconds: 30));
        },
      );
      return;
    }
    final at = MigrationStep.values.byName(env['IKUYO_KILL_AT']!);
    final killItself = env['IKUYO_KILL_SELF'] == 'true';
    var signalled = false;

    await Install.at(Directory(root)).migrate(
      currency: CurrencyCode.values.byName(env['IKUYO_KILL_CURRENCY']!),
      onStep: (step) {
        if (step != at || signalled) return;
        signalled = true;
        File('$root/child.pid').writeAsStringSync('$pid', flush: true);
        if (killItself) {
          Process.killPid(pid, ProcessSignal.sigkill);
          sleep(const Duration(seconds: 30));
        }
      },
    );
  });
}
