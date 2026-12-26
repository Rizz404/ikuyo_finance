// Alur layar migrasi. Mesinnya diganti; mesin asli diuji di data_migration_test.
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/translations.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/theme/cubit/theme_cubit.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/screens/database_copies_screen.dart';
import 'package:ikuyo_finance/features/data_migration/screens/migration_screen.dart';
import 'package:ikuyo_finance/features/data_migration/screens/restore_screen.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_restore.dart';
import 'package:ikuyo_finance/features/data_migration/widgets/migration_app.dart';
import 'package:ikuyo_finance/features/data_migration/widgets/share_copy.dart';
import 'package:ikuyo_finance/features/security/cubit/security_cubit.dart';
import 'package:ikuyo_finance/features/security/models/security_settings.dart';
import 'package:ikuyo_finance/features/security/services/biometric_service.dart';
import 'package:ikuyo_finance/features/security/services/security_storage_service.dart';
import 'package:ikuyo_finance/main.dart' show AppSecurityWrapper;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/test_logger.dart';

class _Storage extends Mock implements SecurityStorageService {}

class _Biometric extends Mock implements BiometricService {}

const _preview = MigrationPreview(
  preselected: CurrencyCode.idr,
  warnFractional: false,
  balanceSamples: [('Dompet', 150000)],
  amountSamples: [('Kopi', 25000)],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory copies;
  late List<String> shared;

  setUpAll(bootstrapTestLogger);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    rootBundle.clear();
    copies = Directory.systemTemp.createTempSync('ikuyo_copies_');
    shared = [];
    shareFile = (file) async => shared.add(file.path);
  });
  tearDown(() => copies.deleteSync(recursive: true));

  Future<void> pump(WidgetTester tester, Widget home) async {
    final storage = _Storage();
    final biometric = _Biometric();
    // * Seperti di perangkat: baru terbaca setelah beberapa frame, sehingga
    // * layar kunci sempat terpasang
    when(storage.load).thenAnswer(
      (_) => Future.delayed(
        const Duration(milliseconds: 150),
        () => const SecuritySettings(),
      ),
    );
    when(() => storage.lockEnabledHint).thenReturn(null);
    when(() => biometric.isAvailable).thenAnswer((_) async => false);
    when(() => biometric.isDeviceSupported).thenAnswer((_) async => false);
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en', 'US')],
        path: 'assets/translations',
        assetLoader: const TestTranslations(),
        fallbackLocale: const Locale('en', 'US'),
        child: MigrationApp(
          theme: ThemeCubit(prefs),
          security: SecurityCubit(storage, biometric),
          lock: (context, child) =>
              AppSecurityWrapper(runScheduler: false, child: child!),
          home: home,
        ),
      ),
    );
    // * Layar "memperbarui" berputar terus, jadi tidak bisa pumpAndSettle
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  File addCopy() =>
      File('${copies.path}/sebelum-migrasi-20260101-000000.mdb')
        ..writeAsStringSync('x');

  testWidgets('dibatalkan: alasan, coba lagi, dan bagikan salinan', (
    tester,
  ) async {
    addCopy();
    var runs = 0;
    var opened = false;
    await pump(
      tester,
      MigrationScreen(
        copies: copies,
        preferredCurrency: null,
        onDone: () async => opened = true,
        run:
            ({
              required preferredCurrency,
              required chooseCurrency,
              required approveRounding,
            }) async {
              runs++;
              if (await chooseCurrency(_preview) == null) {
                throw const MigrationException(
                  MigrationFailure.currencyNotChosen,
                );
              }
              return null;
            },
      ),
    );

    expect(find.text('Dompet'), findsOneWidget);
    expect(find.textContaining('150.000'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('No currency was picked.'), findsOneWidget);
    expect(opened, isFalse);

    await tester.tap(find.byKey(const Key('migration_share')));
    await tester.pumpAndSettle();
    expect(find.text('The file is not encrypted'), findsOneWidget);
    expect(shared, isEmpty);
    await tester.tap(find.byKey(const Key('share_copy_confirm')));
    await tester.pumpAndSettle();
    expect(shared, hasLength(1));

    await tester.tap(find.byKey(const Key('migration_retry')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(runs, 2);
    await tester.tap(find.byKey(const Key('migration_continue')));
    // * Di aplikasi layar ini diganti oleh onDone; di sini tetap berputar
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(opened, isTrue);
  });

  testWidgets('tanpa pilihan awal: tombol lanjut mati dan ada peringatan', (
    tester,
  ) async {
    await pump(
      tester,
      MigrationScreen(
        copies: copies,
        preferredCurrency: null,
        onDone: () async {},
        run:
            ({
              required preferredCurrency,
              required chooseCurrency,
              required approveRounding,
            }) async {
              await chooseCurrency(
                const MigrationPreview(
                  preselected: null,
                  warnFractional: true,
                  balanceSamples: [('Dompet', 10.5)],
                  amountSamples: [],
                ),
              );
              return null;
            },
      ),
    );

    FilledButton next() => tester.widget<FilledButton>(
      find.byKey(const Key('migration_continue')),
    );
    expect(find.byKey(const Key('currency_warning')), findsOneWidget);
    expect(next().onPressed, isNull);

    await tester.tap(find.byKey(const Key('migration_currency')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('USD (\$)').last);
    await tester.pumpAndSettle();

    expect(next().onPressed, isNotNull);
  });

  testWidgets('pembulatan ditampilkan, lalu laporan sebelum dibuka', (
    tester,
  ) async {
    final copy = addCopy();
    var opened = false;
    var approved = false;
    final restored = <String>[];
    await pump(
      tester,
      MigrationScreen(
        copies: copies,
        preferredCurrency: null,
        onDone: () async => opened = true,
        onRestore: (file) async => restored.add(file.path),
        run:
            ({
              required preferredCurrency,
              required chooseCurrency,
              required approveRounding,
            }) async {
              final currency = await chooseCurrency(_preview);
              const item = RoundingItem(
                entity: DataEntity.transaction,
                ulid: 'T',
                label: 'Parkir',
                value: 1500.5,
                minor: 1501,
              );
              approved = await approveRounding(
                const MigrationCheck(
                  blockers: [],
                  rounding: [item],
                  openingShift: {'A': 0.5},
                  assetNames: {'A': 'Dompet'},
                ),
              );
              return MigrationReport(
                currency: currency!,
                openingBalances: const {'A': 150000},
                assetNames: const {'A': 'Dompet'},
                rounding: const [item],
                issues: const [],
                copy: copy,
              );
            },
      ),
    );

    await tester.tap(find.byKey(const Key('migration_continue')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Transaction: Parkir'), findsOneWidget);
    expect(find.textContaining('opening balance absorbs'), findsOneWidget);
    await tester.tap(find.byKey(const Key('rounding_approve')));
    await tester.pumpAndSettle();

    expect(approved, isTrue);
    expect(find.text('Data updated'), findsOneWidget);
    expect(find.textContaining('150.000'), findsOneWidget);
    expect(opened, isFalse);

    await tester.tap(find.byKey(const Key('migration_restore')));
    await tester.pumpAndSettle();
    expect(find.textContaining('are removed from the app'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(restored, isEmpty);
    await tester.tap(find.byKey(const Key('migration_restore')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('restore_confirm')));
    await tester.pumpAndSettle();
    expect(restored, [copy.path]);

    await tester.tap(find.byKey(const Key('migration_open')));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
  });

  testWidgets('salinan dipulihkan setelah dikonfirmasi', (tester) async {
    final copy = addCopy();
    final restored = <String>[];
    await pump(
      tester,
      DatabaseCopiesScreen(
        directory: () async => copies,
        onRestore: (file) async => restored.add(file.path),
      ),
    );

    expect(find.textContaining('Before the update'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.restore));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('restore_confirm')));
    await tester.pumpAndSettle();

    // * Pemisah path dari listSync berbeda di Windows
    expect(restored.map((p) => File(p).uri.pathSegments.last), [
      copy.uri.pathSegments.last,
    ]);
  });

  testWidgets('layar pemulihan lanjut sendiri kalau berhasil', (tester) async {
    var done = 0;
    await pump(
      tester,
      RestoreScreen(run: () async {}, onDone: () async => done++),
    );

    expect(done, 1);
  });

  testWidgets('layar pemulihan yang gagal menjelaskan sebabnya', (
    tester,
  ) async {
    var done = 0;
    await pump(
      tester,
      RestoreScreen(
        run: () async =>
            throw const RestoreException(RestoreFailure.unreadable),
        onDone: () async => done++,
      ),
    );

    expect(find.textContaining('cannot be read'), findsOneWidget);
    expect(done, 0);
    await tester.tap(find.byKey(const Key('restore_continue')));
    await tester.pumpAndSettle();
    expect(done, 1);
  });

  testWidgets('gagal dibuka lagi: dijelaskan dan bisa dicoba lagi', (
    tester,
  ) async {
    var tries = 0;
    await pump(
      tester,
      RestoreScreen(
        run: () async {},
        onDone: () async {
          if (++tries < 3) throw StateError('gagal');
        },
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('could not be opened'), findsOneWidget);
    for (var i = 2; i <= 3; i++) {
      await tester.tap(find.byKey(const Key('restore_continue')));
      await tester.pumpAndSettle();
      expect(tries, i);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('total ukuran semua salinan ditampilkan', (tester) async {
    addCopy().writeAsBytesSync(List.filled(1536 * 1024, 0));
    File(
      '${copies.path}/sebelum-pulihkan-0001-20260101-000000.mdb',
    ).writeAsBytesSync(List.filled(512 * 1024, 0));
    await pump(tester, DatabaseCopiesScreen(directory: () async => copies));

    expect(find.text('Total size: 2.0\u00A0MB'), findsOneWidget);
    expect(find.textContaining('1.5\u00A0MB'), findsOneWidget);
    expect(find.textContaining('512\u00A0KB'), findsOneWidget);
  });

  testWidgets('salinan bisa dihapus hanya setelah dikonfirmasi', (
    tester,
  ) async {
    final copy = addCopy();
    await pump(tester, DatabaseCopiesScreen(directory: () async => copies));

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(copy.existsSync(), isTrue);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_copy_confirm')));
    await tester.pumpAndSettle();
    expect(copy.existsSync(), isFalse);
    expect(find.text('No copies'), findsOneWidget);
  });
}
