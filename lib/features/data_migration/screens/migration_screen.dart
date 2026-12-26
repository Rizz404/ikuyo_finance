import 'dart:async';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/currency/models/currency.dart';
import 'package:ikuyo_finance/core/currency/utils/currency_converter.dart';
import 'package:ikuyo_finance/core/currency/utils/minor_units.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/extensions/theme_extension.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/features/data_check/models/data_issue.dart';
import 'package:ikuyo_finance/features/data_migration/models/migration_models.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_copy.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_restore.dart';
import 'package:ikuyo_finance/features/data_migration/widgets/confirm_restore.dart';
import 'package:ikuyo_finance/features/data_migration/widgets/rounding_dialog.dart';
import 'package:ikuyo_finance/features/data_migration/widgets/share_copy.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

/// `DataMigration.run`, bisa diganti di test
typedef RunMigration =
    Future<MigrationReport?> Function({
      required String? preferredCurrency,
      required Future<CurrencyCode?> Function(MigrationPreview preview)
      chooseCurrency,
      required Future<bool> Function(MigrationCheck check) approveRounding,
    });

/// Satu-satunya layar selama data belum berformat baru
class MigrationScreen extends StatefulWidget {
  final RunMigration run;
  final Directory copies;
  final String? preferredCurrency;

  /// Dipanggil setelah data siap dipakai
  final Future<void> Function() onDone;

  /// Memulihkan salinan dari laporan, kalau mata uangnya salah dipilih
  final RestoreCopy? onRestore;

  const MigrationScreen({
    super.key,
    required this.run,
    required this.copies,
    required this.preferredCurrency,
    required this.onDone,
    this.onRestore,
  });

  @override
  State<MigrationScreen> createState() => _MigrationScreenState();
}

sealed class _Step {
  const _Step();
}

class _Working extends _Step {
  const _Working();
}

class _Choosing extends _Step {
  final MigrationPreview preview;
  final Completer<CurrencyCode?> answer = Completer();
  _Choosing(this.preview);
}

class _Approving extends _Step {
  final CurrencyCode currency;
  final MigrationCheck check;
  final Completer<bool> answer = Completer();
  _Approving(this.currency, this.check);
}

class _Failed extends _Step {
  final Object error;
  const _Failed(this.error);
}

/// Migrasi sudah selesai; yang gagal pembukaan aplikasinya
class _LaunchFailed extends _Step {
  const _LaunchFailed();
}

class _Done extends _Step {
  final MigrationReport report;
  const _Done(this.report);
}

class _MigrationScreenState extends State<MigrationScreen> {
  _Step _step = const _Working();
  CurrencyCode? _currency;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _show(_Step step) {
    if (mounted) setState(() => _step = step);
  }

  Future<T> _answered<T>(Future<T> answer) async {
    final value = await answer;
    _show(const _Working());
    return value;
  }

  Future<void> _start() async {
    _show(const _Working());
    try {
      final report = await widget.run(
        preferredCurrency: widget.preferredCurrency,
        chooseCurrency: (preview) {
          final step = _Choosing(preview);
          _currency = preview.preselected;
          _show(step);
          return _answered(step.answer.future);
        },
        approveRounding: (check) {
          final step = _Approving(_currency!, check);
          _show(step);
          return _answered(step.answer.future);
        },
      );
      if (report == null) {
        await _open();
      } else {
        _show(_Done(report));
      }
    } catch (e) {
      // * Sudah dicatat mesin migrasi, tanpa isi data
      _show(_Failed(e));
    }
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    try {
      await widget.onDone();
    } catch (e, s) {
      talker.error('Aplikasi gagal dibuka setelah migrasi', e.runtimeType, s);
      _show(const _LaunchFailed());
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // ! Keluar saat pekerja menulis mematikan isolatenya di tengah transaksi
    return PopScope(
      canPop: _step is! _Working,
      child: Scaffold(
        body: ScreenWrapper(
          child: switch (_step) {
            _Working() => _working(),
            final _Choosing step => _choosing(step),
            final _Approving step => _approving(step),
            final _Failed step => _failed(step),
            final _Done step => _report(step.report),
            _LaunchFailed() => Center(
              child: Text(
                LocaleKeys.dataMigrationLaunchFailed.tr(),
                textAlign: TextAlign.center,
              ),
            ),
          },
        ),
      ),
    );
  }

  Future<void> _restore(File copy) async {
    if (await confirmRestore(context)) await widget.onRestore!(copy);
  }

  Widget _working() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 16),
        Text(LocaleKeys.dataMigrationWorking.tr(), textAlign: TextAlign.center),
      ],
    ),
  );

  Widget _page({
    required String title,
    required List<Widget> children,
    required List<Widget> actions,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: ListView(
          children: [
            Text(title, style: context.textTheme.titleLarge),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
      const SizedBox(height: 12),
      ...actions,
    ],
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Text(text, style: context.textTheme.titleSmall),
  );

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 12),
        Text(value),
      ],
    ),
  );

  Widget _choosing(_Choosing step) {
    final preview = step.preview;
    String money(double value) => _currency == null
        ? '$value'.replaceFirst(RegExp(r'\.0$'), '')
        : CurrencyConverter.format(
            amount: value,
            currency: Currency.getByCode(_currency!),
          );
    Iterable<Widget> samples(String title, List<(String, double)> rows) => [
      if (rows.isNotEmpty) _heading(title),
      for (final (label, value) in rows)
        _line(
          label.isEmpty ? LocaleKeys.dataCheckUnnamed.tr() : label,
          money(value),
        ),
    ];

    return _page(
      title: LocaleKeys.dataMigrationCurrencyTitle.tr(),
      children: [
        Text(LocaleKeys.dataMigrationCurrencyIntro.tr()),
        if (preview.warnFractional)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              LocaleKeys.dataMigrationCurrencyWarning.tr(),
              key: const Key('currency_warning'),
              style: TextStyle(color: context.semantic.warning),
            ),
          ),
        const SizedBox(height: 8),
        DropdownButton<CurrencyCode>(
          key: const Key('migration_currency'),
          isExpanded: true,
          value: _currency,
          hint: Text(LocaleKeys.dataMigrationCurrencyHint.tr()),
          items: [
            for (final code in CurrencyCode.values)
              DropdownMenuItem(
                value: code,
                child: Text(
                  '${Currency.getByCode(code).name} '
                  '(${Currency.getByCode(code).symbol})',
                ),
              ),
          ],
          onChanged: (code) => setState(() => _currency = code),
        ),
        ...samples(
          LocaleKeys.dataMigrationBalances.tr(),
          preview.balanceSamples,
        ),
        ...samples(LocaleKeys.dataMigrationAmounts.tr(), preview.amountSamples),
      ],
      actions: [
        FilledButton(
          key: const Key('migration_continue'),
          onPressed: _currency == null
              ? null
              : () => step.answer.complete(_currency),
          child: Text(LocaleKeys.dataMigrationProceed.tr()),
        ),
        TextButton(
          onPressed: () => step.answer.complete(null),
          child: Text(LocaleKeys.dataMigrationCancel.tr()),
        ),
      ],
    );
  }

  Widget _approving(_Approving step) => _page(
    title: LocaleKeys.dataMigrationRoundingTitle.tr(),
    children: [
      Text(LocaleKeys.dataMigrationRoundingIntro.tr()),
      for (final item in step.check.rounding)
        RoundingTile(currency: step.currency, item: item),
      for (final MapEntry(key: ulid, value: shift)
          in step.check.openingShift.entries)
        Text(
          openingShiftText(
            step.currency,
            step.check.assetNames[ulid] ?? ulid,
            shift,
          ),
        ),
    ],
    actions: [
      FilledButton(
        key: const Key('rounding_approve'),
        onPressed: () => step.answer.complete(true),
        child: Text(LocaleKeys.dataMigrationRoundingApprove.tr()),
      ),
      TextButton(
        onPressed: () => step.answer.complete(false),
        child: Text(LocaleKeys.dataMigrationCancel.tr()),
      ),
    ],
  );

  String _reason(Object error) => switch (error) {
    MigrationException(reason: MigrationFailure.busy) =>
      LocaleKeys.dataMigrationFailureBusy,
    MigrationException(reason: MigrationFailure.currencyNotChosen) =>
      LocaleKeys.dataMigrationFailureCurrencyNotChosen,
    MigrationException(reason: MigrationFailure.roundingDeclined) =>
      LocaleKeys.dataMigrationFailureRoundingDeclined,
    MigrationException(reason: MigrationFailure.idCollision) =>
      LocaleKeys.dataMigrationFailureIdCollision,
    MigrationException(reason: MigrationFailure.amountNotConvertible) =>
      LocaleKeys.dataMigrationFailureAmountNotConvertible,
    MigrationException(reason: MigrationFailure.verificationFailed) =>
      LocaleKeys.dataMigrationFailureVerificationFailed,
    _ => LocaleKeys.dataMigrationFailureUnknown,
  }.tr();

  Widget _failed(_Failed step) {
    final error = step.error;
    final rows = error is MigrationException ? error.rows : const <DataIssue>[];
    final detail = error is MigrationException
        ? error.detail
        : '${error.runtimeType}';
    final copy = listDatabaseCopies(widget.copies).firstOrNull;

    return _page(
      title: LocaleKeys.dataMigrationFailedTitle.tr(),
      children: [
        Text(_reason(error), key: const Key('migration_reason')),
        const SizedBox(height: 8),
        Text(LocaleKeys.dataMigrationUnchanged.tr()),
        if (detail != null) Text(detail, style: context.textTheme.bodySmall),
        for (final row in rows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              '${'${LocaleKeys.dataCheckEntity}.${row.entity.name}'.tr()}: '
              '${row.label.isEmpty ? LocaleKeys.dataCheckUnnamed.tr() : row.label}',
            ),
            subtitle: Text('${row.ulid} · ${row.value ?? ''}'),
          ),
      ],
      actions: [
        FilledButton(
          key: const Key('migration_retry'),
          onPressed: _start,
          child: Text(LocaleKeys.dataMigrationRetry.tr()),
        ),
        if (copy != null)
          TextButton(
            key: const Key('migration_share'),
            onPressed: () => shareDatabaseCopy(context, copy),
            child: Text(LocaleKeys.dataMigrationShareCopy.tr()),
          ),
      ],
    );
  }

  Widget _report(MigrationReport report) {
    final currency = Currency.getByCode(report.currency);
    return _page(
      title: LocaleKeys.dataMigrationReportTitle.tr(),
      children: [
        Text(LocaleKeys.dataMigrationReportCopy.tr()),
        if (report.openingBalances.isNotEmpty)
          _heading(LocaleKeys.dataMigrationReportOpening.tr()),
        for (final MapEntry(key: ulid, value: minor)
            in report.openingBalances.entries)
          _line(
            report.assetNames[ulid] ?? ulid,
            CurrencyConverter.format(
              amount: minorToAmount(minor, currency.decimalDigits),
              currency: currency,
            ),
          ),
        if (report.rounding.isNotEmpty)
          _heading(LocaleKeys.dataMigrationReportRounding.tr()),
        for (final item in report.rounding)
          RoundingTile(currency: report.currency, item: item),
        if (report.issues.isNotEmpty)
          _heading(
            '${LocaleKeys.dataMigrationReportIssues.tr()} '
            '(${report.issues.length})',
          ),
        for (final issue in report.issues)
          _line(
            '${'${LocaleKeys.dataCheckEntity}.${issue.entity.name}'.tr()}: '
            '${issue.label.isEmpty ? LocaleKeys.dataCheckUnnamed.tr() : issue.label}',
            '${LocaleKeys.dataCheckIssue}.${issue.kind.name}'.tr(),
          ),
      ],
      actions: [
        FilledButton(
          key: const Key('migration_open'),
          onPressed: _open,
          child: Text(LocaleKeys.dataMigrationOpen.tr()),
        ),
        TextButton(
          onPressed: () => shareDatabaseCopy(context, report.copy),
          child: Text(LocaleKeys.dataMigrationShareCopy.tr()),
        ),
        if (widget.onRestore != null)
          TextButton(
            key: const Key('migration_restore'),
            onPressed: () => _restore(report.copy),
            child: Text(LocaleKeys.dataMigrationRestore.tr()),
          ),
      ],
    );
  }
}
