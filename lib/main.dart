import 'dart:async';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:go_router/go_router.dart';
import 'package:ikuyo_finance/core/currency/cubit/currency_cubit.dart';
import 'package:ikuyo_finance/core/locale/cubit/locale_cubit.dart';
import 'package:ikuyo_finance/core/router/app_routes.dart';
import 'package:ikuyo_finance/core/theme/cubit/theme_cubit.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/storage/objectbox_storage.dart';
import 'package:ikuyo_finance/core/storage/storage_keys.dart';
import 'package:ikuyo_finance/di/commons.dart';
import 'package:ikuyo_finance/di/injection.dart';
import 'package:ikuyo_finance/features/data_migration/screens/migration_screen.dart';
import 'package:ikuyo_finance/features/data_migration/screens/missed_schedules_screen.dart';
import 'package:ikuyo_finance/features/data_migration/screens/restore_screen.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_gate.dart';
import 'package:ikuyo_finance/features/data_migration/services/data_migration.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_copy.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_restore.dart';
import 'package:ikuyo_finance/features/data_migration/widgets/migration_app.dart';
import 'package:ikuyo_finance/features/auth/bloc/auth_bloc.dart';
import 'package:ikuyo_finance/features/auto_transaction/bloc/auto_transaction_bloc.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_notification_service.dart';
import 'package:ikuyo_finance/features/auto_transaction/services/auto_transaction_scheduler.dart';
import 'package:ikuyo_finance/features/backup/bloc/backup_bloc.dart';
import 'package:ikuyo_finance/features/budget/bloc/budget_bloc.dart';
import 'package:ikuyo_finance/features/category/bloc/category_bloc.dart';
import 'package:ikuyo_finance/features/export/bloc/export_bloc.dart';
import 'package:ikuyo_finance/features/security/cubit/security_cubit.dart';
import 'package:ikuyo_finance/features/security/widgets/security_overlay.dart';
import 'package:ikuyo_finance/features/statistic/bloc/statistic_bloc.dart';
import 'package:ikuyo_finance/features/transaction/bloc/transaction_bloc.dart';
import 'package:ikuyo_finance/features/asset/bloc/asset_bloc.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Registrasi yang bergantung pada database; dibuang sebelum pemulihan
const _dataScope = 'data';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');
  await EasyLocalization.ensureInitialized();
  await initializeDateFormatting();
  // * Belum membuka database: data lama tidak boleh disentuh kode baru
  await setupCommons();
  getIt.registerSingleton<RestoreCopy>(_restore);

  await _start();
}

Future<Directory> _databaseDirectory() async =>
    Directory(await ObjectBoxStorage.defaultDirectory());

/// Gerbang awal: aplikasi penuh hanya untuk data berformat baru
Future<void> _start() async {
  final migration = DataMigration(
    database: await _databaseDirectory(),
    copies: await databaseCopiesDirectory(),
  );
  final prefs = getIt<SharedPreferences>();

  if (await isDataReady(migration.database) ||
      await prepareNewInstall(
        migration,
        prefs.getString(StorageKeys.currency),
      )) {
    await _launch();
  } else {
    final preferred = await preferenceBeforeMigration(prefs);
    _showGate(
      MigrationScreen(
        run: migration.run,
        copies: migration.copies,
        preferredCurrency: preferred,
        onDone: _launch,
        onRestore: _restore,
      ),
    );
  }
}

Widget _localized(Widget child) => EasyLocalization(
  supportedLocales: LocaleCubit.supportedLocales,
  path: 'assets/translations',
  fallbackLocale: const Locale('en', 'US'),
  child: child,
);

/// Layar migrasi dan pemulihan: tanpa router, bloc, dan database
void _showGate(Widget home) {
  runApp(
    _localized(
      MigrationApp(
        // * Aplikasi baru, bukan pembaruan: halaman lama tidak boleh tersisa
        key: UniqueKey(),
        theme: getIt<ThemeCubit>(),
        security: getIt<SecurityCubit>(),
        lock: (context, child) =>
            AppSecurityWrapper(runScheduler: false, child: child!),
        home: home,
      ),
    ),
  );
}

/// Menutup aplikasi, mengganti database dengan [copy], lalu membuka lagi
Future<void> _restore(File copy) async {
  final database = await _databaseDirectory();
  final copies = await databaseCopiesDirectory();
  _showGate(
    RestoreScreen(
      run: () async {
        if (getIt.currentScopeName == _dataScope) {
          AutoTransactionNotificationService.onNotificationTap = null;
          await getIt<AutoTransactionScheduler>().idle;
          await getIt.popScope();
        }
        await restoreDatabase(database: database, copies: copies, copy: copy);
      },
      onDone: _start,
    ),
  );
}

Future<void> _launch() async {
  // * Sisa percobaan buka yang gagal; registrasi ganda ditolak GetIt
  if (getIt.currentScopeName == _dataScope) await getIt.popScope();
  getIt.pushNewScope(scopeName: _dataScope);
  await setupDependencies();

  // * Run scheduler on startup to execute any pending auto transactions
  unawaited(getIt<AutoTransactionScheduler>().runPendingExecutions());

  // * Route to auto transaction screen when a notification is tapped
  AutoTransactionNotificationService.onNotificationTap = (groupUlid) {
    getIt<GoRouter>().push(AppRoutes.autoTransactionPath);
  };

  talker.logInfo('Ikuyo Finance started');

  runApp(_localized(const MyApp()));
}

/// Jadwal yang terlewat ditanyakan setiap aplikasi dibuka sampai dipilih
class _MissedSchedulesPrompt extends StatefulWidget {
  final Widget child;

  const _MissedSchedulesPrompt({required this.child});

  @override
  State<_MissedSchedulesPrompt> createState() => _MissedSchedulesPromptState();
}

class _MissedSchedulesPromptState extends State<_MissedSchedulesPrompt> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (waitingGroups(getIt<ObjectBoxStorage>()).isNotEmpty) {
        getIt<GoRouter>().push(AppRoutes.missedSchedulesPath);
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => getIt<AuthBloc>()..add(const AuthCheckRequested()),
        ),
        BlocProvider(
          create: (_) => getIt<CategoryBloc>()..add(const CategoryFetched()),
        ),
        BlocProvider(
          create: (_) => getIt<AssetBloc>()..add(const AssetFetched()),
        ),
        BlocProvider(
          create: (_) => getIt<BudgetBloc>()..add(const BudgetFetched()),
        ),
        BlocProvider(
          create: (_) =>
              getIt<TransactionBloc>()..add(const TransactionFetched()),
        ),
        BlocProvider(create: (_) => getIt<StatisticBloc>()),
        BlocProvider(
          create: (_) => getIt<BackupBloc>()..add(BackupScheduleLoaded()),
        ),
        BlocProvider.value(value: getIt<ThemeCubit>()),
        BlocProvider(create: (_) => getIt<CurrencyCubit>()),
        BlocProvider.value(value: getIt<LocaleCubit>()),
        BlocProvider.value(value: getIt<SecurityCubit>()),
        BlocProvider(
          create: (_) =>
              getIt<AutoTransactionBloc>()..add(const AutoGroupFetched()),
        ),
        BlocProvider(create: (_) => getIt<ExportBloc>()),
      ],
      child: AppDataSyncListener(
        child: BlocBuilder<ThemeCubit, ThemeState>(
          builder: (context, themeState) {
            return MaterialApp.router(
              title: 'Ikuyo Finance',
              theme: themeState.lightTheme,
              darkTheme: themeState.darkTheme,
              themeMode: themeState.themeMode,
              routerConfig: getIt<GoRouter>(),
              // * Easy localization setup
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              locale: context.locale,
              builder: (context, child) {
                return _MissedSchedulesPrompt(
                  child: AppSecurityWrapper(child: child!),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Sinkron antar bloc saat data berubah (dipakai MyApp dan harness uji)
/// * Use BlocListener for loose coupling between blocs (best practice)
class AppDataSyncListener extends StatelessWidget {
  final Widget child;

  const AppDataSyncListener({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<TransactionBloc, TransactionState>(
          listenWhen: (previous, current) =>
              previous.writeStatus != current.writeStatus &&
              current.writeStatus == TransactionWriteStatus.success,
          listener: (context, state) {
            // * Refresh asset, budget, and statistic when transaction write succeeds
            context.read<AssetBloc>().add(const AssetRefreshed());
            context.read<BudgetBloc>().add(const BudgetRefreshed());
            context.read<StatisticBloc>().add(const StatisticRefreshed());
          },
        ),
        BlocListener<CategoryBloc, CategoryState>(
          listenWhen: (previous, current) =>
              previous.writeStatus != current.writeStatus &&
              current.writeStatus == CategoryWriteStatus.success,
          listener: (context, state) {
            // * Pohon kategori berubah: realisasi anggaran ikut berubah (F7/F9)
            context.read<BudgetBloc>().add(const BudgetRefreshed());
          },
        ),
        BlocListener<CurrencyCubit, CurrencyState>(
          listenWhen: (previous, current) => previous.rates != current.rates,
          listener: (context, state) {
            context.read<TransactionBloc>().add(const TransactionRefreshed());
            context.read<AssetBloc>().add(const AssetRefreshed());
            context.read<BudgetBloc>().add(const BudgetRefreshed());
            context.read<StatisticBloc>().add(const StatisticRefreshed());
          },
        ),
        BlocListener<CurrencyCubit, CurrencyState>(
          listenWhen: (previous, current) =>
              previous.currentCurrency != current.currentCurrency,
          listener: (context, state) {
            // * Batas nominal di filter diketik dalam mata uang yang lama
            context.read<TransactionBloc>().add(
              const TransactionRefreshed(clearAmounts: true),
            );
            context.read<AssetBloc>().add(
              const AssetRefreshed(clearAmounts: true),
            );
            context.read<BudgetBloc>().add(
              const BudgetRefreshed(clearAmounts: true),
            );
          },
        ),
        BlocListener<BackupBloc, BackupState>(
          listenWhen: (previous, current) =>
              previous.status != current.status &&
              current.status == BackupStatus.success &&
              current.isImport,
          listener: (context, state) {
            // * Nominal dibaca menurut mata uang ini, jadi harus ikut juga kalau
            // * pengguna sudah meninggalkan layar backup
            context.read<CurrencyCubit>().reloadFromStore();
            // * Refetch all data blocs after successful backup import
            context.read<CategoryBloc>().add(const CategoryFetched());
            context.read<AssetBloc>().add(const AssetFetched());
            context.read<BudgetBloc>().add(const BudgetFetched());
            context.read<TransactionBloc>().add(const TransactionFetched());
            context.read<StatisticBloc>().add(const StatisticRefreshed());
            context.read<AutoTransactionBloc>().add(const AutoGroupFetched());
          },
        ),
      ],
      child: child,
    );
  }
}

/// Widget yang menangani app lifecycle & menampilkan lock screen overlay
class AppSecurityWrapper extends StatefulWidget {
  final Widget child;

  /// * Scan pending auto transaction saat resume; default scheduler DI
  final Future<void> Function()? runPendingExecutions;

  /// * False di layar migrasi: belum ada scheduler maupun bloc data
  final bool runScheduler;

  const AppSecurityWrapper({
    super.key,
    required this.child,
    this.runPendingExecutions,
    this.runScheduler = true,
  });

  @override
  State<AppSecurityWrapper> createState() => _AppSecurityWrapperState();
}

class _AppSecurityWrapperState extends State<AppSecurityWrapper>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cubit = context.read<SecurityCubit>();

    switch (state) {
      case AppLifecycleState.paused:
        cubit.onAppPaused();
        break;
      case AppLifecycleState.detached:
        cubit.onAppClose();
        break;
      case AppLifecycleState.inactive:
        break;
      case AppLifecycleState.resumed:
        cubit.onAppResumed();
        if (!widget.runScheduler) break;
        // * Hanya mengambil kalau kursnya belum ada atau sudah basi
        unawaited(context.read<CurrencyCubit>().refreshExchangeRates());
        // * Run scheduler when app comes to foreground, then refresh stale blocs
        final run =
            widget.runPendingExecutions ??
            getIt<AutoTransactionScheduler>().runPendingExecutions;
        unawaited(
          run().then((_) {
            if (!mounted) return;
            context.read<TransactionBloc>().add(const TransactionFetched());
            context.read<AssetBloc>().add(const AssetRefreshed());
            context.read<BudgetBloc>().add(const BudgetRefreshed());
            context.read<StatisticBloc>().add(const StatisticRefreshed());
          }),
        );
        break;
      case AppLifecycleState.hidden:
        cubit.onScreenOff();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SecurityOverlay(child: widget.child);
  }
}
