import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/core/extensions/logger_extension.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/features/data_migration/services/database_restore.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

/// Satu-satunya layar selama database diganti
class RestoreScreen extends StatefulWidget {
  final Future<void> Function() run;

  /// Membuka lagi dari gerbang awal, berhasil ataupun tidak
  final Future<void> Function() onDone;

  const RestoreScreen({super.key, required this.run, required this.onDone});

  @override
  State<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends State<RestoreScreen> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    // * Setelah satu frame, aplikasi lama sudah dilepas seluruhnya
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    try {
      await widget.run();
    } catch (e) {
      talker.warning('Pemulihan gagal: ${e.runtimeType}');
      if (mounted) setState(() => _error = e);
      return;
    }
    await widget.onDone();
  }

  String _reason(Object error) => switch (error) {
    RestoreException(reason: RestoreFailure.busy) =>
      LocaleKeys.dataMigrationRestoreBusy,
    RestoreException(reason: RestoreFailure.unreadable) =>
      LocaleKeys.dataMigrationRestoreUnreadable,
    _ => LocaleKeys.dataMigrationFailureUnknown,
  }.tr();

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: ScreenWrapper(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (error == null) ...[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    LocaleKeys.dataMigrationRestoring.tr(),
                    textAlign: TextAlign.center,
                  ),
                ] else ...[
                  Text(_reason(error), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('restore_continue'),
                    onPressed: widget.onDone,
                    child: Text(LocaleKeys.dataMigrationProceed.tr()),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
