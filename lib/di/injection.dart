import 'package:ikuyo_finance/di/blocs.dart';
import 'package:ikuyo_finance/di/commons.dart';
import 'package:ikuyo_finance/di/repositories.dart';
import 'package:ikuyo_finance/di/router.dart';

export 'package:ikuyo_finance/di/service_locator.dart';

// * Yang butuh database; setupCommons() dan migrasi harus sudah selesai
Future<void> setupDependencies() async {
  setupDatabase();

  // * Seed database only on first install
  await seedDatabaseIfNeeded();

  // * Setup currency (depends on ObjectBox)
  await setupCurrency();

  // * Setup repositories (depends on supabase client)
  setupRepositories();

  // * Setup blocs (depends on repositories)
  setupBlocs();

  // * Setup auto transaction services (notification + workmanager)
  await setupAutoTransactionServices();

  // * Setup router (depends on supabase auth)
  setupRouter();
}
