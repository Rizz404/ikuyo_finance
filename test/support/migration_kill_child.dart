// Dijalankan sebagai proses tersendiri oleh migration_interruption_test.dart,
// lalu dimatikan paksa di tengah migrasi. Namanya sengaja tidak berakhiran
// _test agar tidak ikut jalan sendiri.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';

import 'migration_harness.dart';
import 'test_logger.dart';

void main() {
  test('migrasi yang akan dimatikan', () async {
    bootstrapTestLogger();
    final env = Platform.environment;
    final root = env['IKUYO_KILL_ROOT']!;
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
